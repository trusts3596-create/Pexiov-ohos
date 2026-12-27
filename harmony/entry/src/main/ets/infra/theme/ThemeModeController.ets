/**
 * infra/theme/ThemeModeController.ets — 主题三态底层控制器。
 *
 * 职责：统一管理 `system | light | dark` 的切换、持久化、旧设置页偏好迁移、
 * 系统深浅色变更同步与异常回退。上层（Profile 右上角开关 / AppState）只调接口，不直接碰颜色。
 *
 * 红线：
 *  - 默认 `system`（对应 ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET，跟随系统）；
 *  - 仅有「我的」右上角三态开关可切换；「设置」页不再有 Theme 入口；
 *  - 禁止在组件内硬编码色值（颜色一律走 Theme 语义 token）。
 */
export type ThemeMode = 'system' | 'light' | 'dark';

/** [FILL: theme-storage-key] 新存储键（与旧 KEY_THEME `ui.theme` 解耦，便于迁移）。 */
export const THEME_STORAGE_KEY: string = 'infra.theme.mode';

/** 旧设置页曾使用的存储键：用于一次性迁移。 */
export const LEGACY_THEME_STORAGE_KEY: string = 'ui.theme';

/** 默认主题：跟随系统（COLOR_MODE_NOT_SET）。 */
export const THEME_DEFAULT: ThemeMode = 'system';

/** AppStorage 键：主题变更 tick，驱动整棵 UI 重新取值。 */
export const THEME_TICK_KEY: string = 'themeTick';

/** 三态顺序（循环开关：system → light → dark → system）。 */
export const THEME_ORDER: ThemeMode[] = ['system', 'light', 'dark'];

/** 持久化抽象（注入便于单测；默认由 ArkTS Prefs 适配）。 */
export interface ThemeStorage {
  getString(key: string, def: string): Promise<string>;

  putString(key: string, value: string): Promise<void>;

  remove(key: string): Promise<void>;
}

/** 释放器：允许上层注入「应用颜色模式」回调，避免直接依赖 EntryAbility。 */
export interface ThemeApplier {
  apply(mode: ThemeMode, isDark: boolean): void;
}

function normalizeMode(raw: string): ThemeMode {
  if (raw === 'light' || raw === 'dark' || raw === 'system') {
    return raw;
  }
  return THEME_DEFAULT;
}

/**
 * 三态主题控制器（静态单例；状态仅此一份，避免双入口分叉）。
 */
export class ThemeModeController {
  private static mode: ThemeMode = THEME_DEFAULT;
  private static storage: ThemeStorage | undefined = undefined;
  private static applier: ThemeApplier | undefined = undefined;
  private static initialized: boolean = false;
  private static systemDark: boolean = true;

  /** 初始化：读存储（新键 → 迁移旧键 → 默认 system），并应用。异常回退 system。 */
  static async init(storage: ThemeStorage): Promise<ThemeMode> {
    ThemeModeController.storage = storage;
    let next: ThemeMode = THEME_DEFAULT;
    try {
      const stored: string = await storage.getString(THEME_STORAGE_KEY, '');
      if (stored.length > 0) {
        next = normalizeMode(stored);
      } else {
        // 迁移旧设置页偏好（ui.theme）：旧页曾默认写入 dark，因此不能把 dark 当作显式选择；
        // 仅当旧值明确为 light/dark 且用户确实在旧页面切过（旧键值存在且新键缺失）时沿用。
        // 为守住「默认跟随系统（COLOR_MODE_NOT_SET）」，仅迁移 light（旧页只有切换后才会写 light）。
        const legacy: string = await storage.getString(LEGACY_THEME_STORAGE_KEY, '');
        if (legacy === 'light') {
          next = 'light';
        } else {
          next = THEME_DEFAULT;
        }
        await storage.putString(THEME_STORAGE_KEY, next);
        await storage.remove(LEGACY_THEME_STORAGE_KEY);
      }
    } catch (e) {
      next = THEME_DEFAULT;
    }
    ThemeModeController.mode = next;
    ThemeModeController.initialized = true;
    ThemeModeController.emit();
    return next;
  }

  /** 注册颜色应用器（由 EntryAbility/AppState 注入 setColorMode 与 Theme token）。 */
  static setApplier(applier: ThemeApplier): void {
    ThemeModeController.applier = applier;
  }

  static current(): ThemeMode {
    return ThemeModeController.mode;
  }

  static isInitialized(): boolean {
    return ThemeModeController.initialized;
  }

  /** 切换（应用 + 通知 + 持久化）；不合法值回退 system。
   *  同步先 emit 再异步落盘，保证切态同帧重绘系统栏/窗口底色，不让持久化 await 拖到下一帧。 */
  static async set(mode: ThemeMode): Promise<ThemeMode> {
    const next: ThemeMode = normalizeMode(mode as string);
    ThemeModeController.mode = next;
    ThemeModeController.emit();
    try {
      if (ThemeModeController.storage !== undefined) {
        await ThemeModeController.storage.putString(THEME_STORAGE_KEY, next);
      }
    } catch (e) {
    }
    return next;
  }

  /** 循环到下一个（system → light → dark → system），用于右上角紧凑开关。 */
  static async cycle(): Promise<ThemeMode> {
    const idx: number = THEME_ORDER.indexOf(ThemeModeController.mode);
    const next: ThemeMode = THEME_ORDER[(idx + 1) % THEME_ORDER.length];
    return ThemeModeController.set(next);
  }

  /** 系统深浅色变化：仅在 system 模式下重新应用；其它模式保持用户选择。 */
  static onSystemChange(isDark: boolean): void {
    ThemeModeController.systemDark = isDark;
    if (ThemeModeController.mode === 'system') {
      ThemeModeController.emit();
    }
  }

  /** 当前有效是否深色（system 跟随系统快照，light/dark 固定）。 */
  static isDark(): boolean {
    if (ThemeModeController.mode === 'light') {
      return false;
    }
    if (ThemeModeController.mode === 'dark') {
      return true;
    }
    return ThemeModeController.systemDark;
  }

  /** COLOR_MODE：system → NOT_SET；light → LIGHT；dark → DARK。 */
  static colorModeName(): string {
    if (ThemeModeController.mode === 'light') {
      return 'light';
    }
    if (ThemeModeController.mode === 'dark') {
      return 'dark';
    }
    return 'system';
  }

  /** 三态标签 key（词条在 i18n 注册表，主题开关专用；已从设置页 Theme 词条迁移）。 */
  static labelKey(mode: ThemeMode): string {
    if (mode === 'light') {
      return 'theme_mode_light';
    }
    if (mode === 'dark') {
      return 'theme_mode_dark';
    }
    return 'theme_mode_system';
  }

  /** 通知：先同步应用器（同帧写系统栏/窗口底色），再 bump tick 触发 UI 重新取值。 */
  private static emit(): void {
    try {
      if (ThemeModeController.applier !== undefined) {
        ThemeModeController.applier.apply(ThemeModeController.mode, ThemeModeController.isDark());
      }
    } catch (e) {
    }
    try {
      const cur: number = AppStorage.get<number>(THEME_TICK_KEY) ?? 0;
      AppStorage.setOrCreate<number>(THEME_TICK_KEY, cur + 1);
    } catch (e) {
    }
  }
}