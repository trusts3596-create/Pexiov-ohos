import {
  core,
  parseIllustBatch,
  parseIllusts,
  parseJson,
  parseNovel,
  parseNovels,
  parseProfile,
  parseTagInfo,
  parseUsers,
} from '../common/Bridge';
import { executeRequest } from '../common/Http';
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

function emptyBatch(): IllustBatch {
  const b: IllustBatch = { items: [], nextUrl: null, total: 0 };
  return b;
}

async function runSpec(specJson: string, op: string, argsJson: string = '{}', timeoutMs: number = 20000): Promise<string> {
  if (specJson.length === 0) {
    return 'null';
  }
  const spec = JSON.parse(specJson) as HttpRequestSpec;
  const response = await executeRequest(spec, timeoutMs);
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

  static async ranking(mode: string, page: number, date: string = ''): Promise<Illust[]> {
    PixivService.lastError = '';
    const isR18 = mode.endsWith('_r18');
    let specJson = '';
    if (isR18) {
      const token = await AuthService.ensureAccessToken();
      if (token.length === 0) {
        PixivService.lastError = 'R18 排行需要先登录';
        return [];
      }
      specJson = core().rankingR18Request(mode, page, date.length > 0 ? date : '', token);
    } else {
      specJson = core().rankingRequest(mode, page, date.length > 0 ? date : '');
    }
    const text = await runSpec(specJson, isR18 ? 'ranking_r18' : 'ranking');
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return [];
    }
    return AppState.get().filterIllusts(parseIllusts(text));
  }

  static async recommended(nextUrl: string): Promise<IllustBatch> {
    PixivService.lastError = '';
    const token = await AuthService.ensureAccessToken();
    if (token.length === 0) {
      PixivService.lastError = '推荐需要登录后使用';
      return emptyBatch();
    }
    const specJson = core().recommendedRequest(nextUrl, token);
    const text = await runSpec(specJson, 'recommended');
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

  static async search(query: string, page: number, sort: number, startDate: string, endDate: string, nextUrl: string = ''): Promise<IllustBatch> {
    PixivService.lastError = '';
    const token = await AuthService.ensureAccessToken();
    const isPremium = AuthService.premiumKnown && AuthService.isPremium;
    const specJson = core().searchRequest(query, page, sort, startDate, endDate, token, isPremium, nextUrl);
    if (specJson.length === 0) {
      // 非会员热度翻页已到底（与上游 appSearch 返回 null 的语义一致）。
      return emptyBatch();
    }
    const text = await runSpec(specJson, 'search', '{}', 25000);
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

  static async searchUsers(query: string): Promise<PixivUser[]> {
    const specJson = core().searchUsersRequest(query);
    return parseUsers(stripError(await runSpec(specJson, 'search_users')));
  }

  static async novelSearch(query: string, page: number): Promise<Novel[]> {
    PixivService.lastError = '';
    const specJson = core().novelSearchRequest(query, page);
    const text = await runSpec(specJson, 'novel_search');
    if (text.startsWith('ERR:')) {
      PixivService.lastError = text.substring(4);
      return [];
    }
    return parseNovels(text);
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
      PixivService.lastError = '请先登录';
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
      return { ok: false, message: '未登录' };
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
      return { ok: false, message: '写入后校验失败' };
    }
    const expected = visibility.length > 0;
    if (verify.isBookmarked !== expected) {
      return { ok: false, message: '服务端状态与请求不一致' };
    }
    return { ok: true, message: expected ? '已同步到 pixiv' : '已从 pixiv 移除' };
  }
}
