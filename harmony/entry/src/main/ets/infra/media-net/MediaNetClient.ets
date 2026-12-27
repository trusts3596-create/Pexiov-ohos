/**
 * infra/media-net/MediaNetClient.ets — 图片加载与网络底层（通道隔离 / 缓存 / 熔断 / 并发 / 退化）。
 *
 * 职责：
 *  - 规范化 URL（含档位：thumb / detail / original）→ 缓存 key；
 *  - 内存（LRU 上限）+ 磁盘（由上层注入读写适配）+ In-flight 合并（同 key 并发只发一次）；
 *  - API / CDN 通道隔离：图片只走 CDN（i.pximg.net，带 Referer），API 只走 app-api；
 *  - 滚动暂停非视口预取：setScrolling(true) 期间不再发起新预取；
 *  - 超时熔断（连续失败达阈值 → CDN 通道熔断窗口内直接走缓存兜底）；
 *  - 并发上限（默认 6）、单卡重试（默认 1 次）、缓存兜底（allowFallbackCache）；
 *  - 宽高比锁占位：aspectOf()/placeholderSize() 给 UI 打占位框。
 *
 * [FILL: cdn-channel-id] 图片 CDN 通道标识（i.pximg.net）。
 * [FILL: tier-policy] 档位策略：thumb / detail / original。
 * [FILL: retry-budget] 重试预算：每 key 最多 1 次；熔断阈值 3 连续失败 / 窗口 30s。
 */

export type MediaTier = 'thumb' | 'detail' | 'original';

/** [FILL: cdn-channel-id] 图片 CDN 通道（与 API 通道严格隔离）。 */
export const CDN_CHANNEL_ID: string = 'cdn:pximg';

/** API 通道标识（仅占位，MediaNetClient 不处理 API 请求）。 */
export const API_CHANNEL_ID: string = 'api:app-api';

/** [FILL: tier-policy] 图片 URL 档位后缀/路径策略。 */
export interface TierPolicy {
  tier: MediaTier;
  /** 规范化时替换的路径片段（例如 `c/540x540_70/img-master/`）。 */
  segment: string;
}

export const TIER_POLICIES: TierPolicy[] = [
  { tier: 'thumb', segment: 'c/360x360_70/img-master/' },
  { tier: 'detail', segment: 'c/1200x1200_70/img-master/' },
  { tier: 'original', segment: 'img-original/' },
];

/** [FILL: retry-budget] 重试与熔断预算。 */
export const RETRY_BUDGET: number = 1;
export const CIRCUIT_FAIL_THRESHOLD: number = 3;
export const CIRCUIT_WINDOW_MS: number = 30000;
export const MAX_CONCURRENCY: number = 6;
export const MEMORY_CACHE_LIMIT: number = 90;

/** 图片响应（由注入的 Fetcher 提供）。 */
export interface MediaFetchOutcome {
  ok: boolean;
  bytes?: ArrayBuffer;
  status: number;
  error?: string;
}

/** 注入式取图器（ArkTS 侧由 Http.fetchBytesWithStatus 适配）。 */
export interface MediaFetcher {
  fetch(url: string, headers: Record<string, string>, timeoutMs: number): Promise<MediaFetchOutcome>;
}

/** 磁盘缓存适配（上层注入，可为空实现）。 */
export interface MediaDiskCache {
  read(key: string): Promise<ArrayBuffer | undefined>;

  write(key: string, bytes: ArrayBuffer): Promise<void>;
}

/** 缓存统计（诊断）。 */
export interface MediaNetStats {
  memoryHits: number;
  diskHits: number;
  inflightMerged: number;
  fetches: number;
  failures: number;
  circuitOpen: boolean;
}

interface InflightEntry {
  promise: Promise<ArrayBuffer | undefined>;
}

interface CircuitState {
  fails: number;
  openedAt: number;
}

