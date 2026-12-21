import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  HM_PREFS_FILE,
  HM_STATE_KEY,
  HiddenMediaState,
  MediaItem,
  MediaSourceConfig,
  PlayProgress,
  HistoryEntry,
  defaultHiddenMediaState,
  mediaItemKey,
  newId,
} from '../model/Models';

/**
 * Isolated persistent store for the hidden media extension.
 * Uses a dedicated Preferences file so Pixiv settings / favorites / history are never touched.
 */
export class HiddenMediaStore {
  private static instance: HiddenMediaStore | undefined = undefined;
  private store: preferences.Preferences | undefined = undefined;
  private state: HiddenMediaState = defaultHiddenMediaState();

  static get(): HiddenMediaStore {
    if (HiddenMediaStore.instance === undefined) {
      HiddenMediaStore.instance = new HiddenMediaStore();
    }
    return HiddenMediaStore.instance;
  }

  async init(context: common.Context): Promise<void> {
    if (this.store !== undefined) {
      return;
    }
    try {
      this.store = await preferences.getPreferences(context, HM_PREFS_FILE);
    } catch (e) {
      return;
    }
    let raw = '';
    try {
      raw = await this.store.get(HM_STATE_KEY, '') as string;
    } catch (e) {
    }
    if (raw.length > 0) {
      try {
        const parsed = JSON.parse(raw) as HiddenMediaState;
        this.state = this.normalize(parsed);
      } catch (e) {
        this.state = defaultHiddenMediaState();
      }
    }
  }

  private normalize(input: HiddenMediaState): HiddenMediaState {
    const base = defaultHiddenMediaState();
    if (input === null || input === undefined) {
      return base;
    }
    return {
      unlocked: input.unlocked === true,
      enabled: input.enabled === true,
      sources: Array.isArray(input.sources) ? input.sources : [],
      favorites: Array.isArray(input.favorites) ? input.favorites : [],
      history: Array.isArray(input.history) ? input.history : [],
      progress: Array.isArray(input.progress) ? input.progress : [],
      prefs: input.prefs !== undefined && input.prefs !== null ? input.prefs : base.prefs,
      playlist: Array.isArray(input.playlist) ? input.playlist : [],
    };
  }

  private async persist(): Promise<void> {
    if (this.store === undefined) {
      return;
    }
    try {
      await this.store.put(HM_STATE_KEY, JSON.stringify(this.state));
      await this.store.flush();
    } catch (e) {
    }
  }

  snapshot(): HiddenMediaState {
    return this.state;
  }

  isUnlocked(): boolean {
    return this.state.unlocked;
  }

  isEnabled(): boolean {
    return this.state.unlocked && this.state.enabled;
  }

  /** 首次解锁只记录解锁状态；启用需要用户在说明页明确同意。 */
  async unlock(): Promise<void> {
    if (!this.state.unlocked) {
      this.state.unlocked = true;
      await this.persist();
    }
  }

  async setEnabled(enabled: boolean): Promise<void> {
    if (!this.state.unlocked) {
      return;
    }
    this.state.enabled = enabled;
    await this.persist();
  }

  async disableAndReset(): Promise<void> {
    this.state.enabled = false;
    await this.persist();
  }

  // ---------- media sources ----------

  listSources(): MediaSourceConfig[] {
    return this.state.sources.slice();
  }

  enabledSources(): MediaSourceConfig[] {
    return this.state.sources.filter((s: MediaSourceConfig) => s.enabled);
  }

  async addSource(source: MediaSourceConfig): Promise<MediaSourceConfig> {
    const created: MediaSourceConfig = {
      id: newId('src'),
      name: source.name.trim(),
      kind: source.kind,
      baseUrl: source.baseUrl.trim(),
      enabled: source.enabled,
      category: source.category.trim().length > 0 ? source.category.trim() : '未分类',
      headers: source.headers !== undefined ? source.headers : {},
      note: source.note,
    };
    this.state.sources = [created].concat(this.state.sources);
    await this.persist();
    return created;
  }

  async updateSource(id: string, source: MediaSourceConfig): Promise<void> {
    this.state.sources = this.state.sources.map((s: MediaSourceConfig) => {
      if (s.id !== id) {
        return s;
      }
      return {
        id: id,
        name: source.name.trim(),
        kind: source.kind,
        baseUrl: source.baseUrl.trim(),
        enabled: source.enabled,
        category: source.category.trim().length > 0 ? source.category.trim() : '未分类',
        headers: source.headers !== undefined ? source.headers : s.headers,
        note: source.note,
      };
    });
    await this.persist();
  }

