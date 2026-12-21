// Public surface of the hidden media extension (HAR).
export {
  HM_PREFS_FILE,
  HM_STATE_KEY,
  MediaSourceKind,
  MediaSourceConfig,
  MediaItem,
  PlayProgress,
  HistoryEntry,
  PlayerPrefs,
  HiddenMediaState,
  defaultHiddenMediaState,
  mediaItemKey,
  newId,
} from './src/main/ets/model/Models';
export { HiddenMediaStore } from './src/main/ets/store/HiddenMediaStore';
export {
  MediaSourceProvider,
  MediaSourceRegistry,
  DirectLinkProvider,
  HlsLinkProvider,
  LocalFileProvider,
  SourceCheckResult,
  registerBuiltinMediaSources,
  dedupeItems,
} from './src/main/ets/source/MediaSourceRegistry';
export { HiddenPlayerController, PlayerCallbacks, SpeedOption, SPEED_OPTIONS } from './src/main/ets/player/HiddenPlayerController';
export { HiddenTheme } from './src/main/ets/components/HiddenMediaWidgets';
export { HiddenMediaHome } from './src/main/ets/pages/HiddenMediaHome';
export { HiddenSourcesPage } from './src/main/ets/pages/HiddenSourcesPage';
export { HiddenPlayerPage } from './src/main/ets/pages/HiddenPlayerPage';
