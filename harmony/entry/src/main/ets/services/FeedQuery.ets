import { hilog } from '@kit.PerformanceAnalysisKit';
import { Illust } from '../common/Types';

export type FeedStatus = 'loading' | 'success' | 'empty' | 'error';

export interface QuerySpec {
  scope: string;
  query: string;
  rankingMode: string;
  date: string;
  sort: number;
  filters: string;
  page: number;
  cursor: string;
  forceRefresh: boolean;
  refreshNonce: number;
}

export interface FeedFetchResult {
  items: Illust[];
  nextUrl: string;
  nextPage: number;
  endReached: boolean;
  error: string;
}

export interface FeedRunOutcome {
  requestId: string;
  cacheKey: string;
  hitSource: string;
  seq: number;
  stale: boolean;
  items: Illust[];
  nextUrl: string;
  nextPage: number;
  endReached: boolean;
  error: string;
}

interface InflightEntry {
  promise: Promise<FeedFetchResult>;
}

interface FeedLogRecord {
  requestId: string;
  cacheKey: string;
  hitSource: string;
  resultCount: number;
  seq: number;
  scope: string;
  query: string;
  mode: string;
  date: string;
  sort: number;
  filters: string;
  page: number;
  forceRefresh: boolean;
  refreshNonce: number;
  state: string;
  stale: boolean;
  error: string;
}

const FEED_DOMAIN: number = 0x0000;
const FEED_TAG: string = 'FEED_QUERY';
let nonceSeed: number = Date.now();

export function nextFeedNonce(): number {
  nonceSeed += 1;
  return nonceSeed;
}

export function buildFeedCacheKey(spec: QuerySpec): string {
  return 'scope=' + spec.scope +
    '&query=' + encodeURIComponent(spec.query) +
    '&mode=' + encodeURIComponent(spec.rankingMode) +
    '&date=' + encodeURIComponent(spec.date) +
    '&sort=' + spec.sort +
    '&filters=' + encodeURIComponent(spec.filters) +
    '&page=' + spec.page +
    '&cursor=' + encodeURIComponent(spec.cursor) +
    '&force=' + (spec.forceRefresh ? '1' : '0') +
    '&nonce=' + spec.refreshNonce;
}

/**
 * 页面级请求调度器：
 * - cacheKey 由 QuerySpec 全字段构造，不同 scope/query/榜单周期/筛选项/刷新批次(nonce)天然不同 key；
 * - in-flight 只按完整 cacheKey 合并相同键请求，各调用方持有独立取消令牌，旧取消不影响新请求；
 * - in-flight 清理做 entry 身份比对，旧请求收尾不得误删同 key 新表项；
 * - 每次 run 递增 latestSeq，仅 seq === latestSeq 的结果允许页面写回。
 */
export class FeedQueryRunner {
  public latestSeq: number = 0;
  private inflight: Map<string, InflightEntry> = new Map<string, InflightEntry>();
  private tokens: FeedCancelToken[] = [];

  invalidate(): void {
    this.latestSeq += 1;
    this.cancelTokens();
  }

  async run(spec: QuerySpec, fetcher: () => Promise<FeedFetchResult>): Promise<FeedRunOutcome> {
    this.cancelTokens();
    const token: FeedCancelToken = new FeedCancelToken();
    this.tokens.push(token);
    const seq: number = ++this.latestSeq;
    const cacheKey: string = buildFeedCacheKey(spec);
    const requestId: string = spec.scope + '-' + seq + '-' + spec.refreshNonce;
    let hitSource: string = 'network';
    const existing: InflightEntry | undefined = this.inflight.get(cacheKey);
    let promise: Promise<FeedFetchResult>;
    if (existing !== undefined) {
      hitSource = 'inflight';
      promise = existing.promise;
    } else {
      const wrapped: Promise<FeedFetchResult> = fetcher()
        .then((res: FeedFetchResult): FeedFetchResult => res)
        .catch((err: Error): FeedFetchResult => {
          const msg: string = err !== undefined && err !== null && err.message.length > 0 ? err.message : 'request exception';
          const fail: FeedFetchResult = { items: [], nextUrl: '', nextPage: spec.page, endReached: true, error: msg };
          return fail;
        });
      const entry: InflightEntry = { promise: wrapped };
      this.inflight.set(cacheKey, entry);
      promise = wrapped;
      const cleanup = (): void => {
        if (this.inflight.get(cacheKey) === entry) {
          this.inflight.delete(cacheKey);
        }
      };
      wrapped.then((): void => cleanup(), (): void => cleanup());
    }

    let res: FeedFetchResult;
    try {
      res = await promise;
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : 'request failed';
      res = { items: [], nextUrl: '', nextPage: spec.page, endReached: true, error: msg };
    }
    const stale: boolean = seq !== this.latestSeq || token.cancelled;
    const state: string = res.error.length > 0 ? 'error' : (res.items.length === 0 ? 'empty' : 'success');
    const record: FeedLogRecord = {
      requestId: requestId,
      cacheKey: cacheKey,
      hitSource: hitSource,
      resultCount: res.items.length,
      seq: seq,
      scope: spec.scope,
      query: spec.query,
      mode: spec.rankingMode,
      date: spec.date,
      sort: spec.sort,
      filters: spec.filters,
      page: spec.page,
      forceRefresh: spec.forceRefresh,
      refreshNonce: spec.refreshNonce,
      state: state,
      stale: stale,
      error: res.error,
    };
    hilog.info(FEED_DOMAIN, FEED_TAG, '%{public}s', JSON.stringify(record));
    const out: FeedRunOutcome = {
      requestId: requestId,
      cacheKey: cacheKey,
      hitSource: hitSource,
      seq: seq,
      stale: stale,
      items: res.items,
      nextUrl: res.nextUrl,
      nextPage: res.nextPage,
      endReached: res.endReached,
      error: res.error,
    };
    return out;
  }

  private cancelTokens(): void {
    this.tokens.forEach((t: FeedCancelToken) => t.cancel());
    this.tokens = [];
  }
}

export class FeedCancelToken {
  public cancelled: boolean = false;

  cancel(): void {
    this.cancelled = true;
  }
}
