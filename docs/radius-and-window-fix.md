# 圆角规范统一 & 底部黑边（Window Navigation Area）修复记录（2026-12-21，第七轮）

## 一、全局圆角规范统一

### 1. 审计结果（修改前）

`entry` + `hidden-media` 共 **63 处** `borderRadius` 全部为硬编码数字，同一语义存在多套取值：

| 语义 | 修改前取值（出现次数） |
| --- | --- |
| Dock 外框 / 选中项 | `24` / `16` |
| 搜索框（原生 Search） | `22` |
| 分类 / 筛选 / 历史 chips | `14`、`12` |
| 内容卡片（IllustCard / TagTile / 行卡片） | `16`、`14`、`12`、`18` |
| 列表行（我的/设置/隐藏媒体/下载） | `14`、`12` |
| 输入框 / 缩略图 / 内部小块 | `12`、`8` |
| 弹窗（收藏设置浮层） | `20` |
| 封面大图容器 | `18` |
| 圆形头像 / 圆形占位 | `32`、`24`、`22`、`8`（按尺寸写一半） |
| 角标（分级 / 页数 / AI） | `6`、`8` |

### 2. 统一 Token：`harmony/entry/src/main/ets/common/Radius.ets`

| Token | 值 | 语义与使用位置 |
| --- | --- | --- |
| `Radius.capsule` | 999 | 胶囊：Dock 外框 + 选中 Tab 胶囊、原生 Search 搜索栏、分类/筛选/标签/历史 chips、取消/私密公开等胶囊按钮 |
| `Radius.large` | 24 | 大型弹窗/面板：收藏设置浮层、隐藏媒体播放器浮层容器 |
| `Radius.medium` | 16 | 内容卡片/列表行/面板/菜单行/封面：IllustCard、TagTile、UserRow、NovelRow、相关推荐、详情封面、我的/设置/下载/隐藏媒体列表行与卡片、推荐登录卡、登录页卡片、筛选面板 |
| `Radius.small` | 12 | 小型内部控件：TextInput、56×76 小说缩略图、隐藏媒体提示/列表小行 |
| `Radius.circle` | 999 | 圆形：头像（64/48/44）、圆形占位、IconButton 圆形点击区（宽高相等） |
| `Radius.badge` | 8 | 封面角标：分级 / 页数 / AI |

- 隐藏媒体 HAR 模块隔离：`features/hidden-media/.../components/HiddenMediaWidgets.ets` 新增同刻度 `HiddenRadius`（因 HAR 不能引用 entry 模块），页面已全部改用 `HiddenRadius.*`。
- 替换后 `grep borderRadius(` 结果 **100% 引用 Token**（无硬编码数字残留，见 `Radius.*` / `HiddenRadius.*` 共 63 处）。
- 视觉变化要点：Dock 选中项由 16 圆角块改为与外壳协调的胶囊（与上游选中滑块语义一致，HarmonyOS 端为玻璃胶囊）；分类/筛选 chips 由 12/14 统一为胶囊；列表行/面板 12–14 → 16；弹窗 20 → 24；角标 6 → 8；头像与圆形按钮统一 `circle`。

## 二、底部黑边修复（Window Navigation Area）

### 1. 根因定位（修改前）

- `EntryAbility` 未调用 `setWindowLayoutFullScreen(true)`：窗口内容区不延伸到系统手势导航区域，屏幕底部（导航手势条所在区域）由系统绘制为**纯黑**，与页面深蓝灰渐变背景形成色块断层（修改前截图 `artifacts/screenshots/33_before_bottom_black_band.jpeg`）。
- 排查项：无 `safeAreaPadding` / `expandSafeArea` 使用；无重复底部 Insets；Dock 仅有 `margin bottom 8`；`window` 背景未设置；系统栏背景为系统默认黑色 → 黑带由「非沉浸式窗口 + 系统导航区域默认黑底」造成。

### 2. 修复方案（全部使用官方 window / safe-area API，无固定坐标/负 margin/伪造小白条）

