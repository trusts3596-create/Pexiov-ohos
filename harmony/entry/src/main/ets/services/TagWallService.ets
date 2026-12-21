import { AuthService } from './AuthService';
import { PixivService } from './PixivService';

export interface RecommendedTagItem {
  tag: string;
  coverUrl: string;
}

// Mirrors upstream PixivRepository.TagSeeds (long-term popular tags, no R-18).
const TAG_SEEDS: string[] = [
  '初音ミク', 'オリジナル', 'ブルーアーカイブ', '原神', 'Fate/GrandOrder',
  '女の子', '風景', '東方Project', 'ウマ娘', 'ポケモン',
  '五等分の花嫁', 'アイドルマスター', 'アークナイツ', 'イラスト', '漫画',
  '創作', '百合', '少女',
];

const COVER_TTL_MS: number = 10 * 60 * 1000;
const CONCURRENCY: number = 4;

/**
 * Search page tag wall: app-api trending tags merged with fixed seed tags, each with a cover
 * thumbnail taken from the first work of a tag search (10 min in-memory cover cache, empty covers
 * are not cached so they can be retried).
 */
export class TagWallService {
  private static coverCache: Map<string, string> = new Map<string, string>();
  private static coverAt: Map<string, number> = new Map<string, number>();

  static async load(limit: number): Promise<RecommendedTagItem[]> {
    const names: string[] = [];
    const push = (value: string): void => {
      const tag = value.trim();
      if (tag.length > 0 && names.indexOf(tag) < 0) {
        names.push(tag);
      }
    };
    if (AuthService.loggedIn) {
      const trending = await PixivService.trendingTags();
      trending.forEach((tag: string): void => {
        push(tag);
      });
    }
    TAG_SEEDS.forEach((tag: string) => push(tag));
    return TagWallService.resolveAll(names.slice(0, Math.max(limit, 18)));
  }

  /** Retry items that came back without a cover (rate limit / transient failure). */
  static async fillMissing(items: RecommendedTagItem[]): Promise<RecommendedTagItem[]> {
    const resolved: Map<string, string> = new Map<string, string>();
    for (let i = 0; i < items.length; i++) {
      const item = items[i];
      if (item.coverUrl.length > 0) {
        continue;
      }
      const cover = await PixivService.tagCover(item.tag);
      resolved.set(item.tag, cover);
      if (cover.length > 0) {
        TagWallService.coverCache.set(item.tag, cover);
        TagWallService.coverAt.set(item.tag, Date.now());
      }
    }
    return items.map((item: RecommendedTagItem) => {
      const fixed = resolved.get(item.tag);
      const out: RecommendedTagItem = {
        tag: item.tag,
        coverUrl: item.coverUrl.length > 0 ? item.coverUrl : (fixed !== undefined ? fixed : ''),
      };
      return out;
    });
  }

  private static async resolveAll(names: string[]): Promise<RecommendedTagItem[]> {
    const covers: Map<string, string> = new Map<string, string>();
    let i = 0;
    while (i < names.length) {
      const chunk = names.slice(i, i + CONCURRENCY);
      const pending: Promise<string>[] = [];
      chunk.forEach((tag: string) => {
        pending.push(TagWallService.resolveCover(tag));
      });
      const done: string[] = await Promise.all(pending);
      chunk.forEach((tag: string, idx: number) => {
        covers.set(tag, done[idx]);
      });
      i += CONCURRENCY;
    }
    return names.map((tag: string) => {
      const cover = covers.get(tag);
      const item: RecommendedTagItem = { tag: tag, coverUrl: cover !== undefined ? cover : '' };
      return item;
    });
  }

  private static async resolveCover(tag: string): Promise<string> {
    const cachedAt = TagWallService.coverAt.get(tag);
    const cached = TagWallService.coverCache.get(tag);
    if (cached !== undefined && cachedAt !== undefined && Date.now() - cachedAt <= COVER_TTL_MS) {
      return cached;
    }
    const cover = await PixivService.tagCover(tag);
    if (cover.length > 0) {
      TagWallService.coverCache.set(tag, cover);
      TagWallService.coverAt.set(tag, Date.now());
    }
    return cover;
  }
}
