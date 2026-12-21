/**
 * Global corner-radius tokens — pure HarmonyOS NEXT scale:
 * 24 (dock shell / large profile card, or full capsule) · 20 (ListItemGroup container;
 * dock slider = 24 − 4 inner padding, concentric rule) · 16 (image cards / inputs / popups)
 * · 12 (nested inputs inside a group / small thumbnails) — plus the two semantic shapes:
 * capsule (chips, switches, pill buttons) and circle (avatars / round icon buttons).
 * Never hardcode numeric radii in pages.
 */
export class Radius {
  /** 24vp — floating Dock shell, large user profile card (or full capsule). */
  static readonly large: number = 24;
  /** 20vp — ListItemGroup container shell; Dock slider (24 − 4 padding). */
  static readonly group: number = 20;
  /** 16vp — image cards, inputs, popups / dialogs. */
  static readonly medium: number = 16;
  /** 12vp — nested inputs inside a group card, small thumbnails. */
  static readonly small: number = 12;
  /** Full pill: switches, filter chips, capsule buttons, cover badges. */
  static readonly capsule: number = 999;
  /** Circle: round avatars and circular icon buttons (width === height). */
  static readonly circle: number = 999;
}
