import { common } from '@kit.AbilityKit';
import { i18n } from '@kit.LocalizationKit';
import { resourceManager } from '@kit.LocalizationKit';

/**
 * 轻量多语言查表（跟随系统语言，不做应用内切换）。
 *
 * 词条存放在 resources/<locale>/element/string.json（base=简体中文，zh_CN/en_US 为译文），
 * 通过 resourceManager.getStringByNameSync 读取；缺失 key 时回退到调用方给出的简体中文原文，
 * 保证任何缺失/异常情况下都不会裸露原始 key。
 *
 * - `t(key, zh)`：纯文本词条。
 * - `tf(key, zh, ...args)`：带占位符 `%s` / `%d` 的词条（顺序与类型须与词条一致；
 *   读取失败时把参数直接拼进中文回退，避免 `%s` 裸露）。
 * - 语言在启动时由 AppState.init 记录并发布到 AppStorage('appLocale')；
 *   系统语言变化时 EntryAbility.onConfigurationUpdate → I18n.refresh() 重新解析。
 */
export class I18n {
  private static mgr: resourceManager.ResourceManager | undefined = undefined;
  /** 已解析的文案语言：'zh' / 'en'（其余语言回退 zh）。 */
  private static lang: string = 'zh';
  private static ready: boolean = false;

  /** 由 AppState.init 调用：拿到 resourceManager 并解析系统语言。 */
  static init(context: common.Context): void {
    try {
      I18n.mgr = context.resourceManager;
    } catch (e) {
      I18n.mgr = undefined;
    }
    I18n.resolveLang();
  }

  /**
   * 系统语言/配置变化后重新解析。
   * 注意：onConfigurationUpdate 在「旋转」时也会触发；只有语言真正变化（zh↔en）才递增
   * localeTick → Index 按 localeTick 重挂文案，旋转不会触发重挂（状态固化不受影响）。
   */
  static refresh(): void {
    const before = I18n.lang;
    I18n.resolveLang();
    if (I18n.lang !== before) {
      const cur = AppStorage.get<number>('localeTick');
      AppStorage.setOrCreate('localeTick', (cur === undefined ? 0 : cur) + 1);
    }
  }

  private static resolveLang(): void {
    let language: string = 'zh';
    try {
      language = i18n.System.getSystemLanguage();
    } catch (e) {
    }
    const lower = language.toLowerCase();
    // 只有简体中文与英文有译文；其余（含繁体、日文）按简体中文原文显示，不让用户看到空白。
    const next: string = lower.startsWith('en') ? 'en' : 'zh';
    I18n.lang = next;
    AppStorage.setOrCreate('appLocale', next);
  }

  static isEnglish(): boolean {
    return I18n.lang === 'en';
  }

  static language(): string {
    return I18n.lang;
  }

  private static lookup(key: string): string {
    if (I18n.mgr === undefined) {
      return '';
    }
    try {
      return I18n.mgr.getStringByNameSync(key);
    } catch (e) {
      return '';
    }
  }

  /** 纯文本词条：缺 key 时回退中文原文，绝不返回 key 本身。 */
  static t(key: string, zh: string): string {
    const value = I18n.lookup(key);
    return value.length > 0 ? value : zh;
  }

  /** 带占位符的词条：`%s`/`%d` 按顺序替换；缺 key 时把参数填入中文回退的占位符。 */
  static tf(key: string, zh: string, ...args: Array<string | number>): string {
    const value = I18n.lookup(key);
    if (value.length > 0) {
      return I18n.fill(value, args);
    }
    return I18n.fill(zh, args);
  }

  /** 把 `%s`/`%d` 依次替换为参数；`%%` 转义为 `%`；参数不足时保留占位符原样（便于发现排版问题）。 */
  private static fill(template: string, args: Array<string | number>): string {
    let out = '';
    let argIndex = 0;
    let i = 0;
    while (i < template.length) {
      const ch = template.charAt(i);
      if (ch === '%' && i + 1 < template.length) {
        const next = template.charAt(i + 1);
        if (next === '%') {
          out += '%';
          i += 2;
          continue;
        }
        if (next === 's' || next === 'd' || next === 'f') {
          if (argIndex < args.length) {
            out += String(args[argIndex]);
            argIndex += 1;
          } else {
            out += '%' + next;
          }
          i += 2;
          continue;
        }
      }
      out += ch;
      i += 1;
    }
    return out;
  }
}