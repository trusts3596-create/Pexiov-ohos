/**
 * infra/extensions/PrefillConstraintEngine.ets — 本地预填约束引擎（底层权威实现）。
 *
 * 约束（硬性，不可绕过 —— 与 ArkTS 既有 `common/Prefill.ets` 及共享层 `shared/translation/Prefill.kt` 同口径）：
 *  1. key 必须在白名单内；2. value 非空、无换行/制表等控制字符、长度 ≤ [MAX_VALUE_LEN]；
 *  3. 占位符（%s/%d/%f，%% 忽略）序列与基准（zh 词条）完全一致；4. 语言必须与当前语言一致；
 *  5. 只填补缺失 / 未锁定字段，用户已编辑或已确认的内容一律不覆盖；
 *  6. 校验失败 → 回退既有值 / 基准值，绝不裸露原始 key。
 */
export const MAX_VALUE_LEN: number = 200;

/** [FILL: prefill-source-key] 预填来源标识（本地候选 / 远端 / 主题词条）。 */
export const PREFILL_SOURCE_LOCAL: string = 'local-resources';
export const PREFILL_SOURCE_REMOTE: string = 'remote-translation';
export const PREFILL_SOURCE_THEME: string = 'theme-mode-labels';

/** 单条候选。 */
export interface PrefillCandidate {
  key: string;
  lang: string;
  value: string;
  priority?: number;
}

/** 候选提供者：按场景/语种返回候选；失败返回空数组，不抛错。 */
export interface PrefillProvider {
  id: string;
  provide(scene: string, lang: string): PrefillCandidate[];
}

/** 合并结果：values 为最终值，applied 为命中键，skipped 为被拦截键（可观测）。 */
export interface PrefillOutcome {
  scene: string;
  values: Record<string, string>;
  applied: string[];
  skipped: string[];
}

/** 约束校验器（纯函数）。 */
export class PrefillConstraintEngine {
  /** 占位符序列（%s/%d/%f，按出现顺序；%% 忽略）。 */
  static placeholders(text: string): string {
    let out: string = '';
    let i: number = 0;
    while (i < text.length) {
      const ch: string = text.charAt(i);
      if (ch === '%' && i + 1 < text.length) {
        const next: string = text.charAt(i + 1);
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

  /** 校验单条候选：'' 通过，否则返回拒绝原因。 */
  static validate(item: PrefillCandidate, lang: string, baseValue: string, allowedKeys: string[]): string {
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
    if (item.value.length > MAX_VALUE_LEN) {
      return 'value-too-long';
    }
    if (item.value.indexOf('\n') >= 0 || item.value.indexOf('\r') >= 0 || item.value.indexOf('\t') >= 0) {
      return 'control-char';
    }
    if (item.value === item.key) {
      return 'raw-key-value';
    }
    if (baseValue.length > 0 && PrefillConstraintEngine.placeholders(baseValue) !== PrefillConstraintEngine.placeholders(item.value)) {
      return 'placeholder-mismatch';
    }
    return '';
  }

  /**
   * 合并入口：候选排序（priority 降序）→ 校验 → 锁定/已有值跳过 → 未锁定缺失位写入 → 兜底回退基准值。
   */
  static apply(
    scene: string,
    candidates: PrefillCandidate[],
    existing: Record<string, string>,
    locked: string[],
    allowedKeys: string[],
    baseValues: Record<string, string>,
    lang: string,
  ): PrefillOutcome {
    const values: Record<string, string> = {};
    const applied: string[] = [];
    const skipped: string[] = [];
    Object.keys(existing).forEach((k: string) => {
      values[k] = existing[k];
    });
    const sorted: PrefillCandidate[] = [];
    candidates.forEach((c: PrefillCandidate) => {
      sorted.push(c);
    });
    sorted.sort((a: PrefillCandidate, b: PrefillCandidate) => (b.priority ?? 0) - (a.priority ?? 0));
    const seen: string[] = [];
    sorted.forEach((item: PrefillCandidate) => {
      const baseValue: string = (item !== undefined && item !== null && typeof item.key === 'string') ? (baseValues[item.key] ?? '') : '';
      const reason: string = PrefillConstraintEngine.validate(item, lang, baseValue, allowedKeys);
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
      const cur: string | undefined = values[item.key];
      if (cur !== undefined && cur.length > 0) {
        skipped.push(item.key);
        return;
      }
      values[item.key] = item.value;
      seen.push(item.key);
      applied.push(item.key);
    });
    allowedKeys.forEach((k: string) => {
      if (values[k] === undefined) {
        values[k] = baseValues[k] ?? '';
      }
    });
    return { scene: scene, values: values, applied: applied, skipped: skipped };
  }

  /** 幂等填充：已有非空值视为用户确认内容，永不被覆盖。 */
  static fillIfEmpty(values: Record<string, string>, key: string, fallback: string): string {
    const cur: string | undefined = values[key];
    if (cur !== undefined && cur.length > 0) {
      return cur;
    }
    const next: string = fallback.trim().length > 0 ? fallback : '';
    values[key] = next;
    return next;
  }
}

/** 底层 Provider 注册表（供上层按 id 接入；自动过约束）。 */
export class PrefillSourceRegistry {
  private static providers: PrefillProvider[] = [];

  static register(provider: PrefillProvider): void {
    if (provider === undefined || provider === null || typeof provider.id !== 'string') {
      return;
    }
    const hit: number = PrefillSourceRegistry.providers.findIndex((p: PrefillProvider) => p.id === provider.id);
    if (hit >= 0) {
      PrefillSourceRegistry.providers[hit] = provider;
    } else {
      PrefillSourceRegistry.providers.push(provider);
    }
  }

  static candidatesOf(scene: string, lang: string, allowedIds: string[]): PrefillCandidate[] {
    const out: PrefillCandidate[] = [];
    PrefillSourceRegistry.providers.forEach((p: PrefillProvider) => {
      if (allowedIds.length > 0 && allowedIds.indexOf(p.id) < 0) {
        return;
      }
      try {
        const list: PrefillCandidate[] = p.provide(scene, lang);
        list.forEach((c: PrefillCandidate) => {
          out.push(c);
        });
      } catch (e) {
      }
    });
    return out;
  }
}