import { vibrator } from '@kit.SensorServiceKit';

/** 轻量触感反馈：官方 preset（impact），星标/刷新等关键动作调用；失败静默。 */
export class Haptics {
  static light(): void {
    try {
      vibrator.startVibration({ type: 'preset', effectId: 'ohos.vibrator.preset.impact', count: 1 }, { id: 0, usage: 'touch' }).catch((err: Error) => {
      });
    } catch (e) {
    }
  }
}
