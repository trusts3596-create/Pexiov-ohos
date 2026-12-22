import { sensor } from '@kit.SensorServiceKit';

/** 环境光低频采样间隔（ns，2s）与发布节流（ms，1s）；lux 经 EMA 平滑后连续映射到 ambientBlend。 */
const SAMPLE_INTERVAL_NS: number = 2000000000;
const PUBLISH_THROTTLE_MS: number = 1000;
const EMA_ALPHA: number = 0.25;
const LUX_LOW: number = 80;
const LUX_HIGH: number = 6000;
const BLEND_STEP: number = 1 / 24;

/**
 * 环境光采样 → Dock 光感融合（B5 光感自适应 + 模糊档位联动）。
 * SDK 实探（API 26 @ohos.sensor.d.ts）：sensor.on(SensorId.AMBIENT_LIGHT) 自 API 9 存在，
 * 无 @permission 标注，失败码 401/14500101 —— 全部 try-catch 静默降级为中位 blend（旧行为）。
 * AppStorage('ambientBlend')：0 弱光（暗室）.. 0.5 正常 .. 1 强光（户外），连续值供 Dock 兜底透明度插值；
 * AppStorage('ambientLevel')：0/1/2 兼容离散档位（带迟滞，避免边界抖动）。
 * 订阅开关：AppStorage('ambientDock') === 0 时不订阅。
 */
export class AmbientLight {
  private static lastTs: number = 0;
  private static started: boolean = false;
  private static smoothedLux: number = 600;
  private static initialized: boolean = false;
  private static lastBlend: number = 0.5;
  private static lastLevel: number = 1;

  private static publishBlend(blend: number): void {
    const q = Math.round(Math.max(0, Math.min(1, blend)) / BLEND_STEP) * BLEND_STEP;
    if (Math.abs(q - AmbientLight.lastBlend) < BLEND_STEP * 0.5) {
      return;
    }
    AmbientLight.lastBlend = q;
    AppStorage.setOrCreate('ambientBlend', q);
  }

  private static publishLevel(lux: number): void {
    // 迟滞：进入弱光 <120、回到正常 >180；进入强光 >6500、回到正常 <5500。
    let level = AmbientLight.lastLevel;
    if (level === 0) {
      if (lux > 180) {
        level = lux > 6500 ? 2 : 1;
      }
    } else if (level === 2) {
      if (lux < 5500) {
        level = lux < 120 ? 0 : 1;
      }
    } else {
      if (lux < 120) {
        level = 0;
      } else if (lux > 6500) {
        level = 2;
      }
    }
    if (level !== AmbientLight.lastLevel) {
      AmbientLight.lastLevel = level;
      AppStorage.setOrCreate('ambientLevel', level);
    }
  }

  static start(): void {
    if (AmbientLight.started) {
      return;
    }
    AmbientLight.started = true;
    try {
      const cb = (data: sensor.LightResponse): void => {
        const now = Date.now();
        if (now - AmbientLight.lastTs < PUBLISH_THROTTLE_MS) {
          return;
        }
        AmbientLight.lastTs = now;
        const raw = Math.max(0, Math.min(20000, data.intensity));
        if (!AmbientLight.initialized) {
          AmbientLight.smoothedLux = raw;
          AmbientLight.initialized = true;
        } else {
          AmbientLight.smoothedLux = AmbientLight.smoothedLux * (1 - EMA_ALPHA) + raw * EMA_ALPHA;
        }
        const lux = AmbientLight.smoothedLux;
        const blend = Math.max(0, Math.min(1, (lux - LUX_LOW) / (LUX_HIGH - LUX_LOW)));
        AmbientLight.publishBlend(blend);
        AmbientLight.publishLevel(lux);
      };
      // 低频采样：2s 上报间隔 + 1s 发布节流 + EMA 平滑，避免栈底/色温频繁跳变。
      sensor.on(sensor.SensorId.AMBIENT_LIGHT, cb, { interval: SAMPLE_INTERVAL_NS });
    } catch (e) {
      // 无光感/服务异常：回到中位 blend（旧固定 scrim 行为）。
      AppStorage.setOrCreate('ambientLevel', 1);
      AppStorage.setOrCreate('ambientBlend', 0.5);
    }
  }

  static stop(): void {
    if (!AmbientLight.started) {
      return;
    }
    AmbientLight.started = false;
    AmbientLight.initialized = false;
    try {
      sensor.off(sensor.SensorId.AMBIENT_LIGHT);
    } catch (e) {
    }
  }
}
