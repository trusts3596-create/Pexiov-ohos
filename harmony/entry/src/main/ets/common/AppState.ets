import { common } from '@kit.AbilityKit';
import { ConfigurationConstant } from '@kit.AbilityKit';
import { core, parseContentSettings, parseIllusts, parseJson } from './Bridge';
import { Prefs } from './Prefs';
import { I18n } from './I18n';
import { ThemeModeController, ThemeMode, ThemeStorage } from '../infra/theme/ThemeModeController';

import { ImageLoader } from './ImageLoader';
import { ContentSettings, Illust, MuteEntryJson } from './Types';
import { AuthService } from '../services/AuthService';
import { Theme } from '../components/Glass';

/** Prefs 适配：ThemeStorage 具体实现（ArkTS 要求显式类型）。 */
class PrefsThemeStorage implements ThemeStorage {
  getString(key: string, def: string): Promise<string> {
    return Prefs.getString(key, def);
  }

  putString(key: string, value: string): Promise<void> {
    return Prefs.putString(key, value);
  }

  remove(key: string): Promise<void> {
    return Prefs.remove(key);
  }
}

const KEY_R18: string = 'content.r18';
const KEY_R18G: string = 'content.r18g';
const KEY_AI_CONTENT: string = 'content.showAi';
const KEY_COLUMNS: string = 'ui.columns';
// 旧键仅由 ThemeModeController.init 读取做一次性迁移，本文件不再写入。
const KEY_THEME: string = 'ui.theme';
const KEY_RENAME: string = 'download.renamed';
const KEY_BY_TYPE: string = 'download.byType';
const KEY_AI_ENABLED: string = 'ai.enabled';
const KEY_AI_ENDPOINT: string = 'ai.endpoint';
const KEY_AI_MODEL: string = 'ai.model';
const KEY_AI_TARGET: string = 'ai.targetLang';
const KEY_AI_NO_THINKING: string = 'ai.noThinking';
const KEY_AI_OLLAMA: string = 'ai.ollama';
const KEY_AI_RULES_ENABLED: string = 'ai.rulesEnabled';
const KEY_AI_RULES: string = 'ai.rules';
const KEY_FAVORITES: string = 'favorites.json';
const KEY_HISTORY: string = 'history.json';
const KEY_MUTE: string = 'mute.json';
const KEY_NOVEL_PROGRESS: string = 'novel_progress.json';
const KEY_SEARCH_HISTORY: string = 'search_history.json';
const KEY_MIN_BOOKMARKS: string = 'search.minBookmarks';
const KEY_MIN_VIEWS: string = 'search.minViews';

/**
 * Main application state holder (settings, local favorites, history, mute rules).
 */
export class AppState {
  private static inst: AppState | undefined = undefined;
  static get(): AppState {
    if (AppState.inst === undefined) {
      AppState.inst = new AppState();
    }
    return AppState.inst;
  }

  // content / appearance / download / AI settings
  r18: boolean = false;
  r18g: boolean = false;
  showAi: boolean = true;
  columns: number = 2;
  theme: string = 'system';
  downloadRenamed: boolean = true;
  downloadByType: boolean = true;
  aiEnabled: boolean = false;
  aiEndpoint: string = 'https://api.openai.com/v1/chat/completions';
  aiModel: string = 'gpt-4o-mini';
  aiTargetLang: string = '简体中文';
  aiNoThinking: boolean = true;
  aiOllama: boolean = false;
  aiRulesEnabled: boolean = false;
  aiRules: string = '';
  aiKey: string = '';

  // user library
  favorites: Illust[] = [];
  history: Illust[] = [];
  mute: MuteEntryJson[] = [];
  novelProgress: Record<string, number> = {};
  searchHistory: string[] = [];
  minBookmarks: number = 0;
  minViews: number = 0;

  private initialized: boolean = false;
  private appContext: common.Context | undefined = undefined;
  private appliedColorMode: number = -1;

