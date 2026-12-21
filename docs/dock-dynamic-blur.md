# 第十二轮：Dock 动态模糊（公开 ArkUI API）

日期：2026-12-21 23:08 · 分支 `harmony` · 基线提交 `6d7275f`（第十一轮）

## 需求

1. 保留现有毛玻璃底座；PanGesture 拖拽滑块与页面滚动时，按归一化速度/偏移动态插值模糊强度与胶囊过渡；松手恢复基准材质。
2. 控制更新频率与模糊半径上限，避免高频重绘掉帧；保持滑块居中、单层底部避让、深浅色跟随系统。
3. 各板块圆角尽量统一。
4. 仅使用公开 ArkUI / ArkTS 接口，不引入私有或未公开系统接口。

## 实现

### 运动源 `common/DockMotion.ets`（新增）

- 归一化活动度 `0..1`：
  - 拖拽：`|GestureEvent.velocityX| / 1200`（vp/s）。
  - 滚动：`onDidScroll` 逐帧 `yOffset` 估算速度 `|yOffset| / dt * 1000`，再 `/ 1800`。
- 节流：写入间隔 ≥ 32ms（约 30fps）+ 死区 0.04，经 `AppStorage('dockMotion')` 发布；不是每个输入帧都触发模糊重算。
- 回落：`ScrollState.Idle` / 手势松手立即写 0；另有 140ms 空闲定时器兜底（手指按住不动、回调中断等情况）。
- 全部为公开接口：`AppStorage`、`setTimeout/clearTimeout`、`ScrollState`（`list.d.ts` 全局枚举）。

### Dock 双层材质（`pages/Index.ets`）

- 底座不变：外壳继续 `.backgroundBlurStyle(BlurStyle.COMPONENT_THICK)` + 0.5vp 描边 + `Radius.large`。
- 新增**透明动态模糊层**：与 Dock 同足迹（`width('94%') + maxWidth 560 + 同 bottom margin + Radius.large + clip`），
  仅在该层 `.backdropBlur(this.dockBlur)`；`hitTestBehavior(HitTestMode.None)` 不拦截手势；
  与 Dock 相同的出现/消失 transition。
- `dockBlur = min(24, dockMotion * 24)`（附加半径上限 24vp）；活动度归零时
  `animateTo({ duration: 260, curve: Curve.EaseOut })` 恢复 0，即恢复基准材质。
- 胶囊过渡：拖拽期间滑块 `.scale({ x: 1 + 0.06 * activity, y: 同 })`（默认中心缩放，不破坏居中），松手动画回 1。
- 滑块居中 / 吸附 / 单层底部避让逻辑零改动（`onDockAreaChange` 内层 Stack、`clampDockX`、`nearestTabForX`、
  `margin bottom = max(indicatorHeight - 8, 12)` 均保持）。

### 为什么是双层而不是直接在外壳加 backdropBlur（本轮踩坑）

第一版在外壳上叠加 `.backdropBlur(this.dockBlur)`，实测**静态时底座模糊消失**：
`backdropBlur` 与 `backgroundBlurStyle` 共用同一底层背景模糊半径，`backdropBlur(0)` 会把材质模糊覆盖为 0
（SDK 文档：radius 为 0 / undefined 时“no blur”）。证据截图
`artifacts/screenshots/round12_regression_single_layer.jpeg`（Dock 后文字清晰可读）。
改为独立透明层后，静态 0 值只作用于该层，底座材质完全不受影响；运动时两层模糊叠加产生增强磨砂。
未采用 `backgroundEffect` 手工复刻材质参数：SDK 未公开 `COMPONENT_THICK` 的半径/饱和度数值表，不猜测私有常量。

### 滚动挂点（5 个板块）

- `RecommendPage` / `RankingPage` / `FavoritesPage` / `SearchPage` 的主 `Scroll`：
  `.onDidScroll((xOffset, yOffset, state) => DockMotion.scroll(yOffset, state))`
  （签名核实：`scroll.d.ts` `ScrollOnScrollCallback = (xOffset, yOffset, scrollState) => void`）。
- `ProfilePage` 的 `List`：`.onDidScroll((scrollOffset, state) => ...)`
  （签名核实：`common.d.ts` `OnScrollCallback = (scrollOffset, scrollState) => void`，与 Scroll 不同，第一版编译报错后修正）。
