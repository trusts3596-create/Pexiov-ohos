/**
 * Shared-element (hero) transition registry.
 * Two independent namespaces:
 *  - source anchors: grid card covers (mounted + visible-in-viewport tracking)
 *  - cover anchors: detail cover behind an open viewer
 * Geometry ids stay `hero_<tab>_<id>`; liveness checks gate geometryTransition so a
 * recycled or off-screen card degrades to in-place fade/scale instead of flying to
 * stale screen coordinates.
 */
export function heroIdFor(tab: string, itemId: number): string {
  return 'hero_' + tab + '_' + itemId;
}

export class HeroAnchor {
  private static sources: Map<string, number> = new Map<string, number>();
  private static sourceVisible: Map<string, boolean> = new Map<string, boolean>();
  private static covers: Map<string, number> = new Map<string, number>();

  static enterSource(id: string): void {
    if (id.length === 0) {
      return;
    }
    const n = HeroAnchor.sources.get(id);
    HeroAnchor.sources.set(id, n === undefined ? 1 : n + 1);
    if (!HeroAnchor.sourceVisible.has(id)) {
      HeroAnchor.sourceVisible.set(id, true);
    }
  }

  static leaveSource(id: string): void {
    if (id.length === 0) {
      return;
    }
    const n = HeroAnchor.sources.get(id);
    if (n === undefined) {
      return;
    }
    if (n <= 1) {
      HeroAnchor.sources.delete(id);
      HeroAnchor.sourceVisible.delete(id);
    } else {
      HeroAnchor.sources.set(id, n - 1);
    }
  }

  static setSourceVisible(id: string, visible: boolean): void {
    if (id.length > 0 && HeroAnchor.sources.has(id)) {
      HeroAnchor.sourceVisible.set(id, visible);
    }
  }

  /** 源卡片已挂载且在视口内，才允许几何飞回。 */
  static sourceUsable(id: string): boolean {
    return id.length > 0 && HeroAnchor.sources.has(id) && HeroAnchor.sourceVisible.get(id) !== false;
  }

  static enterCover(id: string): void {
    if (id.length === 0) {
      return;
    }
    const n = HeroAnchor.covers.get(id);
    HeroAnchor.covers.set(id, n === undefined ? 1 : n + 1);
  }

  static leaveCover(id: string): void {
    if (id.length === 0) {
      return;
    }
    const n = HeroAnchor.covers.get(id);
    if (n === undefined) {
      return;
    }
    if (n <= 1) {
      HeroAnchor.covers.delete(id);
    } else {
      HeroAnchor.covers.set(id, n - 1);
    }
  }

  static coverAlive(id: string): boolean {
    return id.length > 0 && HeroAnchor.covers.has(id);
  }
}
