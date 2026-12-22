/**
 * Global motion timing tokens (ms). Tab slider, Dock release, shared-element hero
 * enter/exit and swipe fallbacks share one scale so transitions hand off without
 * a second competing animation or a tail jump.
 */
export class Motion {
  static readonly TAB_SLIDER_MS: number = 320;
  static readonly DOCK_SNAP_MS: number = 320;
  static readonly DOCK_RELEASE_MS: number = 260;
  static readonly DOCK_FADE_MS: number = 180;
  static readonly HERO_ENTER_MS: number = 320;
  static readonly HERO_EXIT_MS: number = 300;
  static readonly FALLBACK_IN_MS: number = 260;
  static readonly FALLBACK_OUT_MS: number = 240;
  static readonly SWIPE_SETTLE_MS: number = 240;
  static readonly SWIPE_DISMISS_MS: number = 200;
  static readonly IMG_SWAP_MS: number = 180;
  /** Dock / 搜索页头共用材质过渡（模糊档位切换 + 低频光感 scrim 缓动）。 */
  static readonly MATERIAL_EASE_MS: number = 620;
}
