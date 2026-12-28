import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { fetchBytesWithStatus, FetchOutcome } from './Http';
import { core } from './Bridge';
import { HttpRequestSpec } from './Types';
import { MediaDiskCache, MediaFetchOutcome, MediaFetcher, MediaNetClient, MediaTier, normalizeMediaUrl } from '../infra/media-net/MediaNetClient';

/**
 * Image loader: normalized-URL memory LRU + disk cache + in-flight request coalescing.
 *
 * - 去重与缓存优先：规范化完整 URL（含尺寸/裁剪参数：`/c/540x540_70/img-master/...` 与
 *   `img-master/...` 分开算档位）作为 key；同 URL 的内存命中 → 磁盘命中 → 网络请求
 *   逐级回退；并发请求同一 URL 合并到同一个 in-flight Promise（旋转/切 Tab 不会重复打网）。
 * - 通道隔离：图片走 i.pximg.net（`fetchBytesWithStatus`），API 走 app-api.pixiv.net
 *   （`executeRequest`），互不占用彼此的并发槽位。
 * - 并发上限与弱网降级：同时最多 MAX_CONCURRENT 个网络请求；失败/超时按 FAIL_RETRY_BACKOFF_MS
 *   退避后再试一次；连续失败时不再狂打网络（记录 lastError + 状态供占位区显示失败态）。
 * - 占位稳定：提供 `statusOf(url)` 给卡片区分「加载中 / 加载失败 / 已缓存」。
 */

/** 网络并发上限（同一时刻最多多少个图片请求在飞）。 */
const MAX_CONCURRENT: number = 4;
/** 内存 PixelMap 上限（超出后从最久未使用、且未被 pin 的条目开始释放）。 */
const MAX_MEMORY_ITEMS: number = 90;
/** 磁盘缓存目录（应用 cacheDir 下子目录）。 */
const DISK_DIR_NAME: string = 'image_cache';
/** 磁盘缓存上限（字节）：约 180MB，超出后按写入时间清理最旧文件（只清未被 pin 的）。 */
const DISK_MAX_BYTES: number = 180 * 1024 * 1024;
/** 超时：首页缩略图 20s，原图/查看页 30s。 */
const TIMEOUT_MS: number = 30000;
/** 失败后重试次数与退避（弱网下避免风暴式重连）。 */
const RETRY_COUNT: number = 1;
const RETRY_BACKOFF_MS: number = 600;

export type ImageLoadState = 'idle' | 'loading' | 'loaded' | 'failed';

export class ImageLoader {
  private static cache: Map<string, image.PixelMap> = new Map<string, image.PixelMap>();
  /** LRU 访问顺序：最近使用的排在末尾（Map 的插入序即本次访问序）。 */
  private static inflight: Map<string, Promise<image.PixelMap | undefined>> = new Map<string, Promise<image.PixelMap | undefined>>();
  private static pinned: Map<string, number> = new Map<string, number>();
  /** 最近状态（供卡片占位区分加载中/失败）；loaded/failed 会在下次 load 时被覆盖。 */
  private static states: Map<string, ImageLoadState> = new Map<string, ImageLoadState>();
  /** 连续失败计数：同一 URL 多次失败后暂停立即重试（弱网保护）。 */
  private static failures: Map<string, number> = new Map<string, number>();
  private static lastError: string = '';
  private static diskDir: string | undefined = undefined;
  private static active: number = 0;
  private static waiters: Array<() => void> = [];

  /** 由 AppState.init 调用：保存 cacheDir 下的图片缓存目录。 */
  static init(context: common.Context): void {
    try {
      const dir = context.cacheDir + '/' + DISK_DIR_NAME;
      IOPath.ensureDir(dir);
      ImageLoader.diskDir = dir;
    } catch (e) {
      ImageLoader.diskDir = undefined;
    }
    ImageLoader.wireMediaNet();
  }

  /** 最小接线：网络取字节/磁盘/内存字节缓存/并发重试交底层 MediaNetClient（ImageLoader 仍负责 PixelMap 解码与 pin/状态）。 */
  private static wireMediaNet(): void {
    MediaNetClient.init(new ImageMediaFetcher(), new ImageDiskAdapter());
  }

