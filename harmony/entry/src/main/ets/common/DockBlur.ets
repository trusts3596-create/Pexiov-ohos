/** Dock 模糊度档位定义与双轨共享映射（官方 backgroundBlurStyle 档位 + 同色系兜底透明度）。 */
export const DOCK_BLUR_OFF: string = 'off';
export const DOCK_BLUR_BALANCED: string = 'balanced';
export const DOCK_BLUR_FROSTED: string = 'frosted';

export interface DockBlurOption {
  value: string;
  label: string;
  hint: string;
}

export const DOCK_BLUR_OPTIONS: DockBlurOption[] = [
  { value: DOCK_BLUR_OFF, label: '关闭', hint: '无模糊，较高兜底不透明度' },
  { value: DOCK_BLUR_BALANCED, label: '均衡', hint: 'COMPONENT_REGULAR · 默认' },
  { value: DOCK_BLUR_FROSTED, label: '磨砂', hint: 'COMPONENT_THICK · 强模糊' },
];

export function normalizeDockBlurMode(value: string | undefined): string {
  if (value === DOCK_BLUR_OFF || value === DOCK_BLUR_BALANCED || value === DOCK_BLUR_FROSTED) {
    return value;
  }
  return DOCK_BLUR_BALANCED;
}

export function dockBlurStyle(mode: string): BlurStyle {
  if (mode === DOCK_BLUR_OFF) {
    return BlurStyle.NONE;
  }
  if (mode === DOCK_BLUR_FROSTED) {
    return BlurStyle.COMPONENT_THICK;
  }
  return BlurStyle.COMPONENT_REGULAR;
}

/** BlurStyleOptions.scale（0–1）模糊强度系数。 */
export function dockBlurScale(mode: string): number {
  if (mode === DOCK_BLUR_OFF) {
    return 0;
  }
  if (mode === DOCK_BLUR_FROSTED) {
    return 1;
  }
  return 0.75;
}

/** DockMotion 动态附加 backdropBlur 的相对系数（关闭档为 0）。 */
export function dockBlurFactor(mode: string): number {
  if (mode === DOCK_BLUR_OFF) {
    return 0;
  }
  if (mode === DOCK_BLUR_FROSTED) {
    return 1;
  }
  return 0.6;
}

/** 各档位同色系兜底的基础不透明度（0–255）：模糊越弱，兜底越实以防透字。 */
export function dockScrimBaseAlpha(mode: string): number {
  if (mode === DOCK_BLUR_OFF) {
    return 217;
  }
  if (mode === DOCK_BLUR_FROSTED) {
    return 128;
  }
  return 166;
}

export function dockScrimFor(mode: string, light: boolean, ambientOn: boolean, ambientLevel: number): string {
  let alpha = dockScrimBaseAlpha(mode);
  if (ambientOn) {
    if (ambientLevel === 2) {
      alpha = Math.min(235, alpha + 28);
    } else if (ambientLevel === 0) {
      alpha = Math.max(92, alpha - 34);
    }
  }
  const hex = light ? 'FFFFFF' : '000000';
  return '#' + alpha.toString(16).padStart(2, '0').toUpperCase() + hex;
}
