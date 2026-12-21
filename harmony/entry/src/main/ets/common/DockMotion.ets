/**
 * Dock 动态模糊的运动源：把拖拽速度 / 滚动速度归一化为 0..1 的活动度，经
 * AppStorage('dockMotion') 发布给 Index 的 Dock。写入节流（约 30fps + 死区），
 * 避免每个输入帧都触发 backdropBlur 重算；停止输入后由空闲定时器回落为 0。
 * 仅使用公开 ArkUI / ArkTS 接口。
 */
const WRITE_INTERVAL_MS: number = 32;
const DEADBAND: number = 0.04;
const IDLE_TIMEOUT_MS: number = 140;
const SCROLL_FULL_SPEED: number = 1800;
const DRAG_FULL_SPEED: number = 1200;

export class DockMotion {
  private static lastWrite: number = 0;
  private static lastValue: number = 0;
  private static lastScrollTs: number = 0;
  private static idleTimer: number = -1;

  static report(activity: number): void {
    const v = Math.max(0, Math.min(1, activity));
    const now = Date.now();
    if (v > 0) {
      DockMotion.armIdleTimer();
      if (now - DockMotion.lastWrite < WRITE_INTERVAL_MS) {
        return;
      }
      if (Math.abs(v - DockMotion.lastValue) < DEADBAND) {
        return;
      }
    } else {
      DockMotion.clearIdleTimer();
      if (DockMotion.lastValue === 0) {
        return;
      }
    }
    DockMotion.lastWrite = now;
    DockMotion.lastValue = v;
    AppStorage.setOrCreate('dockMotion', v);
  }

  /** PanGesture 拖拽：按主轴速度（vp/s）归一化。 */
  static dragVelocity(velocityX: number): void {
    DockMotion.report(Math.abs(velocityX) / DRAG_FULL_SPEED);
  }

  /** Scroll / List 的 onDidScroll：按逐帧偏移估算速度（vp/s）归一化。 */
  static scroll(yOffset: number, state: ScrollState): void {
    if (state === ScrollState.Idle) {
      DockMotion.lastScrollTs = 0;
      DockMotion.report(0);
      return;
    }
    const now = Date.now();
    const dt = DockMotion.lastScrollTs === 0 ? 16 : Math.max(now - DockMotion.lastScrollTs, 1);
    DockMotion.lastScrollTs = now;
    const speed = (Math.abs(yOffset) / dt) * 1000;
    DockMotion.report(speed / SCROLL_FULL_SPEED);
  }

  /** 手势松手 / 交互结束：立即回落到基准材质。 */
  static release(): void {
    DockMotion.lastScrollTs = 0;
    DockMotion.report(0);
  }

  private static armIdleTimer(): void {
    DockMotion.clearIdleTimer();
    DockMotion.idleTimer = setTimeout(() => {
      DockMotion.idleTimer = -1;
      DockMotion.lastScrollTs = 0;
      DockMotion.report(0);
    }, IDLE_TIMEOUT_MS);
  }

  private static clearIdleTimer(): void {
    if (DockMotion.idleTimer >= 0) {
      clearTimeout(DockMotion.idleTimer);
      DockMotion.idleTimer = -1;
    }
  }
}