  static async mediaFetch(url: string, headers: Record<string, string>, timeoutMs: number): Promise<MediaFetchOutcome> {
    const merged: Record<string, string> = ImageLoader.imageHeaders();
    Object.keys(headers).forEach((k: string) => {
      if (merged[k] === undefined) {
        merged[k] = headers[k];
      }
    });
    const outcome: FetchOutcome = await fetchBytesWithStatus(url, merged, timeoutMs);
    const ok: boolean = outcome.bytes !== undefined && outcome.bytes.byteLength > 0;
    return { ok: ok, bytes: outcome.bytes, status: outcome.status, error: outcome.error };
  }

  /** 从 URL 推断档位（thumb 小图 / detail 中图 / original 原图）；无法判断按 thumb。 */
  static tierOf(url: string): MediaTier {
    const u: string = url.trim().toLowerCase();
    if (u.indexOf('/img-original/') >= 0) {
      return 'original';
    }
    if (u.indexOf('/img-master/') >= 0 && u.indexOf('/c/') < 0) {
      return 'detail';
    }
    return 'thumb';
  }

  /** 规范化 key：按档位对齐 MediaNetClient 的 URL 规范化（保证与底层缓存键一致）。 */
  static normalizedKeyOf(url: string): string {
    const t: MediaTier = ImageLoader.tierOf(url);
    const norm: string = normalizeMediaUrl(url, t);
    return ImageLoader.keyOf(norm.length > 0 ? norm : url);
  }

  static pin(url: string): void {
    const key = ImageLoader.keyOf(url);
    if (key.length > 0) {
      ImageLoader.pinned.set(key, (ImageLoader.pinned.get(key) ?? 0) + 1);
    }
  }

  static unpin(url: string): void {
    const key = ImageLoader.keyOf(url);
    const count = ImageLoader.pinned.get(key) ?? 0;
    if (count <= 1) {
      ImageLoader.pinned.delete(key);
    } else {
      ImageLoader.pinned.set(key, count - 1);
    }
  }

  /**
   * 规范化 key：完整 URL 即 key（不同档位 `/c/540x540_70/img-master/` 与 `img-master/` 天然区分），
   * 仅裁掉首尾空白与统一小写 host，避免同一图片因大小写不同被当成两份缓存。
   */
  static keyOf(url: string): string {
    const trimmed = url.trim();
    if (trimmed.length === 0) {
      return '';
    }
    const schemeEnd = trimmed.indexOf('://');
    if (schemeEnd < 0) {
      return trimmed;
    }
    const rest = trimmed.substring(schemeEnd + 3);
    const slash = rest.indexOf('/');
    if (slash < 0) {
      return trimmed;
    }
    return trimmed.substring(0, schemeEnd + 3) + rest.substring(0, slash).toLowerCase() + rest.substring(slash);
  }

  private static imageHeaders(): Record<string, string> {
    const specJson = core().imageRequest('https://i.pximg.net/');
    try {
      const spec = JSON.parse(specJson) as HttpRequestSpec;
      return spec.headers;
    } catch (e) {
      const headers: Record<string, string> = { 'Referer': 'https://www.pixiv.net/' };
      return headers;
    }
  }

  private static trim(protectKey: string = ''): void {
    if (ImageLoader.cache.size <= MAX_MEMORY_ITEMS) {
      return;
    }
    const keys = ImageLoader.cache.keys();
    // 淘汰最久未使用条目直到回到上限；正在显示（pinned）与刚解码待调用方上屏（protectKey）的跳过。
    // 若活跃 pinned 已超上限，宁可软超限也不得释放尚未 pin 的新 PixelMap（否则返回已释放对象渲染白图）。
    while (ImageLoader.cache.size > MAX_MEMORY_ITEMS) {
      const first = keys.next();
      if (first.done) {
        return;
      }
      const key = first.value as string;
      if (key === protectKey || (ImageLoader.pinned.get(key) ?? 0) > 0) {
        continue;
      }
      const old = ImageLoader.cache.get(key);
      ImageLoader.cache.delete(key);
      ImageLoader.states.delete(key);
      if (old !== undefined) {
        old.release();
      }
    }
  }