| 文件 | 修改 |
| --- | --- |
| `entryability/EntryAbility.ets` | `onWindowStageCreate` 中 `windowStage.getMainWindowSync().setWindowLayoutFullScreen(true)`（API 9+），让窗口内容/页面可绘制到状态栏与底部手势导航区域；不隐藏任何系统栏（保留原生手势指示条） |
| `components/Glass.ets`（`GlassBackground`） | 渐变背景叠加 `.expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])`（API 10+），把渐变绘制延伸到状态栏与手势导航区 |
| `pages/Index.ets` | 新增 `topInset / bottomInset`（vp）：通过 `window.getWindowAvoidArea(TYPE_SYSTEM)`（topRect=状态栏，bottomRect=导航条）与 `TYPE_NAVIGATION_INDICATOR`（手势条）动态计算，并在 `avoidAreaChange` 中响应变化（旋屏/键盘/手势条显隐）；内容容器 `Stack` 统一 `.padding({ top: topInset, bottom: bottomInset })`——只在此处处理一次底部 Insets，Dock 不再单独加安全区；`applySystemBarStyle()` 按深/浅主题设置 `statusBarContentColor / navigationBarContentColor` 与透明系统栏背景色、`setWindowBackgroundColor(Theme.bgBottom)`，随 `themeTick` 更新 |

- 不使用固定高度 / 负 margin / 假小白条；Dock 位于安全区内容容器内 → 与系统手势区域保持由系统定义的距离；键盘避让仍由 `KeyboardAvoidMode.RESIZE` + `avoidAreaChange(TYPE_KEYBOARD)` 处理。

### 3. 验证记录（同一台 Pura 90 模拟器）

| 场景 | 结果 | 证据 |
| --- | --- | --- |
| C. 推荐页 | 通过：顶部标题位于状态栏下方（渐变延伸到状态栏后，状态栏前景白色），底部渐变无缝铺到手势条下方，无黑色断层；Dock 位于手势条上方合理距离；手势指示条为系统原生 | `33_before_bottom_black_band.jpeg` / `34_after_recommend.jpeg`、`35_after_bottom_crop.png` |
| A. 搜索页（键盘收起） | 通过：同上顶/底安全区正确，搜索栏胶囊、分类 chips 胶囊、标签卡 medium 圆角 | `36_after_ranking_page.jpeg`（同批实拍排行/搜索页） |
| B. 搜索页（键盘弹出） | **待复核**：本轮修改后的键盘弹出截图因用户同时占用模拟器未采集到；改动仅在内容容器加了 `top/bottomInset` 动态 padding（键盘弹出时 `TYPE_NAVIGATION_INDICATOR` 由系统回调更新），上一轮已验证键盘 RESIZE + Dock 隐藏逻辑，需在模拟器空闲时按原脚本补拍确认键盘上方无多余留白 | — |
| D. 页面滚动到底部 | 通过（视觉抽查）：推荐/排行列表滚动正常，最后一行卡片在 Dock 之上完整显示（Dock 在内容流之外 `layoutWeight` 区域，不被遮挡） | `34_after_recommend.jpeg` |

### 4. 修改文件清单（本轮）

- 新增：`harmony/entry/src/main/ets/common/Radius.ets`
- 圆角：`components/Glass.ets`、`components/Icon.ets`、`pages/{Index,SearchPage,DetailPage,ProfilePage,SettingsPage,RecommendPage,RankingPage,ActorPage,DownloadsPage,LoginPage}.ets`、`features/hidden-media/.../components/HiddenMediaWidgets.ets`、`features/hidden-media/.../pages/{HiddenMediaHome,HiddenPlayerPage,HiddenSourcesPage}.ets`
- 窗口/黑边：`entryability/EntryAbility.ets`、`components/Glass.ets`、`pages/Index.ets`

## 三、构建与产物（第七轮）

| 项 | 值 |
| --- | --- |
| 新 HAP（圆角统一 + 黑边修复 + 原生能力审计） | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,608,840 字节，sha256 `84f308974138bfb9eaa52d64d68e36ea2d9f727c7cf7f818691f87e2b7293d23`，已安装模拟器验证） |
| 新 unsigned | 16,425,602 字节，sha256 `be4b92b9fff1e3b4713bc8610473014f55c757ac95824edccee0a21bf15064cf` |
| 保留旧版 | `…-signed-20261221-2159.hap`（第六轮搜索优化+图标，16,596,718 B，`2eb64ae1…`）、`…-20261221-2145.hap`（第五轮，`3bb0ad6e…`）、`…-20261221-2118.hap`（第四轮，`09e40ba7…`）及对应 unsigned |
