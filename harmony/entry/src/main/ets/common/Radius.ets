/**
 * Global corner-radius tokens backed by HarmonyOS official system float resources
 * ($r('sys.float.corner_radius_level*') from the local API 26 SDK sysResource table):
 *   level12 = 24vp · level10 = 20vp · level8 = 16vp · level6 = 12vp · level4 = 8vp
 * capsule / circle are geometry-derived (component height / 2), not design radii.
 * Never hardcode numeric radii in pages.
 */
export class Radius {
  /** 24vp (corner_radius_level12) — floating Dock shell, large user profile card. */
  static get large(): Resource {
    return $r('sys.float.corner_radius_level12');
  }

  /** 20vp (corner_radius_level10) — ListItemGroup container; Dock slider (24 − 4 padding). */
  static get group(): Resource {
    return $r('sys.float.corner_radius_level10');
  }

  /** 16vp (corner_radius_level8) — image cards, inputs, popups / dialogs. */
  static get medium(): Resource {
    return $r('sys.float.corner_radius_level8');
  }

  /** 12vp (corner_radius_level6) — nested inputs inside a group card, small thumbnails. */
  static get small(): Resource {
    return $r('sys.float.corner_radius_level6');
  }

  /** 8vp (corner_radius_level4) — cover corner badges. */
  static get badge(): Resource {
    return $r('sys.float.corner_radius_level4');
  }

  /** Full pill: switches, filter chips, capsule buttons (height / 2 geometry). */
  static readonly capsule: number = 999;

  /** Circle: round avatars and circular icon buttons (width === height / 2 geometry). */
  static readonly circle: number = 999;
}
