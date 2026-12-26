import { I18n } from './I18n';

/**
 * 统一预填接口（PrefillProvider）+ 本地约束校验/合并/降级。
 *
 * 本地既有约束（沿用 I18n 既有回退链路与占位符一致性口径）：
 *   1. key 必须在白名单内（由调用方传入 = 本模块已声明的词条 key 集合），防止写入未知/违规 key；
 *   2. value 非空、无换行控制字符、长度 ≤ MAX_VALUE_LEN（长文案截断/丢弃，不提交）；
 *   3. 占位符（%s/%d/%f）数量与顺序必须与基准（zh 词条）完全一致，否则整条丢弃；
 *   4. 语言必须与当前 I18n.language() 一致（按场景/语种拉取，不匹配即降级忽略）；
 *   5. 只填补缺失/未锁定字段：已有用户编辑/手动确认的内容（locked 集合）一律不覆盖；
 *   6. 任一校验失败 → 回退既有资源值（或调用方给出的中文回退），绝不裸露原始 key。
 *
 * 使用方式（SearchPage 历史/热门标签候选预填即按此接入）：
 *   const merged = Prefill.apply(scene, candidates, existing, locked, allowKeys);
 */
export const PREFILL_MAX_VALUE_LEN: number = 200;

/** 单条预填候选：key + 目标语种 + 候选值（+可选优先级，数值越大越优先）。 */
export interface PrefillItem {
  key: string;
  lang: string;
  value: string;
  priority?: number;
}

/** 预填提供者契约：按场景/语种返回候选（可来自远端或本地资源）；失败时必须返回空数组而不是抛错。 */
export interface PrefillProvider {
  readonly id: string;
  provide(scene: string, lang: string): Array<PrefillItem>;
}

/** 预填应用结果：applied 命中的 key，skipped 被约束拦截的 key（用于可观测性）。 */
export interface PrefillResult {
  values: Record<string, string>;
  applied: Array<string>;
  skipped: Array<string>;
}

/** 本地约束校验器（纯函数，可单测）。 */
export class PrefillGuard {
  /** 占位符序列：%s/%d/%f 按出现顺序提取为字符数组（%% 忽略）。 */
  static placeholders(text: string): string {
    let out = '';
    let i = 0;
    while (i < text.length) {
      const ch = text.charAt(i);
      if (ch === '%' && i + 1 < text.length) {
        const next = text.charAt(i + 1);
        if (next === '%') {
          i += 2;
          continue;
        }
        if (next === 's' || next === 'd' || next === 'f') {
          out += next;
          i += 2;
          continue;
        }
      }
      i += 1;
    }
    return out;
  }

  /** 校验单条候选：返回 '' 表示通过，否则返回拒绝原因。 */
  static validate(item: PrefillItem, lang: string, baseValue: string, allowedKeys: Array<string>): string {
    if (item === undefined || item === null) {
      return 'null-item';
    }
    if (typeof item.key !== 'string' || item.key.length === 0) {
      return 'empty-key';
    }
    if (allowedKeys.indexOf(item.key) < 0) {
      return 'key-not-allowed';
    }
    if (item.lang !== lang) {
      return 'lang-mismatch';
    }
    if (typeof item.value !== 'string' || item.value.length === 0 || item.value.trim().length === 0) {
      return 'empty-value';
    }
    if (item.value.length > PREFILL_MAX_VALUE_LEN) {
      return 'value-too-long';
    }
    if (item.value.indexOf('\n') >= 0 || item.value.indexOf('\r') >= 0 || item.value.indexOf('\t') >= 0) {
      return 'control-char';
    }
    if (item.value === item.key) {
      return 'raw-key-value';
    }
    // 占位符一致性：仅当基准值非空时校验（缺基准时按本地既有回退，不放大自由度）。
    if (baseValue.length > 0) {
      const want = PrefillGuard.placeholders(baseValue);
      const got = PrefillGuard.placeholders(item.value);
      if (want !== got) {
        return 'placeholder-mismatch';
      }
    }
    return '';
  }
}

/** 预填合并入口：过滤 → 校验 → 按优先级合并（仅填补缺失/未锁定字段）→ 失败回退既有值。 */
export class Prefill {
  static apply(scene: string, candidates: Array<PrefillItem>, existing: Record<string, string>,
    locked: Array<string>, allowedKeys: Array<string>, baseValues: Record<string, string>): PrefillResult {
    const values: Record<string, string> = {};
    const applied: Array<string> = [];
    const skipped: Array<string> = [];
    const keys = Object.keys(existing);
    keys.forEach((k: string) => {
      values[k] = existing[k];
    });
    const lang = I18n.language();
    // 规范化并排序（优先级高的先到）。
    const sorted: Array<PrefillItem> = [];
    candidates.forEach((c: PrefillItem) => sorted.push(c));
    sorted.sort((a: PrefillItem, b: PrefillItem) => (b.priority ?? 0) - (a.priority ?? 0));
    const seen: Array<string> = [];
    sorted.forEach((item: PrefillItem) => {
      const baseValue = baseValues[item !== undefined && item !== null ? item.key : ''] ?? '';
      const reason = PrefillGuard.validate(item, lang, baseValue, allowedKeys);
      if (reason.length > 0) {
        skipped.push(item !== undefined && item !== null && typeof item.key === 'string' ? item.key : '?');
        return;
      }
      if (locked.indexOf(item.key) >= 0) {
        skipped.push(item.key);
        return;
      }
      if (seen.indexOf(item.key) >= 0) {
        return;
      }
      // 仅填补缺失字段：已有非空值不覆盖（用户已编辑/已加载的优先）。
      const cur = values[item.key];
      if (cur !== undefined && cur.length > 0) {
        skipped.push(item.key);
        return;
      }
      values[item.key] = item.value;
      seen.push(item.key);
      applied.push(item.key);
    });
    // 补齐缺失 key 的既有回退（绝不裸露 key）。
    allowedKeys.forEach((k: string) => {
      if (values[k] === undefined) {
        values[k] = baseValues[k] ?? '';
      }
    });
    const r: PrefillResult = { values: values, applied: applied, skipped: skipped };
    return r;
  }
}