import { sensor } from '@kit.SensorServiceKit';

/**
 * 环境光采样 → Dock 材质档位（B5 光感自适应）。
 * SDK 实探（API 26 @ohos.sensor.d.ts）：sensor.on(SensorId.AMBIENT_LIGHT) 自 API 9 存在，
 * 无 @permission 标注，失败码 401/14500101 —— 全部 try-catch 静默降级为 NORMAL 档
 * （= 旧固定 scrim 值），无传感器设备行为与旧版完全一致，不硬写不伪造。
 * AppStorage('ambientLevel')：0 弱光（夜间/暗室）、1 正常、2 强光（户外直射）。
 * 订阅开关：AppStorage('ambientDock') === 0 时不订阅（代码级开关，真机对比通过前保留）。
 */
export class AmbientLight {
  private static lastTs: number = 0;
  private static started: boolean = false;

  static start(): void {
    if (AmbientLight.started) {
      return;
    }
    AmbientLight.started = true;
    try {
      const cb = (data: sensor.LightResponse): void => {
        const now = Date.now();
        if (now - AmbientLight.lastTs < 500) {
          return;
        }
        AmbientLight.lastTs = now;
        const lux = data.intensity;
        const level = lux > 6000 ? 2 : (lux < 150 ? 0 : 1);
        const prev = AppStorage.get<number>('ambientLevel');
        if (prev === undefined || prev !== level) {
          AppStorage.setOrCreate('ambientLevel', level);
        }
      };
      // 上报间隔 1s：Dock 材质档位无需高频采样，回调内另有 500ms 节流。
      sensor.on(sensor.SensorId.AMBIENT_LIGHT, cb, { interval: 1000000000 });
    } catch (e) {
      // 无光感/服务异常：保持 NORMAL 档（旧行为）。
      AppStorage.setOrCreate('ambientLevel', 1);
    }
  }

  static stop(): void {
    if (!AmbientLight.started) {
      return;
    }
    AmbientLight.started = false;
    try {
      sensor.off(sensor.SensorId.AMBIENT_LIGHT);
    } catch (e) {
    }
  }
}
