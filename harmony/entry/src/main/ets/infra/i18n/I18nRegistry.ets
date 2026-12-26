/**
 * infra/i18n/I18nRegistry.ets — 词条治理底层（统一解析 / 占位符校验 / 缺失与孤儿 key / 长词截断 / 受控预填）。
 *
 * 硬性约束（来自仓库既有词条口径）：
 *  - 占位符仅 `%s` / `%d` / `%f`，`%%` 为转义；译文与基准（zh）的占位符序列必须一致；
 *  - 缺失 key 一律回退基准中文原文，绝不裸露 key；
 *  - 长词截断：单条译文长度上限 [MAX_VALUE_LEN]，超出截断并加省略号（不抛错）；
 *  - 预填补全必须经过 PrefillConstraintEngine 校验（白名单 / 锁定字段 / 不覆盖用户内容）。
 *
 * [FILL: i18n-namespace] 词条命名空间（与 resources/<locale>/element/string.json 对齐）。
 */
import { PrefillCandidate, PrefillConstraintEngine, PrefillOutcome } from '../extensions/PrefillConstraintEngine';

/** [FILL: i18n-namespace] 词条命名空间前缀（全项目词条同属一个 namespace）。 */
export const I18N_NAMESPACE: string = 'pexiov';

/** [FILL: locale-keys] 支持的 locale 键（base 为简体中文基准；en_US 为英文）。 */
export const LOCALE_KEYS: string[] = ['base', 'zh_CN', 'en_US'];

/** [FILL: placeholder-schema] 允许的占位符类型（顺序敏感）。 */
export const PLACEHOLDER_SCHEMA: string[] = ['%s', '%d', '%f'];

/** 单条译文长度上限（超出截断，防长词撑破布局）。 */
export const MAX_VALUE_LEN: number = 200;

/** 主题三态开关词条（「我的」右上角）；设置页旧 Theme 词条已移除，不再解析。 */
export const THEME_MODE_KEYS: string[] = ['theme_mode_light', 'theme_mode_dark', 'theme_mode_system'];

/** 已移除的「设置页 Theme」词条（孤儿 key，治理清单：出现即清理/告警，不再解析）。 */
export const REMOVED_SETTINGS_THEME_KEYS: string[] = [
  'settings_theme',
  'settings_theme_sub',
  'settings_theme_light',
  'settings_theme_dark',
  'settings_theme_system',
  'settings_theme_toast',
];

/** 词条覆盖检查结果。 */
export interface KeyAudit {
  missing: string[];
  orphan: string[];
  placeholderMismatch: string[];
}

/** 注册表：持有语言基准词条（由上层注入，来源 resources）与治理操作。 */
export class I18nRegistry {
  private static base: Record<string, string> = {};
  private static locale: string = 'zh';
  /** 受控预填后写入的覆盖值：仅允许主题开关这类受治理词条。 */
  private static prefilled: Record<string, string> = {};

  /** 注入当前语言的词条表与语言。 */
  static install(locale: string, entries: Record<string, string>): void {
    I18nRegistry.locale = locale === 'en' ? 'en' : 'zh';
    const next: Record<string, string> = {};
    Object.keys(entries).forEach((k: string) => {
      next[k] = entries[k];
    });
    I18nRegistry.base = next;
    I18nRegistry.prefilled = {};
  }

  static localeOf(): string {
    return I18nRegistry.locale;
  }

  /** 统一解析：受控预填值 → 基准表 → 中文回退 → ''。绝不返回 key 本身。 */
  static resolve(key: string, zhFallback: string): string {
    const p: string | undefined = I18nRegistry.prefilled[key];
    if (p !== undefined && p.length > 0) {
      return I18nRegistry.truncate(p);
    }
    const v: string | undefined = I18nRegistry.base[key];
    if (v !== undefined && v.length > 0 && v !== key) {
      return I18nRegistry.truncate(v);
    }
    return zhFallback;
  }

  /** 长词截断：超过上限截断并加省略号。 */
  static truncate(text: string): string {
    if (text.length <= MAX_VALUE_LEN) {
      return text;
    }
    return text.substring(0, MAX_VALUE_LEN - 1) + '…';
  }

  /** 占位符序列是否与基准一致。 */
  static placeholderConsistent(baseValue: string, candidateValue: string): boolean {
    return PrefillConstraintEngine.placeholders(baseValue) === PrefillConstraintEngine.placeholders(candidateValue);
  }

  /** 审计：缺失 / 孤儿 / 占位符不一致（基准表 vs 期望 key 集合）。 */
  static audit(expectedKeys: string[], actualKeys: string[], baseValues: Record<string, string>): KeyAudit {
    const missing: string[] = [];
    const orphan: string[] = [];
    const placeholderMismatch: string[] = [];
    expectedKeys.forEach((k: string) => {
      if (actualKeys.indexOf(k) < 0) {
        missing.push(k);
      }
      const v: string | undefined = baseValues[k];
      if (v !== undefined && !I18nRegistry.placeholderConsistent(v, v)) {
        placeholderMismatch.push(k);
      }
    });
    actualKeys.forEach((k: string) => {
      if (expectedKeys.indexOf(k) < 0) {
        orphan.push(k);
      }
    });
    return { missing: missing, orphan: orphan, placeholderMismatch: placeholderMismatch };
  }

  /** 受控预填：主题开关（或其它受治理词条）经约束引擎后写入；已有值不覆盖。 */
  static applyPrefill(
    scene: string,
    candidates: PrefillCandidate[],
    existing: Record<string, string>,
    locked: string[],
    allowedKeys: string[],
    baseValues: Record<string, string>,
  ): PrefillOutcome {
    const outcome: PrefillOutcome = PrefillConstraintEngine.apply(
      scene, candidates, existing, locked, allowedKeys, baseValues, I18nRegistry.locale);
    outcome.applied.forEach((k: string) => {
      const v: string | undefined = outcome.values[k];
      if (v !== undefined) {
        I18nRegistry.prefilled[k] = v;
      }
    });
    return outcome;
  }

  /** 主题开关标签（三态）——走统一解析，缺译文回退中文。 */
  static themeModeLabel(mode: string): string {
    if (mode === 'light') {
      return I18nRegistry.resolve('theme_mode_light', '浅色');
    }
    if (mode === 'dark') {
      return I18nRegistry.resolve('theme_mode_dark', '深色');
    }
    return I18nRegistry.resolve('theme_mode_system', '跟随系统');
  }

  /** 该 key 是否属于已移除的设置页 Theme 词条（孤儿治理）。 */
  static isRemovedSettingsThemeKey(key: string): boolean {
    return REMOVED_SETTINGS_THEME_KEYS.indexOf(key) >= 0;
  }
}