  /** 同步查询内存缓存（列表卡片首帧接力用）。命中会刷新 LRU 顺序。 */
  static peek(url: string): image.PixelMap | undefined {
    const key = ImageLoader.keyOf(url);
    const hit = ImageLoader.cache.get(key);
    if (hit !== undefined) {
      // 刷新 LRU：删除后重新插入，移到 Map 末尾。
      ImageLoader.cache.delete(key);
      ImageLoader.cache.set(key, hit);
      return hit;
    }
    return undefined;
  }

  static statusOf(url: string): ImageLoadState {
    const key = ImageLoader.keyOf(url);
    if (ImageLoader.cache.has(key)) {
      return 'loaded';
    }
    const s = ImageLoader.states.get(key);
    if (s !== undefined) {
      return s;
    }
    return 'idle';
  }

  static lastErrorMessage(): string {
    return ImageLoader.lastError;
  }

  /** 加载：内存 → 磁盘 → 网络（合并并发 / 限流 / 一次退避重试）。失败返回 undefined。 */
  static async load(url: string): Promise<image.PixelMap | undefined> {
    const key = ImageLoader.keyOf(url);
    if (key.length === 0) {
      return undefined;
    }
    const cached = ImageLoader.peek(key);
    if (cached !== undefined) {
      return cached;
    }
    const running = ImageLoader.inflight.get(key);
    if (running !== undefined) {
      return running;
    }
    const task = ImageLoader.loadScoped(key);
    ImageLoader.inflight.set(key, task);
    ImageLoader.states.set(key, 'loading');
    try {
      return await task;
    } finally {
      ImageLoader.inflight.delete(key);
    }
  }

  private static async loadScoped(key: string): Promise<image.PixelMap | undefined> {
    // 沿用既有 PixelMap 解码与状态机；取字节统一走底层 MediaNetClient：
    // 规范化 URL 缓存（内存字节 LRU → 磁盘 → in-flight 合并 → 网络，含重试/并发上限/熔断）+ 弱网降级（allowFallbackCache）。
    const bytes: ArrayBuffer | undefined = await MediaNetClient.loadWithKey(key, true);
    if (bytes !== undefined && bytes.byteLength > 0) {
      const pm = await ImageLoader.decodeBytes(bytes, key);
      if (pm !== undefined) {
        const fails = ImageLoader.failures.get(key) ?? 0;
        if (fails > 0) {
          ImageLoader.failures.delete(key);
        }
        ImageLoader.states.set(key, 'loaded');
        ImageLoader.lastError = '';
        return pm;
      }
      // 下载成功但解码失败：内容/格式问题，不再重试。
      ImageLoader.lastError = 'decode-failed';
    } else {
      ImageLoader.lastError = 'media-net-unavailable';
    }
    const fails = (ImageLoader.failures.get(key) ?? 0) + 1;
    ImageLoader.failures.set(key, fails);
    ImageLoader.states.set(key, 'failed');
    return undefined;
  }

  /** 并发闸门：active < MAX_CONCURRENT 立即通过，否则排队直到有人释放。 */
  private static async acquire(): Promise<boolean> {
    if (ImageLoader.active < MAX_CONCURRENT) {
      ImageLoader.active += 1;
      return true;
    }
    await new Promise<void>((resolve: () => void) => {
      ImageLoader.waiters.push(resolve);
    });
    ImageLoader.active += 1;
    return true;
  }

  private static release(): void {
    ImageLoader.active = Math.max(0, ImageLoader.active - 1);
    const next = ImageLoader.waiters.shift();
    if (next !== undefined) {
      next();
    }
  }

