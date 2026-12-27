import { window } from '@kit.ArkUI';

/** 壳层统一顶部安全区契约（AppStorage 键）：一级/二级页顶栏只读该值，禁止单页覆写。 */
export const TOP_INSET_STORAGE_KEY: string = 'topInsetVp';

/** 系统避让区读取失败或返回 0 时的兜底顶部安全区（vp，宁多勿欠，避免首帧穿模）。 */
export const TOP_INSET_FALLBACK_VP: number = 48;

/** 窗口/壳层唯一读取入口：从系统状态栏避让区计算 vp 并发布到契约。 */
export class WindowSafeArea {
  static publishVp(vp: number): number {
    const safe: number = vp > 0 ? vp : TOP_INSET_FALLBACK_VP;
    AppStorage.setOrCreate<number>(TOP_INSET_STORAGE_KEY, safe);
    return safe;
  }

  static publishPx(topPx: number, densityPixels: number): number {
    return WindowSafeArea.publishVp(densityPixels > 0 ? topPx / densityPixels : 0);
  }

  static publishFromWindow(win: window.Window, densityPixels: number): number {
    try {
      const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      return WindowSafeArea.publishPx(area.topRect.height, densityPixels);
    } catch (e) {
      return WindowSafeArea.publishVp(0);
    }
  }

  static currentVp(): number {
    const v: number | undefined = AppStorage.get<number>(TOP_INSET_STORAGE_KEY);
    return v !== undefined && v > 0 ? v : TOP_INSET_FALLBACK_VP;
  }
}
