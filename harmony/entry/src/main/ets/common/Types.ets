/** Shared ArkTS-side type definitions mirroring the Kotlin bridge JSON payloads. */

export interface Illust {
  rank: number;
  id: number;
  title: string;
  userName: string;
  userId: number;
  tags: string[];
  width: number;
  height: number;
  viewCount: number;
  thumbUrl: string;
  bookmarkCount: number;
  type: number;
  pageCount: number;
  likeCount: number;
  createDate: string;
  xRestrict: number;
  aiType: number;
  comment: string;
  seriesId: number;
  seriesTitle: string;
  seriesOrder: number;
  seriesPrevId: number;
  seriesNextId: number;
  typeLabel: string;
  coverUrl: string;
  masterUrl: string;
  ratingLabel: string | null;
  pageLabel: string | null;
  createDateLabel: string;
  isManga: boolean;
  isUgoira: boolean;
  pageUrls: string[];
  tagTranslations: Record<string, string>;
}

export interface IllustBatch {
  items: Illust[];
  nextUrl: string | null;
  total: number;
}

export interface Novel {
  id: number;
  title: string;
  userName: string;
  userId: number;
  description: string;
  tags: string[];
  textCount: number;
  bookmarkCount: number;
  coverUrl: string;
  createDate: string;
  isOriginal: boolean;
  seriesId: number;
  seriesTitle: string;
  seriesOrder: number;
  content: string;
  characterCount: number;
  readingTime: number;
  viewCount: number;
  charLabel: string;
  readMinutes: number;
}

export interface PixivUser {
  userId: number;
  name: string;
  avatarUrl: string;
  profileUrl: string;
}

export interface UserProfile {
  userId: number;
  name: string;
  avatarUrl: string;
  comment: string;
  isFollowed: boolean;
  following: number;
  illustCount: number;
}

export interface TagInfo {
  tag: string;
  abstract: string;
  coverUrl: string;
  hasPixpedia: boolean;
  translation: string;
  yomigana: string;
  romaji: string;
  description: string;
  siblings: string[];
  children: string[];
  parentTag: string;
  translationLang: string;
}

export interface HttpRequestSpec {
  method: string;
  url: string;
  headers: Record<string, string>;
  formBody: string;
}

export interface HttpResponse {
  ok: boolean;
  status: number;
  body: string;
  error: string;
}

export interface SearchInput {
  keywords: string[];
  tags: string[];
  isTagOnly: boolean;
  keywordWord: string;
  tagWord: string;
}

export interface ContentSettings {
  r18: boolean;
  r18g: boolean;
  showAi: boolean;
}

export interface AuthAccount {
  handle: string;
  email: string;
  verified: string;
  rating: string;
  premium: string;
  expiresAt: number;
  method: string;
}

export interface TokenResult {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
  expiresAt: number;
  userId: number;
  userName: string;
  userAvatar: string;
  account: AuthAccount;
}

export interface TranslationEngineInfo {
  chatUrl: string;
  modelsUrl: string;
  deepSeek: boolean;
  ready: boolean;
}

export interface MuteEntryJson {
  kind: string;
  value: string;
  label: string;
}

export interface FavoritesFile {
  items: Illust[];
}

export interface HistoryFile {
  items: Illust[];
}

export interface NovelProgressFile {
  entries: Record<string, number>;
}

export interface DownloadPageInfo {
  key: string;
  url: string;
  dir: string;
  base: string;
  index: number;
}

export interface DownloadRequestItem {
  id: number;
  index: number;
  title: string;
  url: string;
  base: string;
  dir: string;
}

export interface SourceCheckResult {
  sourceId: string;
  ok: boolean;
  message: string;
}