  private static sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => resolve(), ms);
    });
  }

  private static async decodeBytes(bytes: ArrayBuffer, key: string): Promise<image.PixelMap | undefined> {
    try {
      const source = image.createImageSource(bytes);
      const pixelMap = await source.createPixelMap();
      await source.release();
      ImageLoader.cache.set(key, pixelMap);
      ImageLoader.states.set(key, 'loaded');
      ImageLoader.trim(key);
      return pixelMap;
    } catch (e) {
      return undefined;
    }
  }

  // ---------- disk cache ----------

  private static diskFileName(key: string): string {
    // 文件名只取 URL 的稳定哈希（djb2），避免长 URL / 非法字符问题。
    let hash = 5381;
    for (let i = 0; i < key.length; i++) {
      hash = ((hash << 5) + hash + key.charCodeAt(i)) & 0x7fffffff;
    }
    return 'img_' + hash.toString(16) + '_' + key.length.toString(16) + '.bin';
  }

  static async readDisk(key: string): Promise<ArrayBuffer | undefined> {
    const dir = ImageLoader.diskDir;
    if (dir === undefined) {
      return undefined;
    }
    try {
      const path: string = dir + '/' + ImageLoader.diskFileName(key);
      const file: fs.File = await fs.open(path, fs.OpenMode.READ_ONLY);
      try {
        const stat: fs.Stat = await fs.stat(file.fd);
        if (stat.size <= 0) {
          return undefined;
        }
        const buf: ArrayBuffer = new ArrayBuffer(stat.size);
        const bytesRead: number = await fs.read(file.fd, buf);
        return bytesRead === stat.size ? buf : undefined;
      } finally {
        await fs.close(file);
      }
    } catch (e) {
      return undefined;
    }
  }

  static writeDisk(key: string, bytes: ArrayBuffer): void {
    const dir = ImageLoader.diskDir;
    if (dir === undefined || bytes.byteLength === 0) {
      return;
    }
    try {
      ImageLoader.enforceDiskLimit(bytes.byteLength);
      const path = dir + '/' + ImageLoader.diskFileName(key);
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, bytes);
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
    }
  }

  /** 磁盘上限保护：超过 DISK_MAX_BYTES 时按 mtime 最旧清理，直到回落到上限 80%。 */
  private static enforceDiskLimit(incoming: number): void {
    const dir = ImageLoader.diskDir;
    if (dir === undefined) {
      return;
    }
    try {
      const names = fs.listFileSync(dir);
      if (names.length === 0) {
        return;
      }
      const entries: DiskEntry[] = [];
      let total = incoming;
      for (const name of names) {
        try {
          const stat = fs.statSync(dir + '/' + name);
          total += stat.size;
          const e: DiskEntry = { path: dir + '/' + name, size: stat.size, mtime: stat.mtime };
          entries.push(e);
        } catch (e) {
        }
      }
      if (total <= DISK_MAX_BYTES) {
        return;
      }
      entries.sort((a: DiskEntry, b: DiskEntry) => a.mtime - b.mtime);
      let now = total;
      const target = Math.floor(DISK_MAX_BYTES * 0.8);
      for (const e of entries) {
        if (now <= target) {
          break;
        }
        try {
          fs.unlinkSync(e.path);
          now -= e.size;
        } catch (e2) {
        }
      }
    } catch (e) {
    }
  }

  static releaseAll(): void {
    ImageLoader.cache.forEach((value: image.PixelMap) => {
      value.release();
    });
    ImageLoader.cache.clear();
    ImageLoader.pinned.clear();
    ImageLoader.states.clear();
    ImageLoader.failures.clear();
  }
}

interface DiskEntry {
  path: string;
  size: number;
  mtime: number;
}

/** MediaNetClient 的取字节适配器（带 ImageLoader 的 Referer/鉴权头与超时）。 */
class ImageMediaFetcher implements MediaFetcher {
  fetch(url: string, headers: Record<string, string>, timeoutMs: number): Promise<MediaFetchOutcome> {
    return ImageLoader.mediaFetch(url, headers, timeoutMs);
  }
}

/** MediaNetClient 的磁盘缓存适配器（复用 ImageLoader 既有 cacheDir 读写）。 */
class ImageDiskAdapter implements MediaDiskCache {
  read(key: string): Promise<ArrayBuffer | undefined> {
    return ImageLoader.readDisk(key);
  }

  write(key: string, bytes: ArrayBuffer): Promise<void> {
    ImageLoader.writeDisk(key, bytes);
    return Promise.resolve();
  }
}

/** 文件系统小工具（避免在不同页面重复写目录创建逻辑）。 */
class IOPath {
  static ensureDir(dir: string): void {
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir);
      }
    } catch (e) {
      try {
        fs.mkdirSync(dir);
      } catch (e2) {
      }
    }
  }
}
