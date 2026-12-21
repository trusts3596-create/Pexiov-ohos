/**
 * Global corner-radius tokens — the single source of truth for every rounded surface.
 *
 * Semantic scale (do not hardcode numeric radii in pages; pick the token by component role):
 * - capsule : Dock shell + active tab highlight, Search bar, category/filter/action chips, pill buttons
 * - large   : dialogs, modal panels, bottom-sheet-like containers
 * - medium  : content cards, list rows, panels, menu rows, large covers
 * - small   : compact inner elements — inputs, thumbnails, small in-card blocks
 * - circle  : round avatars and circular icon buttons (component width === height)
 * - badge   : tiny rating / page-count / AI badges on cover corners
 */
export class Radius {
  static readonly capsule: number = 999;
  static readonly large: number = 24;
  static readonly medium: number = 16;
  static readonly small: number = 12;
  static readonly circle: number = 999;
  static readonly badge: number = 8;
}
