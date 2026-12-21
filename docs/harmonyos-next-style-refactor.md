# 纯血 HarmonyOS NEXT 风格重构记录（2026-12-21，第八轮）

按 6 项规范对现有 ArkTS / ArkUI 工程做全局纯血鸿蒙化（去 MD3 1px 描边、去蓝灰底、去孤岛胶囊），不重写应用、不改业务逻辑。

## 1. 全局深色色板（`components/Glass.ets` `Theme`）

| Token | 深色 | 浅色（主题切换） | 用途 |
| --- | --- | --- | --- |
| `bgPrimary`（`bgTop/bgBottom` 同值） | `#000000` | `#F1F3F5` | 页面纯黑沉浸底（`GlassBackground` 改为纯色 `backgroundColor` + `expandSafeArea`，不再用蓝灰渐变） |
| `bgCard`（`glass` 别名） | `#1A1A1D` | `#FFFFFF` | 分组卡片/列表底，靠底色差分层 |
| `bgElevated`（`glassStrong` 别名） | `#262629` | `#E6E8EC` | 次级控件：退出按钮、AI 输入框、取消按钮、占位、头像底 |
| `divider` | `#1AFFFFFF` | `#1A000000` | 组内分割线 `strokeWidth 0.5 / startMargin 16 / endMargin 0` |
| `glassBorder` | `#00000000` | 同 | 1px 灰色描边全局停用（旧 `border` 修饰自动隐身，卡片处已直接删除） |
| `accent` / `accentStrong` | `#0A59F7` | 同 | 鸿蒙原生蓝：开关、选中滑块、选中 chip、主操作文字、按钮；不再有蓝紫渐变 |
| `textPrimary / Secondary / Muted` | `#E6FFFFFF / #99FFFFFF / #66FFFFFF` | `#E6000000 / #99000000 / #66000000` | 三级文字 |
| `panel` / `placeholder` / `readerBg` | `bgCard` / `bgElevated` / `#000000` | 对应浅色 | 弹窗面板 / 占位 / 阅读器 |

## 2. 全局圆角（`common/Radius.ets`，仅 4 档 + 2 语义形）

| Token | 值 | 应用 |
| --- | --- | --- |
| `Radius.large` | 24 | 悬浮 Dock 外框、我的页大资料卡 |
| `Radius.group` | 20 | `ListItemGroup` 容器、Dock 选中滑块（24 − 4 内边距 = 同心圆） |
| `Radius.medium` | 16 | 图卡（IllustCard / 热门标签）、详情封面、输入框、弹出层（收藏编辑浮层 / 隐藏媒体浮层） |
| `Radius.small` | 12 | 分组内嵌套输入框（AI 翻译组内）、小缩略图 |
| `Radius.capsule` | 999 | 开关/筛选标签/分类 chip/胶囊按钮/角标 |
| `Radius.circle` | 999 | 头像、圆形占位、圆形图标按钮 |

隐藏媒体 HAR 对应 `HiddenRadius`（同刻度）。`grep borderRadius(` 全部为 Token 引用。

## 3. 原生 Grouped List 重构

- **我的（`pages/ProfilePage.ets` 重写为 `List` + `ListItemGroup`）**：
  - 大标题「我的」30fp；顶部资料卡 24vp、纯 `#1A1A1D` 无描边；「退出」为 `#262629` 轻量胶囊；
  - 「下载队列」+「设置」（+ 已解锁时「隐藏媒体」）合并为一个 `ListItemGroup`（20vp 圆角 + 0.5vp 缩进分割线）；
  - 「浏览历史」为独立 header 行 + 一个平铺 `ListItemGroup`（仅组首尾 20vp 圆角，中间项直角 + 分割线），**删除逐条历史胶囊背景与描边**；
  - `contentEndOffset(80 + bottomIndicatorHeight)` + `edgeEffect(Spring)`。
- **设置（`pages/SettingsPage.ets` 重写）**：
  - 由 `Index` 的 **ArkUI 原生 `Navigation` + `NavPathStack` + `NavDestination`** 承载：`destinationBuilder` 按路由名构建 `NavDestination`，设置页 `hideTitleBar(false)` + `title('设置')` → 系统默认标题栏与圆形毛玻璃返回按钮、原生返回手势；其它二级页 `hideTitleBar(true)` 保留各自头部（仍为 NavDestination，享受原生转场/返回）。
  - 内容过滤 / 外观 / 屏蔽管理 / 下载 / AI 翻译 / 隐藏媒体 / 关于 各组均为 `ListItemGroup`（20vp 圆角、0.5vp `divider`、组内无独立外框与间距）；`Toggle.selectedColor('#0A59F7')`。
  - AI 翻译分组内 API 地址/模型/Key/目标语言/规则输入框：`#262629`、`Radius.small`(12)、无外框描边。
  - `List` `edgeEffect(Spring)` + `contentEndOffset(bottomIndicatorHeight + 24)`。
- `Index.ets`：路由栈由自研 `ForEach`+`Visibility` 改为 `Navigation(navStack)`；`routes` 数组作为镜像由 `pushPathByName(..., onPop)` 同步；返回优先级保持（浮层→键盘→隐藏媒体内部页/路由拦截器→`navStack.pop()`；`NavDestination.onBackPressed` 也做同样拦截并返回 false 交原生 pop）。

## 4. 搜索页净化（`pages/SearchPage.ets`）