/** 规范化后的缓存键。 */
export function normalizeMediaUrl(raw: string, tier: MediaTier): string {
  let url: string = raw.trim();
  if (url.length === 0) {
    return '';
  }
  const policy: TierPolicy | undefined = TIER_POLICIES.find((p: TierPolicy) => p.tier === tier);
  if (policy !== undefined && url.indexOf('pximg.net') >= 0) {
    // 去掉已有缩放段（c/xxx_xxx/img-master/ 或 img-original/）后按档位替换
    url = url.replace(/\/c\/[^/]+\/img-master\//, '/img-master/');
    if (policy.tier === 'original') {
      url = url.replace('/img-master/', '/img-original/');
    } else {
      url = url.replace('/img-original/', '/img-master/').replace('/img-master/', '/' + policy.segment);
    }
  }
  return url;
}

/** 宽高比锁占位：按容器宽算等比高度（0 表示未知比例，按 1:1 兜底）。 */
export function aspectPlaceholderHeight(widthVp: number, aspectWidth: number, aspectHeight: number): number {
  const w: number = widthVp > 0 ? widthVp : 0;
  if (aspectWidth <= 0 || aspectHeight <= 0) {
    return w;
  }
  return Math.round(w * aspectHeight / aspectWidth);
}

/** 媒体网络客户端（静态单例）。 */
export class MediaNetClient {
  private static fetcher: MediaFetcher | undefined = undefined;
  private static disk: MediaDiskCache | undefined = undefined;
  private static memory: Map<string, ArrayBuffer> = new Map<string, ArrayBuffer>();
  private static inflight: Map<string, InflightEntry> = new Map<string, InflightEntry>();
  private static circuit: CircuitState = { fails: 0, openedAt: 0 };
  private static active: number = 0;
  private static scrolling: boolean = false;
  private static stats: MediaNetStats = {
    memoryHits: 0, diskHits: 0, inflightMerged: 0, fetches: 0, failures: 0, circuitOpen: false,
  };

  static init(fetcher: MediaFetcher, disk?: MediaDiskCache): void {
    MediaNetClient.fetcher = fetcher;
    MediaNetClient.disk = disk;
  }

  /** 滑动暂停：滚动中禁止新预取（命中缓存仍可）。 */
  static setScrolling(scrolling: boolean): void {
    MediaNetClient.scrolling = scrolling;
  }

  static isCircuitOpen(now: number = Date.now()): boolean {
    if (MediaNetClient.circuit.openedAt <= 0) {
      return false;
    }
    if (now - MediaNetClient.circuit.openedAt > CIRCUIT_WINDOW_MS) {
      MediaNetClient.circuit.openedAt = 0;
      MediaNetClient.circuit.fails = 0;
      MediaNetClient.stats.circuitOpen = false;
      return false;
    }
    return true;
  }

  static snapshot(): MediaNetStats {
    return MediaNetClient.stats;
  }

  static memorySize(): number {
    return MediaNetClient.memory.size;
  }

  static clearMemory(): void {
    MediaNetClient.memory.clear();
  }

  /**
   * 取图（内存 → 磁盘 → in-flight 合并 → 网络；失败按 retry 预算重试；熔断/暂停时走缓存兜底）。
   * 返回 bytes（undefined 表示失败且无缓存）。
   */
  static async load(raw: string, tier: MediaTier, allowFallbackCache: boolean = true): Promise<ArrayBuffer | undefined> {
    const key: string = normalizeMediaUrl(raw, tier);
    return MediaNetClient.loadWithKey(key, allowFallbackCache);
  }

  /**
   * 以调用方已规范化的 key 直接拉取（不重写 CDN 路径）：供 ImageLoader 接线复用，
   * 保证已由 ImageLoader 规范化过的完整 URL（含真实尺寸段）原样请求，只共享缓存/并发/重试/熔断管线。
   */
  static async loadWithKey(key: string, allowFallbackCache: boolean = true): Promise<ArrayBuffer | undefined> {
    if (key.length === 0) {
      return undefined;
    }
    const mem: ArrayBuffer | undefined = MediaNetClient.memory.get(key);
    if (mem !== undefined) {
      MediaNetClient.stats.memoryHits += 1;
      MediaNetClient.touch(key, mem);
      return mem;
    }
    const existing: InflightEntry | undefined = MediaNetClient.inflight.get(key);
    if (existing !== undefined) {
      MediaNetClient.stats.inflightMerged += 1;
      return existing.promise;
    }
    const promise: Promise<ArrayBuffer | undefined> = MediaNetClient.loadSlow(key, allowFallbackCache);
    MediaNetClient.inflight.set(key, { promise: promise });
    try {
      return await promise;
    } finally {
      MediaNetClient.inflight.delete(key);
    }
  }

  private static async loadSlow(key: string, allowFallbackCache: boolean): Promise<ArrayBuffer | undefined> {
    if (MediaNetClient.disk !== undefined) {
      try {
        const diskBytes: ArrayBuffer | undefined = await MediaNetClient.disk.read(key);
        if (diskBytes !== undefined && diskBytes.byteLength > 0) {
          MediaNetClient.stats.diskHits += 1;
          MediaNetClient.remember(key, diskBytes);
          return diskBytes;
        }
      } catch (e) {
      }
    }
    if (MediaNetClient.scrolling) {
      return undefined;
    }
    if (MediaNetClient.isCircuitOpen()) {
      return undefined;
    }
    let attempt: number = 0;
    while (attempt <= RETRY_BUDGET) {
      attempt += 1;
      const bytes: ArrayBuffer | undefined = await MediaNetClient.fetchOnce(key);
      if (bytes !== undefined) {
        MediaNetClient.circuit.fails = 0;
        MediaNetClient.remember(key, bytes);
        if (MediaNetClient.disk !== undefined) {
          try {
            await MediaNetClient.disk.write(key, bytes);
          } catch (e) {
          }
        }
        return bytes;
      }
    }
    MediaNetClient.stats.failures += 1;
    MediaNetClient.circuit.fails += 1;
    if (MediaNetClient.circuit.fails >= CIRCUIT_FAIL_THRESHOLD) {
      MediaNetClient.circuit.openedAt = Date.now();
      MediaNetClient.stats.circuitOpen = true;
    }
    if (allowFallbackCache && MediaNetClient.disk !== undefined) {
      try {
        const fallback: ArrayBuffer | undefined = await MediaNetClient.disk.read(key);
        if (fallback !== undefined && fallback.byteLength > 0) {
          return fallback;
        }
      } catch (e) {
      }
    }
    return undefined;
  }

  private static async fetchOnce(key: string): Promise<ArrayBuffer | undefined> {
    if (MediaNetClient.fetcher === undefined) {
      return undefined;
    }
    while (MediaNetClient.active >= MAX_CONCURRENCY) {
      await MediaNetClient.sleep(8);
    }
    MediaNetClient.active += 1;
    MediaNetClient.stats.fetches += 1;
    try {
      const headers: Record<string, string> = { 'Referer': 'https://www.pixiv.net/' };
      const outcome: MediaFetchOutcome = await MediaNetClient.fetcher.fetch(key, headers, 30000);
      if (outcome.ok && outcome.bytes !== undefined) {
        return outcome.bytes;
      }
      return undefined;
    } catch (e) {
      return undefined;
    } finally {
      MediaNetClient.active -= 1;
    }
  }

  private static sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }

  private static remember(key: string, bytes: ArrayBuffer): void {
    MediaNetClient.memory.delete(key);
    MediaNetClient.memory.set(key, bytes);
    while (MediaNetClient.memory.size > MEMORY_CACHE_LIMIT) {
      const oldest: string | undefined = MediaNetClient.memory.keys().next().value;
      if (oldest === undefined) {
        break;
      }
      MediaNetClient.memory.delete(oldest);
    }
  }

  private static touch(key: string, bytes: ArrayBuffer): void {
    MediaNetClient.memory.delete(key);
    MediaNetClient.memory.set(key, bytes);
  }
}
