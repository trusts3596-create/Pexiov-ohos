/**
 * Hidden media extension data models.
 * This module is fully isolated from the Pexiov Pixiv business and keeps its own storage.
 * Media sources are user-configured, user-authorized addresses only (local files or authorized online URLs).
 */

export const HM_PREFS_FILE: string = 'pexiov_hidden_media_store';
export const HM_STATE_KEY: string = 'hidden_media_state_v1';

export enum MediaSourceKind {
  DIRECT = 'direct', // 用户提供的直链（mp4 / m3u8 等 AVPlayer 支持的格式）
  LOCAL = 'local',   // 本地文件（应用沙箱 / 文件 URI）
  M3U8 = 'm3u8',     // 用户提供的 HLS 播放列表地址
  MPD = 'mpd',       // 用户提供的 DASH 清单地址（AVPlayer 支持时可用）
  CUSTOM = 'custom', // 插件式媒体源，由外部 Provider 实现解析
}

export interface MediaSourceConfig {
  id: string;
  name: string;
  kind: string;
  baseUrl: string;
  enabled: boolean;
  category: string;
  headers: Record<string, string>;
  note: string;
}

export interface MediaItem {
  id: string;
  title: string;
  sourceId: string;
  url: string;
  category: string;
  coverUrl: string;
  group: string;
  subtitleUrl: string;
}

export interface PlayProgress {
  itemKey: string;
  positionMs: number;
  durationMs: number;
  updatedAt: number;
}

export interface HistoryEntry {
  item: MediaItem;
  playedAt: number;
}

export interface PlayerPrefs {
  speed: number;
  volume: number;
  rememberPosition: boolean;
  autoPlay: boolean;
}

export interface HiddenMediaState {
  unlocked: boolean;
  enabled: boolean;
  sources: MediaSourceConfig[];
  favorites: MediaItem[];
  history: HistoryEntry[];
  progress: PlayProgress[];
  prefs: PlayerPrefs;
  playlist: MediaItem[];
}

export function defaultHiddenMediaState(): HiddenMediaState {
  return {
    unlocked: false,
    enabled: false,
    sources: [],
    favorites: [],
    history: [],
    progress: [],
    prefs: {
      speed: 1.0,
      volume: 1.0,
      rememberPosition: true,
      autoPlay: true,
    },
    playlist: [],
  };
}

export function mediaItemKey(item: MediaItem): string {
  return item.sourceId + '|' + item.id + '|' + item.url;
}

export function newId(prefix: string): string {
  return prefix + '_' + Date.now().toString(36) + '_' + Math.floor(Math.random() * 1e6).toString(36);
}