- 「搜索」大标题 30fp；`Search` 高 44 / 胶囊（22）/ 背景 `#1A1A1D` / 去掉边框与边框动画（保留清除/取消/搜索按钮与图标色彩反馈）；
- 分类 chip（作品/画师/小说）无边框：未选 `#1A1A1D`、选中 `#0A59F7` + 白字；
- 热门标签 2×2 卡 `Radius.medium`(16)，底部蒙层 `linearGradient` 透明 → `#99000000`；
- 取消按钮 `#262629`；列表底部避让 `80 + bottomIndicatorHeight`（Dock 高度 64 + indicator + 16）。

## 5. 底部悬浮 Dock（`Index.dockBar`）

- `backgroundBlurStyle(BlurStyle.COMPONENT_THICK)` 原生毛玻璃 + `0.5vp` 半透明高光描边（`#40FFFFFF` / 浅色 `#33000000`）+ `Radius.large`(24) 外框；
- `Stack({ alignContent: Alignment.Start })` 分离底层高亮滑块（`#0A59F7`，高度 48、`Radius.group` = 24−4 同心）与 5 个 Tab；
- `PanGesture({ direction: PanDirection.Horizontal })`：`onActionUpdate` 按 `offsetX` 实时平移滑块并 clamp 到 `[0, tabW*4]`，同步高亮滑过的 Tab；`onActionEnd` 取最近 Tab，`animateTo({ curve: curves.springMotion(0.32, 0.9) })` 弹性吸附并切换页面；点击切换同样弹簧动画；
- 图标沿用上游 NexioIcons 矢量（线重统一为 Regular；未改用 `SymbolGlyph`，以保持前一轮「图标遵循上游」的约束）；选中态图标/文字白色、未选中 `#99FFFFFF`；
- 触觉：`@kit.SensorServiceKit vibrator.startVibration({ type: 'time', duration: 12 }, { id: 0, usage: 'touch' })`（module.json5 新增 `ohos.permission.VIBRATE`），在点击切换与滑动跨项时触发；模拟器无震动器时静默忽略（日志 `Can not find deviceId property`）。

## 6. 全屏沉浸与小白条

- `EntryAbility.onWindowStageCreate`：`setWindowLayoutFullScreen(true)`；`getWindowAvoidArea(TYPE_NAVIGATION_INDICATOR)` 高度按 `display.densityPixels` 转 vp 写入 `AppStorage('bottomIndicatorHeight')`，并注册 `avoidAreaChange` 实时更新。
- Dock 底部间距：`Math.max(bottomIndicatorHeight - 8, 12)`（不压小白条、不悬空过高）；Index 容器不再统一加底部 padding，底部由各列表 `contentEndOffset` 负责：
  - 一级页（推荐/排行/搜索/星标/我的）：`64 + bottomIndicatorHeight + 16`（`80 + indicator`）；
  - 二级页（详情/画师/小说/下载/设置/隐藏媒体）：`bottomIndicatorHeight + 24`；
- 所有主列表补 `edgeEffect(EdgeEffect.Spring)`；内容在浮动 Dock 下方滚动（毛玻璃透出内容）。

## 7. 修改文件清单

- 设计 token：`common/Radius.ets`、`components/Glass.ets`（Theme 色板 + GlassBackground 纯黑）
- 导航/Dock：`pages/Index.ets`（Navigation + NavPathStack + NavDestination + 毛玻璃滑块 Dock + 震动 + insets）、`entryability/EntryAbility.ets`（bottomIndicatorHeight + avoidAreaChange）、`entry/src/main/module.json5`（VIBRATE）
- 页面：`pages/ProfilePage.ets`（重写 Grouped List）、`pages/SettingsPage.ets`（重写 Grouped List + NavDestination 标题栏）、`pages/SearchPage.ets`（净化）、`pages/{RecommendPage,RankingPage,FavoritesPage,DetailPage,ActorPage,NovelReaderPage,DownloadsPage}.ets`（Spring + contentEndOffset/bottom offset + bottomIndicatorHeight）
- 隐藏媒体：`features/hidden-media/.../HiddenMediaWidgets.ets`（HiddenRadius 新刻度）、`HiddenPlayerPage.ets`

## 8. 构建与验证

| 项 | 值 |
| --- | --- |
| 构建 | `hvigorw assembleHap ... --no-daemon` → **BUILD SUCCESSFUL**，ArkTS 0 error |
| 新 HAP | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,684,955 B，sha256 `490cc6fab9afac1937c2a55991c3051879e9d5bde1543a2af53231c0b8b9508c`）；unsigned `37237544…`；旧版保留 `…-20261221-2205.hap`（上一轮 `84f30897…`）及更早版本 |
| 模拟器实测 | **通过**：排行/推荐页（`37_ohos_ranking_dock_glass.jpeg`：纯黑底、`#0A59F7` 选中胶囊与 Dock 滑块、无描边 chips、毛玻璃浮动 Dock 与小白条间距正确）、我的页（`38_ohos_profile_grouped_list.jpeg`：24vp 资料卡 + 20vp 分组 + 0.5vp 缩进分割线 + 历史整组平铺无胶囊）；日志确认 Dock 横向拖动触发连续轻震且无 JS 错误、`NavDestination` 已创建 |
| 待复核 | 设置页 NavDestination 系统标题栏/圆形返回按钮与返回栈、滑动弹簧吸附动画逐帧、键盘弹出/沉浸态、浅色主题本轮截图（模拟器被用户同时占用，未逐项补拍）；仅模拟器验证，未真机验证 |