  async init(context: common.Context): Promise<void> {
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    this.appContext = context;
    I18n.init(context);
    ImageLoader.init(context);
    await Prefs.init(context);
    await AuthService.init();
    this.r18 = await Prefs.getBool(KEY_R18, false);
    this.r18g = await Prefs.getBool(KEY_R18G, false);
    this.showAi = await Prefs.getBool(KEY_AI_CONTENT, true);
    this.columns = await Prefs.getInt(KEY_COLUMNS, 2);
    this.theme = await AppState.themeStorageInit();
    this.downloadRenamed = await Prefs.getBool(KEY_RENAME, true);
    this.downloadByType = await Prefs.getBool(KEY_BY_TYPE, true);
    this.aiEnabled = await Prefs.getBool(KEY_AI_ENABLED, false);
    this.aiEndpoint = await Prefs.getString(KEY_AI_ENDPOINT, this.aiEndpoint);
    this.aiModel = await Prefs.getString(KEY_AI_MODEL, this.aiModel);
    this.aiTargetLang = await Prefs.getString(KEY_AI_TARGET, this.aiTargetLang);
    this.aiNoThinking = await Prefs.getBool(KEY_AI_NO_THINKING, true);
    this.aiOllama = await Prefs.getBool(KEY_AI_OLLAMA, false);
    this.aiRulesEnabled = await Prefs.getBool(KEY_AI_RULES_ENABLED, false);
    this.aiRules = await Prefs.getString(KEY_AI_RULES, '');
    this.aiKey = await AuthService.loadAiKey();
    this.favorites = parseIllusts(await Prefs.getString(KEY_FAVORITES, '[]'));
    this.history = parseIllusts(await Prefs.getString(KEY_HISTORY, '[]'));
    this.mute = parseJson<MuteEntryJson[]>(await Prefs.getString(KEY_MUTE, '[]'), []);
    this.novelProgress = parseJson<Record<string, number>>(await Prefs.getString(KEY_NOVEL_PROGRESS, '{}'), {});
    this.searchHistory = parseJson<string[]>(await Prefs.getString(KEY_SEARCH_HISTORY, '[]'), []);
    this.minBookmarks = await Prefs.getInt(KEY_MIN_BOOKMARKS, 0);
    this.minViews = await Prefs.getInt(KEY_MIN_VIEWS, 0);
    const locked = parseContentSettings(core().applyContentInterlock(this.r18, this.r18g, this.showAi));
    this.r18 = locked.r18;
    this.r18g = locked.r18g;
    this.showAi = locked.showAi;
  }

  contentSettingsJson(): string {
    return '{"r18":' + (this.r18 ? 'true' : 'false') + ',"r18g":' + (this.r18g ? 'true' : 'false') +
      ',"showAi":' + (this.showAi ? 'true' : 'false') + '}';
  }

  /** Apply the shared content filter (R-18 / R-18G / AI / mute rules) through the Kotlin layer. */
  filterIllusts(items: Illust[]): Illust[] {
    if (items.length === 0) {
      return items;
    }
    const filtered = core().filterIllusts(JSON.stringify(items), this.contentSettingsJson(), JSON.stringify(this.mute));
    return parseIllusts(filtered);
  }

  /** Content filter + search threshold rules (min bookmarks / views / required tags). */
  filterIllustsWithRules(items: Illust[], minBookmarks: number, minViews: number, requiredTagsCsv: string): Illust[] {
    if (items.length === 0) {
      return items;
    }
    const filtered = core().filterIllustsWithRules(JSON.stringify(items), this.contentSettingsJson(), JSON.stringify(this.mute), minBookmarks, minViews, requiredTagsCsv);
    return parseIllusts(filtered);
  }

  async updateSearchFilters(minBookmarks: number, minViews: number): Promise<void> {
    this.minBookmarks = Math.max(0, Math.round(minBookmarks));
    this.minViews = Math.max(0, Math.round(minViews));
    await Prefs.putInt(KEY_MIN_BOOKMARKS, this.minBookmarks);
    await Prefs.putInt(KEY_MIN_VIEWS, this.minViews);
  }

  async updateContentSettings(r18: boolean, r18g: boolean, showAi: boolean): Promise<void> {
    const next = parseContentSettings(core().applyContentInterlock(r18, r18g, showAi));
    this.r18 = next.r18;
    this.r18g = next.r18g;
    this.showAi = next.showAi;
    await Prefs.putBool(KEY_R18, this.r18);
    await Prefs.putBool(KEY_R18G, this.r18g);
    await Prefs.putBool(KEY_AI_CONTENT, this.showAi);
  }

  async updateAppearance(columns: number, theme: string): Promise<void> {
    // 外观仅剩「作品列数」；主题三态已由「我的」右上角开关经 ThemeModeController 管理。
    this.columns = Math.max(1, Math.min(5, Math.round(columns)));
    await Prefs.putInt(KEY_COLUMNS, this.columns);
  }

  // ---------- theme (dark / light / follow system) ----------

  /** 旧偏好迁移 + 由底层 ThemeModeController 读取三态（system 为默认，COLOR_MODE_NOT_SET）。 */
  private static async themeStorageInit(): Promise<string> {
    try {
      const storage: ThemeStorage = new PrefsThemeStorage();
      const mode: ThemeMode = await ThemeModeController.init(storage);
      return mode;
    } catch (e) {
      return 'system';
    }
  }

