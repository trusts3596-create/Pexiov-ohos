/** 分段器/子选项胶囊切换共享动画配置（仅作用于选中胶囊，不触发整页列表重建）。 */
export const SEGMENT_SWITCH_MS: number = 200;
export const SEGMENT_SWITCH_CURVE: Curve = Curve.EaseOut;
export const SEGMENT_SCALE_IDLE: number = 0.97;

/** 可覆盖式动画执行：新一次切换自然覆盖上一次 animateTo，异常时直接落状态避免锁死。 */
export function segmentAnimate(ctx: UIContext, action: () => void): void {
  try {
    ctx.animateTo({ duration: SEGMENT_SWITCH_MS, curve: SEGMENT_SWITCH_CURVE }, action);
  } catch (e) {
    action();
  }
}
