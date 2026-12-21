/**
 * Shared-element (hero) transition registry.
 * Source cover cards register their heroId while mounted; the destination page
 * checks liveness to decide between geometryTransition morph and fade/scale fallback.
 * IDs are prefixed by the source tab so the same illust opened from different tabs
 * never shares an anchor.
 */
export function heroIdFor(tab: string, itemId: number): string {
  return 'hero_' + tab + '_' + itemId;
}

export class HeroAnchor {
  private static alive: Set<string> = new Set<string>();

  static enter(id: string): void {
    if (id.length > 0) {
      HeroAnchor.alive.add(id);
    }
  }

  static leave(id: string): void {
    if (id.length > 0) {
      HeroAnchor.alive.delete(id);
    }
  }

  static isAlive(id: string): boolean {
    return id.length > 0 && HeroAnchor.alive.has(id);
  }
}
