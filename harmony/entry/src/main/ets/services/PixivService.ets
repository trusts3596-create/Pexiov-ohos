import {
  core,
  parseIllustBatch,
  parseIllusts,
  parseJson,
  parseNovel,
  parseNovels,
  parseProfile,
  parseSearchInput,
  parseTagInfo,
  parseUsers,
} from '../common/Bridge';
import { executeRequest, executeRequestWithRetry } from '../common/Http';
import { I18n } from '../common/I18n';
import {
  HttpRequestSpec,
  Illust,
  IllustBatch,
  Novel,
  PixivUser,
  TagInfo,
  UserProfile,
} from '../common/Types';
import { AuthService } from './AuthService';
import { AppState } from '../common/AppState';

export interface BookmarkTagState {
  name: string;
  registered: boolean;
}

export interface BookmarkDetailState {
  isBookmarked: boolean;
  restrict: string;
  tags: BookmarkTagState[];
}

export interface BookmarkChangeResult {
  ok: boolean;
  message: string;
}

export interface SearchFilteredResult {
  items: Illust[];
  nextPage: number;
  nextUrl: string;
  endReached: boolean;
  error: string;
}

/** 搜索画师原始响应（仅取头像字段，规避共享解析层字段缺失导致头像 URL 为空）。 */
interface RawSearchUserProfileImages {
  medium?: string;
  large?: string;
  px_170x170?: string;
  px_128x128?: string;
  px_50x50?: string;
  profile_image_url?: string;
}

interface RawSearchUserNode {
  id?: string | number;
  profile_image_urls?: RawSearchUserProfileImages;
  profile_image_url?: string;
}

interface RawSearchUserPreview {
  user?: RawSearchUserNode;
}

interface RawSearchUsersPayload {
  user_previews?: RawSearchUserPreview[];
}

/** 小说搜索原始响应（仅取封面字段：兼容 url / coverUrl / cover / image 等命名）。 */
interface RawNovelItem {
  id?: string | number;
  url?: string;
  coverUrl?: string;
  cover?: string;
  image?: string;
  imageUrl?: string;
  thumbnailUrl?: string;
}

interface RawNovelSearchPayload {
  body?: RawNovelBody;
}

interface RawNovelBody {
  novel?: RawNovelData;
}

interface RawNovelData {
  data?: RawNovelItem[];
}

function emptyBatch(): IllustBatch {
  const b: IllustBatch = { items: [], nextUrl: null, total: 0 };
  return b;
}

async function runSpec(specJson: string, op: string, argsJson: string = '{}', timeoutMs: number = 20000, forceRefresh: boolean = false, refreshNonce: number = 0): Promise<string> {
  if (specJson.length === 0) {
    return 'null';
  }
  const spec = JSON.parse(specJson) as HttpRequestSpec;
  if (forceRefresh) {
    spec.headers['Cache-Control'] = 'no-cache';
    spec.headers['Pragma'] = 'no-cache';
  }
  if (refreshNonce > 0) {
    spec.headers['X-Refresh-Nonce'] = '' + refreshNonce;
  }
  // GET 走带弱网保护的执行器（短暂失败退避重试一次）；POST 仍直接执行，避免重复提交。
  const response = await executeRequestWithRetry(spec, timeoutMs);
  if (!response.ok) {
    return 'ERR:' + (response.status > 0 ? 'HTTP ' + response.status : response.error);
  }
  return core().parseResponse(op, response.body, argsJson);
}

function stripError(text: string): string {
  return text.startsWith('ERR:') ? '' : text;
}

/**
 * High-level pixiv data access. Every URL / header / response shape decision stays in the shared
 * Kotlin layer; this service only orchestrates auth, transport and local filtering.
 */
export class PixivService {
  static lastError: string = '';

