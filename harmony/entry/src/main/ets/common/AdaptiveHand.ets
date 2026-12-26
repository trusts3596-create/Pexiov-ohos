import { motion } from '@kit.MultimodalAwarenessKit';

/**
 * 鸿蒙 7 智感握持（MultimodalAwarenessKit motion 'holdingHandChanged'）适配层。
 *
 * 设计原则（必须遵守）：
 * - 只是「辅助显隐/高亮」：不支持 / 无权限 / 未握持时一律安全降级为默认态（holdingHand = 0），
 *   绝不吞掉点击，所有按钮仍保持可点。
 * - 能力探测在运行时做：`motion.on()` 抛错（801 无能力 / 201 无权限 / 31500001 服务异常）即视为
 *   不支持，静默旁路并保持监听已卸载。
 * - 订阅与注销成对：`stop()` 负责 `motion.off('holdingHandChanged')`，避免页面退出后泄漏回调。
 * - 发布到 AppStorage('holdingHand')：0 未握持 / 1 左手 / 2 右手 / 3 双手，供页面做辅助高亮。
 */
export class AdaptiveHand {
  private static started: boolean = false;
  /** 外部注解：是否已成功订阅（true 表示设备能力可用且订阅成功）。 */
  private static supported: boolean = false;

  static isSupported(): boolean {
    return AdaptiveHand.supported;
  }

  static start(): void {
    if (AdaptiveHand.started) {
      return;
    }
    AdaptiveHand.started = true;
    try {
      // 运行时能力探测：仅 phone 支持 holdingHandChanged（tablet 无此能力）。
      if (!canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        AdaptiveHand.supported = false;
        AppStorage.setOrCreate('holdingHand', 0);
        return;
      }
      motion.on('holdingHandChanged', (status: motion.HoldingHandStatus) => {
        AdaptiveHand.publish(status);
      });
      AdaptiveHand.supported = true;
    } catch (e) {
      // 801 / 201 / 31500001：设备不支持或权限被拒 → 安全降级为未握持。
      AdaptiveHand.supported = false;
      AdaptiveHand.publish(motion.HoldingHandStatus.UNKNOWN_STATUS);
    }
  }

  static stop(): void {
    if (!AdaptiveHand.started) {
      return;
    }
    AdaptiveHand.started = false;
    try {
      if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        motion.off('holdingHandChanged');
      }
    } catch (e) {
    }
    AdaptiveHand.supported = false;
    AdaptiveHand.publish(motion.HoldingHandStatus.UNKNOWN_STATUS);
  }

  private static publish(status: motion.HoldingHandStatus): void {
    let value = 0;
    if (status === motion.HoldingHandStatus.LEFT_HAND_HELD) {
      value = 1;
    } else if (status === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
      value = 2;
    } else if (status === motion.HoldingHandStatus.BOTH_HANDS_HELD) {
      value = 3;
    }
    AppStorage.setOrCreate('holdingHand', value);
  }
}