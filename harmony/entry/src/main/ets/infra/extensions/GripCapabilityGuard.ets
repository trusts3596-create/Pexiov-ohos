/**
 * infra/extensions/GripCapabilityGuard.ets — 智感握持运行时能力守卫。
 *
 * 职责：能力探测 → 订阅 → 防抖 → 辅助态发布 → 无条件兜底。
 * 红线：只做「辅助显隐 / 高亮」，永不吞掉点击；不支持 / 无权限 / 异常时一律回到
 * holdingHand = 0（未握持），不影响任何可点区域。
 *
 * 底层依赖为 MultimodalAwarenessKit 的 motion 'holdingHandChanged'；探测失败静默旁路。
 */
import { motion } from '@kit.MultimodalAwarenessKit';

/** 握持态：0 未握持 / 1 左手 / 2 右手 / 3 双手。 */
export type GripState = number;

/** 能力探测结果。 */
export enum GripScope {
  UNKNOWN = 0,
  SUPPORTED = 1,
  UNSUPPORTED = 2,
  DENIED = 3,
  ERROR = 4,
}

/** [FILL: extension-id] 握持扩展标识（日志 / 诊断用）。 */
export const GRIP_EXTENSION_ID: string = 'grip.holding-hand';

/** [FILL: grip-scope] 握持作用域：仅 For you 等场景开启（RecommendPage 顶栏高亮）。 */
export const GRIP_SCOPE_FOR_YOU: string = 'for-you';

/** AppStorage 键：当前握持态（0 未握持）。 */
export const GRIP_STORAGE_KEY: string = 'holdingHand';

/** 防抖窗口（ms）：快速抖动不反复切换视觉态。 */
export const GRIP_DEBOUNCE_MS: number = 120;

interface GripDebounce {
  timer: number;
  pending: GripState;
  active: boolean;
}

/**
 * 运行时能力守卫（单例静态类，避免多实例重复订阅）。
 */
export class GripCapabilityGuard {
  private static started: boolean = false;
  private static scope: GripScope = GripScope.UNKNOWN;
  private static lastState: GripState = 0;
  private static debounce: GripDebounce = { timer: -1, pending: 0, active: false };

  /** 探测（并订阅）能力；重复调用幂等。 */
  static start(): void {
    if (GripCapabilityGuard.started) {
      return;
    }
    GripCapabilityGuard.started = true;
    try {
      motion.on('holdingHandChanged', (status: motion.HoldingHandStatus) => {
        GripCapabilityGuard.push(status);
      });
      GripCapabilityGuard.scope = GripScope.SUPPORTED;
      GripCapabilityGuard.publish(0);
    } catch (e) {
      // 801 无能力 / 201 无权限 / 31500001 服务异常 一律旁路，默认态。
      GripCapabilityGuard.fallback(GripScope.UNSUPPORTED);
    }
  }

  /** 取消订阅；与 start() 成对。 */
  static stop(): void {
    if (!GripCapabilityGuard.started) {
      return;
    }
    GripCapabilityGuard.started = false;
    GripCapabilityGuard.clearTimer();
    try {
      if (GripCapabilityGuard.scope === GripScope.SUPPORTED) {
        motion.off('holdingHandChanged');
      }
    } catch (e) {
    }
    GripCapabilityGuard.scope = GripScope.UNKNOWN;
    GripCapabilityGuard.publish(0);
  }

  /** 当前能力结论（诊断 / 设置页显示用）。 */
  static scopeOf(): GripScope {
    return GripCapabilityGuard.scope;
  }

  /** 是否支持智感握持。 */
  static isSupported(): boolean {
    return GripCapabilityGuard.scope === GripScope.SUPPORTED;
  }

  /** 当前（防抖后）握持态；不支持时恒为 0。 */
  static state(): GripState {
    return GripCapabilityGuard.isSupported() ? GripCapabilityGuard.lastState : 0;
  }

  /** 场景是否允许使用辅助高亮（仅 For you）。 */
  static isScopeEnabled(scope: string): boolean {
    return scope === GRIP_SCOPE_FOR_YOU && GripCapabilityGuard.isSupported();
  }

  /** 辅助高亮判定：握持且场景启用时返回 true（永不参与命中测试）。 */
  static shouldHighlight(scope: string): boolean {
    return GripCapabilityGuard.isScopeEnabled(scope) && GripCapabilityGuard.state() > 0;
  }

  /** 收到原生状态：先防抖再发布。 */
  private static push(status: GripState): void {
    if (!GripCapabilityGuard.isSupported()) {
      return;
    }
    GripCapabilityGuard.debounce.pending = GripCapabilityGuard.normalize(status);
    GripCapabilityGuard.clearTimer();
    try {
      GripCapabilityGuard.debounce.timer = setTimeout(() => {
        GripCapabilityGuard.debounce.timer = -1;
        GripCapabilityGuard.publish(GripCapabilityGuard.debounce.pending);
      }, GRIP_DEBOUNCE_MS);
    } catch (e) {
      GripCapabilityGuard.publish(GripCapabilityGuard.debounce.pending);
    }
  }

  private static publish(value: GripState): void {
    GripCapabilityGuard.lastState = GripCapabilityGuard.normalize(value);
    try {
      AppStorage.setOrCreate<number>(GRIP_STORAGE_KEY, GripCapabilityGuard.lastState);
    } catch (e) {
    }
  }

  private static fallback(scope: GripScope): void {
    GripCapabilityGuard.scope = scope;
    GripCapabilityGuard.lastState = 0;
    GripCapabilityGuard.publish(0);
  }

  private static normalize(value: GripState): GripState {
    if (value === 1 || value === 2 || value === 3) {
      return value;
    }
    return 0;
  }

  private static clearTimer(): void {
    if (GripCapabilityGuard.debounce.timer >= 0) {
      try {
        clearTimeout(GripCapabilityGuard.debounce.timer);
      } catch (e) {
      }
      GripCapabilityGuard.debounce.timer = -1;
    }
  }
}