  static async ranking(mode: string, page: number, date: string = '', forceRefresh: boolean = false, refreshNonce: number = 0): Promise<Illust[]> {
    PixivService.lastError = '';
    const isR18 = mode.endsWith('_r18');
    let specJson = '';
    if (isR18) {
      const token = await AuthService.ensureAccessToken();
      if (token.length === 0) {
        PixivService.lastError = I18n.t('ranking_r18_need_login', '成人排行需要登录并在「设置 → 内容过滤」中手动开启 R-18 显示');
        return [];
      }
      specJson = core().rankingR18Request(mode, page, date.length > 0 ? date : '', token);
    } else {
      specJson = core().rankingRequest(mode, page, date.length > 0 ? date : '');
    }
    const text = await runSpec(specJson, isR18 ? 'ranking_r18' : 'ranking', '{}', 20000, forceRefresh, refreshNonce);
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return [];
    }
    return AppState.get().filterIllusts(parseIllusts(text));
  }

  static async recommended(nextUrl: string, forceRefresh: boolean = false, refreshNonce: number = 0): Promise<IllustBatch> {
    PixivService.lastError = '';
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      PixivService.lastError = I18n.t('recommend_need_login', '登录后可查看个性化推荐');
      return emptyBatch();
    }
    const specJson = core().recommendedRequest(nextUrl, token);
    const text = await runSpec(specJson, 'recommended', '{}', 20000, forceRefresh, refreshNonce);
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return emptyBatch();
    }
    const batch = parseIllustBatch(await PixivService.filteredText(text));
    return batch;
  }

  /** Filter the `items` array of a batch with the shared content filter while keeping nextUrl/total. */
  private static async filteredText(batchText: string): Promise<string> {
    const batch = parseIllustBatch(batchText);
    const state = AppState.get();
    const filtered = state.filterIllusts(batch.items);
    const next: IllustBatch = { items: filtered, nextUrl: batch.nextUrl, total: batch.total };
    return JSON.stringify(next);
  }

  static async related(illustId: number): Promise<Illust[]> {
    const token = await AuthService.ensureAccessToken();
    const specJson = core().relatedRequest(illustId, token);
    const text = stripError(await runSpec(specJson, 'related'));
    return AppState.get().filterIllusts(parseIllusts(text));
  }

  static async search(query: string, page: number, sort: number, startDate: string, endDate: string, nextUrl: string = '', forceRefresh: boolean = false, refreshNonce: number = 0): Promise<IllustBatch> {
    PixivService.lastError = '';
    const token = await AuthService.ensureAccessToken();
    const isPremium = AuthService.premiumKnown && AuthService.isPremium;
    const specJson = core().searchRequest(query, page, sort, startDate, endDate, token, isPremium, nextUrl);
    if (specJson.length === 0) {
      // 非会员热度翻页已到底（与上游 appSearch 返回 null 的语义一致）。
      return emptyBatch();
    }
    const text = await runSpec(specJson, 'search', '{}', 25000, forceRefresh, refreshNonce);
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return emptyBatch();
    }
    const batch = parseIllustBatch(text);
    const state = AppState.get();
    const filtered = state.filterIllusts(batch.items);
    const out: IllustBatch = { items: filtered, nextUrl: batch.nextUrl, total: batch.total };
    return out;
  }

  /**
   * Search with local threshold filters (min bookmarks / views) plus mixed-input tag filtering,
   * auto-paging up to the shared SearchRules budget (mirrors upstream PixivRepository.searchFiltered).
   */
  static async searchFiltered(query: string, startPage: number, sort: number, startDate: string, endDate: string, startNextUrl: string, target: number = 20, pageBudget: number = 6, forceRefresh: boolean = false, refreshNonce: number = 0): Promise<SearchFilteredResult> {
    const state = AppState.get();
    const loggedIn = AuthService.loggedIn;
    const minBookmarks = loggedIn ? state.minBookmarks : 0;
    const minViews = loggedIn ? state.minViews : 0;
    const parsed = parseSearchInput(query);
    const requiredTags = parsed.keywords.length > 0 && parsed.tags.length > 0 ? parsed.tags : [];
    const filtered = minBookmarks > 0 || minViews > 0 || requiredTags.length > 0;
    const budget = filtered ? Math.max(1, Math.min(10, pageBudget)) : 1;
    const requiredCsv = requiredTags.join(',');
    const out: Illust[] = [];
    const seen = new Set<number>();
    let page = startPage;
    let cursor = startNextUrl;
    let end = false;
    let used = 0;
    let lastNextUrl = '';
    while (used < budget) {
      if (used > 0) {
        await new Promise<void>((resolve: () => void) => {
          setTimeout(() => resolve(), 120);
        });
      }
      const batch = await PixivService.search(query, page, sort, startDate, endDate, cursor, forceRefresh && used === 0, refreshNonce);
      if (PixivService.lastError.length > 0 && batch.items.length === 0) {
        if (used === 0) {
          return { items: out, nextPage: page, nextUrl: '', endReached: true, error: PixivService.lastError };
        }
        end = true;
        break;
      }
      if (batch.items.length === 0) {
        end = true;
        break;
      }
      const items = filtered ? state.filterIllustsWithRules(batch.items, minBookmarks, minViews, requiredCsv) : batch.items;
      items.forEach((item: Illust) => {
        if (!seen.has(item.id)) {
          seen.add(item.id);
          out.push(item);
        }
      });
      page += 1;
      used += 1;
      const followCursor = loggedIn && sort === 0 && AuthService.premiumKnown && AuthService.isPremium;
      if (followCursor) {
        cursor = batch.nextUrl === null ? '' : batch.nextUrl;
        lastNextUrl = cursor;
        if (cursor.length === 0) {
          end = true;
        }
      } else {
        lastNextUrl = '';
        if (batch.items.length < 20) {
          end = true;
        }
        if (sort === 0 && loggedIn) {
          end = true;
        }
      }
      if (end || out.length >= target) {
        break;
      }
    }
    return { items: out, nextPage: page, nextUrl: lastNextUrl, endReached: end, error: '' };
  }

  static async searchUsers(query: string): Promise<PixivUser[]> {
    PixivService.lastError = '';
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      PixivService.lastError = I18n.t('search_users_need_login', '画师搜索需要先登录 pixiv 账号');
      return [];
    }
    const specJson = core().searchUsersRequest(query, token);
    if (specJson.length === 0) {
      return [];
    }
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const response = await executeRequestWithRetry(spec, 20000);
    if (!response.ok) {
      PixivService.lastError = response.status > 0 ? 'HTTP ' + response.status : response.error;
      return [];
    }
    const users = parseUsers(core().parseResponse('search_users', response.body, '{}'));
    const avatarMap = PixivService.rawSearchUserAvatars(response.body);
    users.forEach((u: PixivUser) => {
      if (u.avatarUrl.length === 0) {
        const raw = avatarMap.get(u.userId);
        if (raw !== undefined && raw.length > 0) {
          u.avatarUrl = raw;
        }
      }
    });
    return users;
  }

  private static rawSearchUserAvatars(body: string): Map<number, string> {
    const out: Map<number, string> = new Map<number, string>();
    try {
      const payload = JSON.parse(body) as RawSearchUsersPayload;
      const previews: RawSearchUserPreview[] = payload.user_previews === undefined ? [] : payload.user_previews;
      previews.forEach((preview: RawSearchUserPreview) => {
        const user = preview.user;
        if (user === undefined) {
          return;
        }
        const rawId = user.id;
        if (rawId === undefined) {
          return;
        }
        const uid: number = typeof rawId === 'string' ? Number(rawId) : rawId;
        if (uid <= 0) {
          return;
        }
        let url = '';
        const images = user.profile_image_urls;
        if (images !== undefined) {
          if (images.medium !== undefined && images.medium.length > 0) {
            url = images.medium;
          } else if (images.large !== undefined && images.large.length > 0) {
            url = images.large;
          } else if (images.px_170x170 !== undefined && images.px_170x170.length > 0) {
            url = images.px_170x170;
          } else if (images.px_128x128 !== undefined && images.px_128x128.length > 0) {
            url = images.px_128x128;
          } else if (images.px_50x50 !== undefined && images.px_50x50.length > 0) {
            url = images.px_50x50;
          } else if (images.profile_image_url !== undefined && images.profile_image_url.length > 0) {
            url = images.profile_image_url;
          }
        }
        if (url.length === 0 && user.profile_image_url !== undefined) {
          url = user.profile_image_url;
        }
        if (url.length > 0) {
          out.set(uid, url);
        }
      });
    } catch (e) {
    }
    return out;
  }

  static async novelSearch(query: string, page: number): Promise<Novel[]> {
    PixivService.lastError = '';
    const specJson = core().novelSearchRequest(query, page);
    if (specJson.length === 0) {
      return [];
    }
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const response = await executeRequestWithRetry(spec, 20000);
    if (!response.ok) {
      PixivService.lastError = response.status > 0 ? 'HTTP ' + response.status : response.error;
      return [];
    }
    const novels = parseNovels(core().parseResponse('novel_search', response.body, '{}'));
    const coverMap = PixivService.rawNovelCovers(response.body);
    novels.forEach((n: Novel) => {
      if (n.coverUrl.length === 0) {
        const raw = coverMap.get(n.id);
        if (raw !== undefined && raw.length > 0) {
          n.coverUrl = raw;
        }
      }
    });
    return novels;
  }

  private static rawNovelCovers(body: string): Map<number, string> {
    const out: Map<number, string> = new Map<number, string>();
    try {
      const payload = JSON.parse(body) as RawNovelSearchPayload;
      const inner = payload.body;
      const novel = inner === undefined ? undefined : inner.novel;
      const data: RawNovelItem[] = novel === undefined || novel.data === undefined ? [] : novel.data;
      data.forEach((item: RawNovelItem) => {
        const rawId = item.id;
        if (rawId === undefined) {
          return;
        }
        const id: number = typeof rawId === 'string' ? Number(rawId) : rawId;
        if (id <= 0) {
          return;
        }
        const candidates: Array<string | undefined> = [item.url, item.coverUrl, item.cover, item.image, item.imageUrl, item.thumbnailUrl];
        let cover = '';
        for (const c of candidates) {
          if (c !== undefined && c.length > 0) {
            cover = c;
            break;
          }
        }
        if (cover.length > 0) {
          out.set(id, cover);
        }
      });
    } catch (e) {
    }
    return out;
  }

  static async illustDetail(illustId: number): Promise<Illust | undefined> {
    PixivService.lastError = '';
    const specJson = core().illustDetailRequest(illustId);
    const text = await runSpec(specJson, 'illust_detail');
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return undefined;
    }
    const list = parseIllusts('[' + text + ']');
    return list.length > 0 ? list[0] : undefined;
  }

  static async novelDetail(novelId: number): Promise<Novel | undefined> {
    PixivService.lastError = '';
    const specJson = core().novelDetailRequest(novelId);
    const text = await runSpec(specJson, 'novel_detail');
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return undefined;
    }
    return parseNovel(text);
  }

  static async userInfo(userId: number): Promise<UserProfile | undefined> {
    const specJson = core().userInfoRequest(userId);
    const text = await runSpec(specJson, 'user_info');
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return undefined;
    }
    return parseProfile(text);
  }

  static async userWorks(userId: number): Promise<Illust[]> {
    const idsSpec = core().userWorkIdsRequest(userId);
    const idsText = await runSpec(idsSpec, 'user_work_ids');
    if (idsText.startsWith('ERR:') || idsText === 'null') {
      return [];
    }
    const ids = parseJson<string[]>(idsText, []);
    if (ids.length === 0) {
      return [];
    }
    const query = ids.map((id: string) => 'illust_id[]=' + encodeURIComponent(id)).join('&');
    const worksSpec = core().userWorksRequest(userId, query);
    const worksText = stripError(await runSpec(worksSpec, 'user_works', '{"limit":12}'));
    return AppState.get().filterIllusts(parseIllusts(worksText));
  }

  static async tagInfo(tag: string): Promise<TagInfo | undefined> {
    const specJson = core().tagInfoRequest(tag);
    const args = '{"tag":' + JSON.stringify(tag) + ',"language":"zh","country":""}';
    const text = await runSpec(specJson, 'tag_info', args);
    if (text.startsWith('ERR:')) {
      return undefined;
    }
    return parseTagInfo(text);
  }

  static async trendingTags(): Promise<string[]> {
    const token = await AuthService.ensureAccessToken();
    const specJson = core().trendingTagsRequest(token);
    const text = stripError(await runSpec(specJson, 'trending_tags'));
    return parseJson<string[]>(text, []);
  }

  /** Cover thumbnail for a tag wall tile: first work of a tag search (mirrors upstream resolveTagCover). */
  static async tagCover(tag: string): Promise<string> {
    const token = await AuthService.ensureAccessToken();
    const query = core().searchQueryTagToken(tag);
    if (query.length === 0) {
      return '';
    }
    const specJson = core().searchRequest(query, 1, 1, '', '', token, false, '');
    if (specJson.length === 0) {
      return '';
    }
    const text = await runSpec(specJson, 'search', '{}', 20000);
    if (text.startsWith('ERR:')) {
      return '';
    }
    const batch = parseIllustBatch(text);
    if (batch.items.length === 0) {
      return '';
    }
    const first = batch.items[0];
    return first.coverUrl.length > 0 ? first.coverUrl : first.thumbUrl;
  }

  static async following(owner: number, visibility: string, offset: number): Promise<PixivUser[]> {
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      return [];
    }
    const specJson = core().followingRequest(owner, visibility, offset, token);
    const text = stripError(await runSpec(specJson, 'following'));
    return parseUsers(text);
  }

  static async bookmarks(userId: number, token: string): Promise<Illust[]> {
    const specJson = core().bookmarksRequest(userId, token);
    const text = stripError(await runSpec(specJson, 'bookmark_works'));
    return AppState.get().filterIllusts(parseIllusts(text));
  }

  static async followDetail(userId: number): Promise<boolean | undefined> {
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      return undefined;
    }
    const specJson = core().followDetailRequest(userId, token);
    const text = stripError(await runSpec(specJson, 'follow_detail'));
    if (text === 'null' || text.length === 0) {
      return undefined;
    }
    return text === 'true';
  }

  static async setFollow(userId: number, follow: boolean): Promise<boolean> {
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      PixivService.lastError = I18n.t('error_need_login', '请先登录');
      return false;
    }
    const specJson = core().followChangeRequest(userId, follow, token);
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const response = await executeRequest(spec);
    if (!response.ok) {
      PixivService.lastError = response.status > 0 ? 'HTTP ' + response.status : response.error;
      return false;
    }
    return true;
  }

  static async bookmarkDetail(illustId: number): Promise<BookmarkDetailState | undefined> {
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      return undefined;
    }
    const specJson = core().bookmarkDetailRequest(illustId, token);
    const text = await runSpec(specJson, 'bookmark_detail');
    if (text.startsWith('ERR:') || text === 'null' || text.length === 0) {
      return undefined;
    }
    return JSON.parse(text) as BookmarkDetailState;
  }

  /** Set or remove the account bookmark (visibility: 'public' | 'private'; empty visibility removes). */
  static async changeBookmark(illustId: number, visibility: string, tags: string): Promise<BookmarkChangeResult> {
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      return { ok: false, message: I18n.t('profile_not_logged_in', '未登录') };
    }
    const specJson = core().bookmarkChangeRequest(illustId, token, visibility, tags);
    const spec = JSON.parse(specJson) as HttpRequestSpec;
    const response = await executeRequest(spec);
    if (!response.ok) {
      return { ok: false, message: response.status > 0 ? 'HTTP ' + response.status : response.error };
    }
    // Read back to verify the server actually stored the requested state (mirrors upstream applyChange).
    const verify = await PixivService.bookmarkDetail(illustId);
    if (verify === undefined) {
      return { ok: false, message: I18n.t('detail_bookmark_verify_failed', '写入后校验失败') };
    }
    const expected = visibility.length > 0;
    if (verify.isBookmarked !== expected) {
      return { ok: false, message: I18n.t('detail_bookmark_state_mismatch', '服务端状态与请求不一致') };
    }
    return { ok: true, message: expected ? I18n.t('detail_bookmark_synced', '已同步到 pixiv') : I18n.t('detail_bookmark_removed', '已从 pixiv 移除') };
  }
}
