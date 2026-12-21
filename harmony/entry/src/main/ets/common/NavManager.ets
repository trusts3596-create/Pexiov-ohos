import { inputMethod } from '@kit.IMEKit';
import { Route, ROUTE_ACTOR, ROUTE_DETAIL, ROUTE_NOVEL_READER, ROUTE_VIEWER } from './Router';

export type BackHandler = () => boolean;

interface OverlayEntry {
  id: string;
  close: () => void;
}

/** Stable identity of a route target, used to avoid pushing the same page twice. */
export function routeIdentity(route: Route): string {
  if (route.name === ROUTE_DETAIL) {
    return 'detail:' + (route.illust !== undefined ? route.illust.id : 0);
  }
  if (route.name === ROUTE_VIEWER) {
    return 'viewer:' + (route.illust !== undefined ? route.illust.id : 0);
  }
  if (route.name === ROUTE_ACTOR) {
    return 'actor:' + route.userId;
  }
  if (route.name === ROUTE_NOVEL_READER) {
    return 'novel:' + (route.novel !== undefined ? route.novel.id : 0);
  }
  return route.name;
}

/**
 * Central coordinator for system back handling and page navigation state.
 * Back priority (evaluated by the @Entry Index.onBackPress): top overlay -> keyboard ->
 * visible page interceptor (search editing / search results / hidden-media sub-pages) ->
 * route stack pop -> tab history -> system default (move task to background).
 */
export class NavManager {
  private static overlays: OverlayEntry[] = [];
  private static interceptors: Map<string, BackHandler> = new Map<string, BackHandler>();
  private static keyboardVisible: boolean = false;

  // ---------- overlays / popups / sheets ----------

  static registerOverlay(id: string, close: () => void): void {
    NavManager.unregisterOverlay(id);
    NavManager.overlays.push({ id: id, close: close });
  }

  static unregisterOverlay(id: string): void {
    NavManager.overlays = NavManager.overlays.filter((entry: OverlayEntry) => entry.id !== id);
  }

  /** Unregister only when the stored closer is still the given one (safe across remounts). */
  static unregisterOverlayIf(id: string, close: () => void): void {
    NavManager.overlays = NavManager.overlays.filter((entry: OverlayEntry) => !(entry.id === id && entry.close === close));
  }

  static hasOverlay(): boolean {
    return NavManager.overlays.length > 0;
  }

  /** Close the top-most registered overlay. Returns true when something was closed. */
  static closeTopOverlay(): boolean {
    if (NavManager.overlays.length === 0) {
      return false;
    }
    const top = NavManager.overlays[NavManager.overlays.length - 1];
    NavManager.overlays.pop();
    try {
      top.close();
    } catch (e) {
    }
    return true;
  }

  // ---------- page-level back interceptors ----------

  /** Register (or replace) the back interceptor for a scope, e.g. "tab:search" or "route:detail:123". */
  static setInterceptor(scope: string, handler: BackHandler): void {
    NavManager.interceptors.set(scope, handler);
  }

  static removeInterceptor(scope: string): void {
    NavManager.interceptors.delete(scope);
  }

  /** Remove only when the registered handler is still the given one (safe across remounts). */
  static removeInterceptorIf(scope: string, handler: BackHandler): void {
    const current = NavManager.interceptors.get(scope);
    if (current !== undefined && current === handler) {
      NavManager.interceptors.delete(scope);
    }
  }

  /** Invoke the interceptor registered for the scope; true means the back press was consumed. */
  static runInterceptor(scope: string): boolean {
    const handler = NavManager.interceptors.get(scope);
    if (handler === undefined) {
      return false;
    }
    try {
      return handler();
    } catch (e) {
      return false;
    }
  }

  // ---------- soft keyboard ----------

  static setKeyboardVisible(visible: boolean): void {
    NavManager.keyboardVisible = visible;
  }

  static isKeyboardVisible(): boolean {
    return NavManager.keyboardVisible;
  }

  /** Ask the input method service to hide the soft keyboard. */
  static async hideKeyboard(): Promise<void> {
    try {
      await inputMethod.getController().stopInputSession();
      NavManager.keyboardVisible = false;
    } catch (e) {
    }
  }
}
