/** Dock 模糊度档位定义与双轨共享映射（官方 backgroundBlurStyle 档位 + 同色系兜底透明度）。 */
export const DOCK_BLUR_OFF: string = 'off';
export const DOCK_BLUR_BALANCED: string = 'balanced';
export const DOCK_BLUR_FROSTED: string = 'frosted';

export interface DockBlurOption {
  value: string;
  label: string;
  /** 多语言 key：label 仅在缺译文时作为回退。 */
  labelKey: string;
  hint: string;
}

export const DOCK_BLUR_OPTIONS: DockBlurOption[] = [
  { value: DOCK_BLUR_OFF, label: '关闭', labelKey: 'settings_dock_blur_off', hint: '无模糊，较高兜底不透明度' },
  { value: DOCK_BLUR_BALANCED, label: '均衡', labelKey: 'settings_dock_blur_balanced', hint: 'COMPONENT_REGULAR · 默认' },
  { value: DOCK_BLUR_FROSTED, label: '磨砂', labelKey: 'settings_dock_blur_frosted', hint: 'COMPONENT_THICK · 强模糊' },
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

export function dockAmbientRange(mode: string): number {
  if (mode === DOCK_BLUR_OFF) {
    return 14;
  }
  if (mode === DOCK_BLUR_FROSTED) {
    return 24;
  }
  return 30;
}

/**
 * 光感/明暗与模糊档位融合：在档位基础不透明度上，按连续 ambientBlend（0..1，EMA 平滑）
 * 做 ±range 插值；ambientBlend < 0 时兼容旧离散 ambientLevel。
 */
export function dockScrimFor(mode: string, light: boolean, ambientOn: boolean, ambientLevel: number, ambientBlend: number = -1): string {
  const normalized = normalizeDockBlurMode(mode);
  // 浅色底接近页面白，略降低基础不透明度以免发灰；模糊档越弱仍保防透字。
  let alpha = dockScrimBaseAlpha(normalized);
  if (light) {
    alpha -= 8;
  }
  if (ambientOn) {
    const range = dockAmbientRange(normalized);
    if (ambientBlend >= 0) {
      const blend = Math.max(0, Math.min(1, ambientBlend));
      alpha += (blend - 0.5) * 2 * range;
    } else if (ambientLevel === 2) {
      alpha += range;
    } else if (ambientLevel === 0) {
      alpha -= range;
    }
  }
  alpha = Math.max(92, Math.min(235, Math.round(alpha)));
  // 深色底取「我的」页卡片表面同色系（comp_background_primary ≈ #202224），使 Dock 与 Profile 层级同族；
  // 浅色保持白色（Profile 卡片/页面同为白系）。
  const hex = light ? 'FFFFFF' : '202224';
  return '#' + alpha.toString(16).padStart(2, '0').toUpperCase() + hex;
}

/** 轻量内层表面（搜索框/未选中胶囊）：沿用档位+光感，但基础不透明度按比例降低以保留玻璃层次。 */
export function dockSurfaceFor(mode: string, light: boolean, ambientOn: boolean, ambientLevel: number, ambientBlend: number = -1): string {
  const normalized = normalizeDockBlurMode(mode);
  let alpha = Math.round(dockScrimBaseAlpha(normalized) * 0.62);
  if (light) {
    alpha -= 6;
  }
  if (ambientOn) {
    const range = dockAmbientRange(normalized) * 0.6;
    if (ambientBlend >= 0) {
      const blend = Math.max(0, Math.min(1, ambientBlend));
      alpha += (blend - 0.5) * 2 * range;
    } else if (ambientLevel === 2) {
      alpha += range;
    } else if (ambientLevel === 0) {
      alpha -= range;
    }
  }
  alpha = Math.max(56, Math.min(200, Math.round(alpha)));
  const hex = light ? 'FFFFFF' : '202224';
  return '#' + alpha.toString(16).padStart(2, '0').toUpperCase() + hex;
}
