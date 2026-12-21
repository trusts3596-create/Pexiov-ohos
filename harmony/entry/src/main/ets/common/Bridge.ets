import nativeModule from 'libentry.so';
import { TranslationEngineInfo, TokenResult, Illust, IllustBatch, Novel, PixivUser, UserProfile, TagInfo, ContentSettings, SearchInput } from './Types';

/**
 * Typed facade over the Kotlin/Native shared business layer (libkn.so) exposed through akinterop.
 * All batch data crosses the FFI boundary as JSON strings produced by the shared layer.
 */
interface CoreApi {
  sharedCoreVersion(): string;
  loginUrl(codeChallenge: string): string;
  extractAuthCode(callbackUrl: string): string;
  tokenExchangeRequest(code: string, codeVerifier: string, clientTime: string, clientHash: string): string;
  tokenRefreshRequest(refreshToken: string, clientTime: string, clientHash: string): string;
  isTokenExpired(expiresAt: number, nowMillis: number): boolean;
  rankingRequest(mode: string, page: number, date: string): string;
  rankingR18Request(mode: string, page: number, date: string, accessToken: string): string;
  recommendedRequest(nextUrl: string, accessToken: string): string;
  relatedRequest(illustId: number, accessToken: string): string;
  searchRequest(query: string, page: number, sort: number, startDate: string, endDate: string, accessToken: string, isPremium: boolean, nextUrl: string): string;
  novelSearchRequest(query: string, page: number): string;
  illustDetailRequest(illustId: number): string;
  novelDetailRequest(novelId: number): string;
  userInfoRequest(userId: number): string;
  userWorkIdsRequest(userId: number): string;
  userWorksRequest(userId: number, idsQuery: string): string;
  tagInfoRequest(tag: string): string;
  searchUsersRequest(query: string, accessToken: string): string;
  trendingTagsRequest(accessToken: string): string;
  followingRequest(owner: number, visibility: string, offset: number, accessToken: string): string;
  bookmarksRequest(userId: number, accessToken: string): string;
  followDetailRequest(userId: number, accessToken: string): string;
  followChangeRequest(userId: number, follow: boolean, accessToken: string): string;
  userDetailRequest(userId: number, accessToken: string): string;
  bookmarkDetailRequest(illustId: number, accessToken: string): string;
  bookmarkChangeRequest(illustId: number, accessToken: string, visibility: string, tags: string): string;
  imageRequest(url: string): string;
  parseResponse(op: string, body: string, argsJson: string): string;
  parseSearchInput(raw: string): string;
  filterIllusts(illustsJson: string, settingsJson: string, muteJson: string): string;
  filterIllustsWithRules(illustsJson: string, settingsJson: string, muteJson: string, minBookmarks: number, minViews: number, requiredTagsCsv: string): string;
  applyContentInterlock(r18: boolean, r18g: boolean, ai: boolean): string;
  searchQueryTagToken(tag: string): string;
  originalImageCandidates(masterUrl: string, index: number): string;
  saveFileNameBase(title: string, userName: string, illustId: number, page: number, renamed: boolean): string;
  saveImageSubDir(type: number, byType: boolean): string;
  downloadEnqueue(stateJson: string, requestsJson: string): string;
  downloadRetry(stateJson: string, key: string): string;
  downloadClearCompleted(stateJson: string): string;
  downloadSetPaused(stateJson: string, paused: boolean): string;
  downloadMarkPage(stateJson: string, key: string, saved: boolean, failure: string): string;
  downloadNextWaitingKey(stateJson: string): string;
  downloadPageInfo(stateJson: string, key: string): string;
  translationEngineInfo(endpoint: string, key: string, model: string, noThinking: boolean, ollama: boolean): string;
  translationRequestBody(endpoint: string, key: string, model: string, noThinking: boolean, ollama: boolean, targetLang: string, rules: string, text: string): string;
  translationContent(body: string, ollama: boolean): string;
  translationHttpError(code: number, body: string): string;
  translationRulesNormalize(text: string): string;
  pixivStaticInfo(): string;
}

let coreInstance: CoreApi | undefined = undefined;

export function core(): CoreApi {
  if (coreInstance === undefined) {
    const ns: ESObject = nativeModule;
    coreInstance = new ns.PexiovCore() as CoreApi;
  }
  return coreInstance;
}

export function sharedCoreVersion(): string {
  try {
    const ns: ESObject = nativeModule;
    const fn: ESObject = ns.sharedCoreVersion;
    return fn() as string;
  } catch (e) {
    return 'unknown';
  }
}

export function parseJson<T>(text: string, fallback: T): T {
  try {
    if (text === undefined || text === null || text.length === 0 || text === 'null') {
      return fallback;
    }
    return JSON.parse(text) as T;
  } catch (e) {
    return fallback;
  }
}

export function parseIllusts(text: string): Illust[] {
  return parseJson<Illust[]>(text, []);
}

export function parseIllustBatch(text: string): IllustBatch {
  const fallback: IllustBatch = { items: [], nextUrl: null, total: 0 };
  return parseJson<IllustBatch>(text, fallback);
}

export function parseNovels(text: string): Novel[] {
  return parseJson<Novel[]>(text, []);
}

export function parseNovel(text: string): Novel | undefined {
  if (text === undefined || text.length === 0 || text === 'null') {
    return undefined;
  }
  return JSON.parse(text) as Novel;
}

export function parseUsers(text: string): PixivUser[] {
  return parseJson<PixivUser[]>(text, []);
}

export function parseProfile(text: string): UserProfile | undefined {
  if (text === undefined || text.length === 0 || text === 'null') {
    return undefined;
  }
  return JSON.parse(text) as UserProfile;
}

export function parseTagInfo(text: string): TagInfo | undefined {
  if (text === undefined || text.length === 0 || text === 'null') {
    return undefined;
  }
  return JSON.parse(text) as TagInfo;
}

export function parseTokenResult(text: string): TokenResult | undefined {
  if (text === undefined || text.length === 0 || text === 'null') {
    return undefined;
  }
  return JSON.parse(text) as TokenResult;
}

export function parseContentSettings(text: string): ContentSettings {
  const fallback: ContentSettings = { r18: false, r18g: false, showAi: true };
  return parseJson<ContentSettings>(text, fallback);
}

export function parseSearchInput(text: string): SearchInput {
  const fallback: SearchInput = { keywords: [], tags: [], isTagOnly: false, keywordWord: '', tagWord: '' };
  return parseJson<SearchInput>(text, fallback);
}

export function parseEngineInfo(text: string): TranslationEngineInfo {
  const fallback: TranslationEngineInfo = { chatUrl: '', modelsUrl: '', deepSeek: false, ready: false };
  return parseJson<TranslationEngineInfo>(text, fallback);
}
