/**
 * Shared-element (hero) transition registry.
 * Source anchors register their heroId while mounted (ref-counted: the grid card
 * and the detail cover behind a viewer may share one id); the destination page
 * checks liveness to decide between geometryTransition morph and fade/scale fallback.
 * IDs are prefixed by the source tab so the same illust opened from different tabs
 * never shares an anchor.
 */
export function heroIdFor(tab: string, itemId: number): string {
  return 'hero_' + tab + '_' + itemId;
}

export class HeroAnchor {
  private static alive: Map<string, number> = new Map<string, number>();

  static enter(id: string): void {
    if (id.length === 0) {
      return;
    }
    const n = HeroAnchor.alive.get(id);
    HeroAnchor.alive.set(id, n === undefined ? 1 : n + 1);
  }

  static leave(id: string): void {
    if (id.length === 0) {
      return;
    }
    const n = HeroAnchor.alive.get(id);
    if (n === undefined) {
      return;
    }
    if (n <= 1) {
      HeroAnchor.alive.delete(id);
    } else {
      HeroAnchor.alive.set(id, n - 1);
    }
  }

  static isAlive(id: string): boolean {
    return id.length > 0 && HeroAnchor.alive.has(id);
  }
}