  async removeSource(id: string): Promise<void> {
    this.state.sources = this.state.sources.filter((s: MediaSourceConfig) => s.id !== id);
    await this.persist();
  }

  async setSourceEnabled(id: string, enabled: boolean): Promise<void> {
    this.state.sources = this.state.sources.map((s: MediaSourceConfig) => {
      if (s.id !== id) {
        return s;
      }
      return {
        id: s.id,
        name: s.name,
        kind: s.kind,
        baseUrl: s.baseUrl,
        enabled: enabled,
        category: s.category,
        headers: s.headers,
        note: s.note,
      };
    });
    await this.persist();
  }

  // ---------- library items / playlist / favorites / history / progress ----------

  async addItem(item: MediaItem): Promise<void> {
    if (this.state.playlist.some((x: MediaItem) => mediaItemKey(x) === mediaItemKey(item))) {
      return;
    }
    this.state.playlist = [item].concat(this.state.playlist);
    await this.persist();
  }

  async addItems(items: MediaItem[]): Promise<number> {
    let added = 0;
    const known = new Set<string>(this.state.playlist.map((x: MediaItem) => mediaItemKey(x)));
    const merged: MediaItem[] = [];
    items.forEach((item: MediaItem) => {
      const key = mediaItemKey(item);
      if (!known.has(key)) {
        known.add(key);
        merged.push(item);
        added++;
      }
    });
    if (added > 0) {
      this.state.playlist = merged.concat(this.state.playlist);
      await this.persist();
    }
    return added;
  }

  async removeItem(item: MediaItem): Promise<void> {
    const key = mediaItemKey(item);
    this.state.playlist = this.state.playlist.filter((x: MediaItem) => mediaItemKey(x) !== key);
    this.state.favorites = this.state.favorites.filter((x: MediaItem) => mediaItemKey(x) !== key);
    this.state.history = this.state.history.filter((h: HistoryEntry) => mediaItemKey(h.item) !== key);
    await this.persist();
  }

  library(): MediaItem[] {
    return this.state.playlist.slice();
  }

  favorites(): MediaItem[] {
    return this.state.favorites.slice();
  }

  isFavorite(item: MediaItem): boolean {
    const key = mediaItemKey(item);
    return this.state.favorites.some((x: MediaItem) => mediaItemKey(x) === key);
  }

  async toggleFavorite(item: MediaItem): Promise<boolean> {
    const key = mediaItemKey(item);
    if (this.state.favorites.some((x: MediaItem) => mediaItemKey(x) === key)) {
      this.state.favorites = this.state.favorites.filter((x: MediaItem) => mediaItemKey(x) !== key);
      await this.persist();
      return false;
    }
    this.state.favorites = [item].concat(this.state.favorites);
    await this.persist();
    return true;
  }

  history(): HistoryEntry[] {
    return this.state.history.slice();
  }

  async recordPlayed(item: MediaItem): Promise<void> {
    const key = mediaItemKey(item);
    const filtered = this.state.history.filter((h: HistoryEntry) => mediaItemKey(h.item) !== key);
    const entry: HistoryEntry = { item: item, playedAt: Date.now() };
    this.state.history = [entry].concat(filtered).slice(0, 200);
    await this.persist();
  }

  async clearHistory(): Promise<void> {
    this.state.history = [];
    this.state.progress = [];
    await this.persist();
  }

  getProgress(item: MediaItem): number {
    const key = mediaItemKey(item);
    const found = this.state.progress.find((p: PlayProgress) => p.itemKey === key);
    return found !== undefined ? found.positionMs : 0;
  }

  async saveProgress(item: MediaItem, positionMs: number, durationMs: number): Promise<void> {
    const key = mediaItemKey(item);
    const next: PlayProgress = {
      itemKey: key,
      positionMs: Math.max(0, Math.floor(positionMs)),
      durationMs: Math.max(0, Math.floor(durationMs)),
      updatedAt: Date.now(),
    };
    const rest = this.state.progress.filter((p: PlayProgress) => p.itemKey !== key);
    this.state.progress = [next].concat(rest).slice(0, 300);
    await this.persist();
  }

  playerPrefs() {
    return this.state.prefs;
  }

  async savePlayerPrefs(speed: number, volume: number, rememberPosition: boolean, autoPlay: boolean): Promise<void> {
    this.state.prefs = {
      speed: speed,
      volume: volume,
      rememberPosition: rememberPosition,
      autoPlay: autoPlay,
    };
    await this.persist();
  }
}
