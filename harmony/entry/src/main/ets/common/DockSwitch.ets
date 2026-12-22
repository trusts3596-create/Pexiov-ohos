/**
 * 双轨 Dock 单一开关：
 *  - false（默认）：DockGlassCustom.ets 自绘悬浮毛玻璃 Dock（真机已稳定运行）
 *  - true：DockHdsNative.ets 官方 @kit.UIDesignKit HdsTabs 方案
 * 说明：HdsTabs 在 API 26 SDK 可编译（需 compatibleSdkVersion >= 6.1.0(23)），但 LMR-AL00
 * 系统缺少图案资源 ohos_hmos_hds_tab_pattern，barFloatingStyle 悬浮材质运行时降级为整宽底栏，
 * 故默认保持 false；待系统补齐资源后再开关切换验收。
 */
export const USE_HDS_DOCK: boolean = false;