- 排行的横向 chip Scroll 不挂（只响应纵向内容滚动）。

### 圆角统一

- 全仓 grep 数字圆角仅存 `Icon.ets` `IconButton` 的 `.borderRadius(999)` → 改为 `Radius.capsule`（同值 Token 化）。
- 其余板块已全部走 `Radius.*`（sys.float level12/10/8/6/4）：Dock 外壳 large、滑块 group、卡片 medium、
  分组容器 group、角标 badge、芯片/圆形 capsule/circle；features/hidden-media 无数字圆角。

## 公开接口核实（本机 API 26 SDK d.ts）

- `GestureEvent.velocityX`：`component/gesture.d.ts:1204`。
- `Scroll.onDidScroll`：`component/scroll.d.ts:1176`；`List.onDidScroll`：`component/list.d.ts`。
- `backdropBlur(number)` / `backdropBlur(Optional<number>)`：`component/common.d.ts:21244/21263`。
- `backgroundBlurStyle(BlurStyle)`：`component/common.d.ts:19322`。
- `hitTestBehavior(HitTestMode)`、`scale`、`animateTo`、`curves.springMotion`：既有公开接口。
- 未使用任何 `@ohos.` 私有接口、未使用 effectComponent 私有模板。

## 性能约束

- 活动度写入节流 32ms + 死区 0.04 → 模糊重算 ≤ ~30fps。
- 附加模糊半径上限 24vp；底座材质半径不变。
- 回落走单次 260ms animateTo，不做逐帧衰减循环。
- 空闲定时器 140ms 兜底，避免活动度滞留导致持续重绘。

## 验证（模拟器 Pura 90，1276×2848）

- 编译：`BUILD SUCCESSFUL`，0 error / 0 warning（`build_dockblur3.log`）。
- 静态底座：`round12_dock_base.jpeg` — 材质磨砂与第十一轮一致。
- 滚动 fling 中：`round12_dock_fling.jpeg` — Dock 带增强奶白磨砂；停止后 `round12_dock_rest.jpeg` 恢复基准。
- 拖拽中：`round12_dock_drag.jpeg` — 滑块跟随手指位于「排行/搜索」之间、hover 高亮正确、Dock 模糊增强、胶囊微放大。
- 松手吸附：`round12_dock_snap.jpeg` — 滑块精确居中「我的」格，页面切换正常，Grouped List 完好。
- 深浅色跟随：材质与颜色链路未改动（backgroundBlurStyle + sys.color），本轮未重复切换验证。
- 干扰说明：验证期间模拟器前台一度是用户 QQ 聊天（共享设备），已快速切回 Pexiov 完成验证；
  另发现 `uitest uiInput swipe` 末参为**速度 px/s**（非毫秒）：120 报 out-of-range、3000 实际 ~0.23s 结束，
  故拖拽中截图改用 200px/s 长距离 swipe 才捕获到真正的手势中间态。

## 产物

- `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`：16,595,604 B，
  sha256 `07f5813109f1e1048694c6c00e4483b3e4aa6366860a236b431a73960d557b5c`。
- 第十一轮包归档：`…-debug-signed-20261221-2308.hap` / `…-debug-unsigned-20261221-2308.hap`。
- 同步刷新 `C:\Users\muzi\Downloads\Pexiov-1.6.119-harmony-arm64-debug-signed.hap`。
- Release 包仍为第十轮产物（未含本轮改动）；如需含动态模糊的 Release 包另行重打。

## 改动文件清单

- 新增 `harmony/entry/src/main/ets/common/DockMotion.ets`
- `harmony/entry/src/main/ets/pages/Index.ets`（动态模糊层、dockBlur/sliderScale、PanGesture velocityX、release）
- `harmony/entry/src/main/ets/pages/{RecommendPage,RankingPage,FavoritesPage,SearchPage,ProfilePage}.ets`（onDidScroll 挂点）
- `harmony/entry/src/main/ets/components/Icon.ets`（IconButton 圆角 Token 化）
- 文档：本文件、`CHANGELOG_AGENT.md`、`AGENT_HANDOFF.md`
- 截图：`artifacts/screenshots/round12_dock_{base,fling,rest,drag,snap}.jpeg`、`round12_regression_single_layer.jpeg`