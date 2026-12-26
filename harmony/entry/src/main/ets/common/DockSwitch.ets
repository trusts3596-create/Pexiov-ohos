/**
 * 双轨 Dock 单一开关：
 *  - true（默认）：DockHdsNative.ets 官方 @kit.UIDesignKit HdsTabs 悬浮轨
 *    （照抄 sample_in_harmonyos HomeView/TabBuilder：IMMERSIVE 系统材质 + barFloatingStyle + barOverlap，
 *     仅竖屏悬浮胶囊底栏（>=600vp 官方 vertical 侧栏/横屏适配已弃用）；LMR-AL00 真机 osApi=260001、hdsTypes=[IMMERSIVE] 实测生效）。
 *  - false：DockGlassCustom.ets 自绘悬浮毛玻璃 Dock（备用轨，UI 材质/CSS 兜底）。
 * 真机探测（EntryAbility materialProbe）：uiMaterial isImmersiveMaterialSupported=false、
 * getGlobalMaterialLevel=SMOOTH(2) —— 该机为低算力档，API 26 uiMaterial 光感为官方 no-op；
 * HDS IMMERSIVE 仍可用，故原生悬浮材质走 HdsTabs 轨。
 */
export const USE_HDS_DOCK: boolean = true;