  private resolveIsDark(): boolean {
    if (this.theme === 'light') {
      return false;
    }
    if (this.theme === 'dark') {
      return true;
    }
    try {
      if (this.appContext !== undefined) {
        const abilityContext = this.appContext as common.UIAbilityContext;
        return abilityContext.config.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
      }
    } catch (e) {
    }
    return true;
  }

  /** Whether the effective theme is light (used for system bar content color). */
  isEffectiveLight(): boolean {
    return !this.resolveIsDark();
  }

  /** Keep the application resource color mode in sync so sys.color.* resources follow the app theme. */
  private applyResourceColorMode(): void {
    if (this.appContext === undefined) {
      return;
    }
    let desired: number = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    if (this.theme === 'light') {
      desired = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    } else if (this.theme === 'dark') {
      desired = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    if (desired === this.appliedColorMode) {
      return;
    }
    // Record before calling: setColorMode fires onConfigurationUpdate synchronously, which re-enters applyTheme.
    this.appliedColorMode = desired;
    try {
      this.appContext.getApplicationContext().setColorMode(desired);
    } catch (e) {
    }
  }

  /** 同步语义色模式与 Theme.light（不 bump tick）；供切态链路在通知系统栏前先落定新 Theme。 */
  private syncThemeState(): void {
    let dark: boolean;
    if (this.theme === 'light') {
      dark = false;
    } else if (this.theme === 'dark') {
      dark = true;
    } else {
      dark = this.resolveIsDark();
    }
    Theme.setLight(!dark);
    // 发布当前三态到 AppStorage：「我的」右上角开关与其所有权重共用同一来源。
    AppStorage.setOrCreate<string>('themeMode', this.theme);
    this.applyResourceColorMode();
  }

  /** Apply the current theme to the Theme tokens, resource color mode and bump the remount tick. */
  applyTheme(): void {
    this.syncThemeState();
    const current = AppStorage.get<number>('themeTick');
    AppStorage.setOrCreate('themeTick', (current === undefined ? 0 : current) + 1);
  }

  async setTheme(mode: string): Promise<void> {
    // 三态统一交给底层 ThemeModeController：只接受 system / light / dark，非法值回退 system。
    let next: ThemeMode = 'system';
    if (mode === 'light' || mode === 'dark' || mode === 'system') {
      next = mode;
    }
    this.theme = next;
    // 先同步 colorMode / Theme.light，再由 ThemeModeController.set 同步 emit 写系统栏与窗口底色并刷新 UI。
    this.syncThemeState();
    try {
      const applied: ThemeMode = await ThemeModeController.set(next);
      this.theme = applied;
    } catch (e) {
      this.theme = next;
    }
  }

  themeLabel(): string {
    return I18n.t(ThemeModeController.labelKey(this.theme as ThemeMode), this.theme === 'light' ? '浅色' : (this.theme === 'dark' ? '深色' : '跟随系统'));
  }

  /** Called when the system configuration changes (e.g. system dark mode toggled). */
  refreshSystemTheme(systemDark: boolean): void {
    if (this.theme !== 'system') {
      return;
    }
    Theme.setLight(!systemDark);
    ThemeModeController.onSystemChange(systemDark);
  }

  async updateDownloadSettings(renamed: boolean, byType: boolean): Promise<void> {
    this.downloadRenamed = renamed;
    this.downloadByType = byType;
    await Prefs.putBool(KEY_RENAME, renamed);
    await Prefs.putBool(KEY_BY_TYPE, byType);
  }

  async updateAiSettings(enabled: boolean, endpoint: string, model: string, targetLang: string, noThinking: boolean, ollama: boolean, key: string, rulesEnabled: boolean, rules: string): Promise<void> {
    this.aiEnabled = enabled;
    this.aiEndpoint = endpoint.trim();
    this.aiModel = model.trim();
    this.aiTargetLang = targetLang.trim().length > 0 ? targetLang.trim() : '简体中文';
    this.aiNoThinking = noThinking;
    this.aiOllama = ollama;
    this.aiKey = key.trim();
    this.aiRulesEnabled = rulesEnabled && rules.trim().length > 0;
    this.aiRules = core().translationRulesNormalize(rules);
    await Prefs.putBool(KEY_AI_ENABLED, this.aiEnabled);
    await Prefs.putString(KEY_AI_ENDPOINT, this.aiEndpoint);
    await Prefs.putString(KEY_AI_MODEL, this.aiModel);
    await Prefs.putString(KEY_AI_TARGET, this.aiTargetLang);
    await Prefs.putBool(KEY_AI_NO_THINKING, this.aiNoThinking);
    await Prefs.putBool(KEY_AI_OLLAMA, this.aiOllama);
    await Prefs.putBool(KEY_AI_RULES_ENABLED, this.aiRulesEnabled);
    await Prefs.putString(KEY_AI_RULES, this.aiRules);
    await AuthService.saveAiKey(this.aiKey);
  }

  // ---------- favorites / history ----------

  isFavorite(id: number): boolean {
    return this.favorites.some((item: Illust) => item.id === id);
  }

  async toggleLocalFavorite(illust: Illust): Promise<boolean> {
    if (this.isFavorite(illust.id)) {
      this.favorites = this.favorites.filter((item: Illust) => item.id !== illust.id);
    } else {
      this.favorites = [illust].concat(this.favorites);
    }
    await Prefs.putString(KEY_FAVORITES, JSON.stringify(this.favorites));
    return this.isFavorite(illust.id);
  }

  async removeFavorite(id: number): Promise<void> {
    this.favorites = this.favorites.filter((item: Illust) => item.id !== id);
    await Prefs.putString(KEY_FAVORITES, JSON.stringify(this.favorites));
  }

  /** Merge remote favorites (e.g. account public bookmarks snapshot) into the local list. */
  async mergeFavorites(incoming: Illust[]): Promise<number> {
    const known = new Set<number>(this.favorites.map((item: Illust) => item.id));
    const merged: Illust[] = this.favorites.slice();
    let added = 0;
    incoming.forEach((item: Illust) => {
      if (!known.has(item.id)) {
        known.add(item.id);
        merged.push(item);
        added++;
      }
    });
    if (added > 0) {
      this.favorites = merged;
      await Prefs.putString(KEY_FAVORITES, JSON.stringify(this.favorites));
    }
    return added;
  }

  async addHistory(illust: Illust): Promise<void> {
    const rest = this.history.filter((item: Illust) => item.id !== illust.id);
    this.history = [illust].concat(rest).slice(0, 200);
    await Prefs.putString(KEY_HISTORY, JSON.stringify(this.history));
  }

  async clearHistory(): Promise<void> {
    this.history = [];
    this.novelProgress = {};
    await Prefs.putString(KEY_HISTORY, '[]');
    await Prefs.putString(KEY_NOVEL_PROGRESS, '{}');
  }

  // ---------- mute rules ----------

  isMuted(kind: string, value: string): boolean {
    return this.mute.some((entry: MuteEntryJson) => entry.kind === kind && entry.value === value);
  }

  async toggleMute(kind: string, value: string, label: string): Promise<void> {
    const normalized = kind === 'tag' ? value.trim().toLowerCase() : value.trim();
    if (this.isMuted(kind, normalized)) {
      this.mute = this.mute.filter((entry: MuteEntryJson) => !(entry.kind === kind && entry.value === normalized));
    } else {
      const entry: MuteEntryJson = { kind: kind, value: normalized, label: label.length > 0 ? label : normalized };
      this.mute = [entry].concat(this.mute);
    }
    await Prefs.putString(KEY_MUTE, JSON.stringify(this.mute));
  }

  async clearMute(): Promise<void> {
    this.mute = [];
    await Prefs.putString(KEY_MUTE, '[]');
  }

  async removeMute(kind: string, value: string): Promise<void> {
    this.mute = this.mute.filter((entry: MuteEntryJson) => !(entry.kind === kind && entry.value === value));
    await Prefs.putString(KEY_MUTE, JSON.stringify(this.mute));
  }

  // ---------- novel progress / search history ----------

  novelPos(id: number): number {
    const v = this.novelProgress['' + id];
    return v === undefined ? 0 : v;
  }

  async saveNovelProgress(id: number, offset: number): Promise<void> {
    this.novelProgress['' + id] = offset;
    await Prefs.putString(KEY_NOVEL_PROGRESS, JSON.stringify(this.novelProgress));
  }

  async addSearchHistory(keyword: string): Promise<void> {
    const kw = keyword.trim();
    if (kw.length === 0) {
      return;
    }
    this.searchHistory = [kw].concat(this.searchHistory.filter((k: string) => k !== kw)).slice(0, 30);
    await Prefs.putString(KEY_SEARCH_HISTORY, JSON.stringify(this.searchHistory));
  }

  async removeSearchHistory(keyword: string): Promise<void> {
    this.searchHistory = this.searchHistory.filter((k: string) => k !== keyword);
    await Prefs.putString(KEY_SEARCH_HISTORY, JSON.stringify(this.searchHistory));
  }

  async clearSearchHistory(): Promise<void> {
    this.searchHistory = [];
    await Prefs.putString(KEY_SEARCH_HISTORY, '[]');
  }
}
