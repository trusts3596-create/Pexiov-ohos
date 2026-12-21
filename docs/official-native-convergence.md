# 纯官方原生化规范收敛（2026-12-21，第九轮）

原则：官方组件/系统资源/标准 API 优先。所有 `sys.*` 名称均先在本地 API 26 SDK 实查确认
（`D:\ai\DevEco Studio\sdk\default\openharmony\ets\build-tools\ets-loader\sysResource.js` 与 `toolchains/id_defined.json`，
共 1027 色 / 1488 浮点 / 4164 符号可选），再替换。

## 1. 选用的官方 `sys.color.*`（自动随深浅色）

| 设计语义 | 采用资源 | 使用位置 |
| --- | --- | --- |
| 页面主背景 | `sys.color.ohos_id_color_background` | `Theme.bgPrimary / bgTop / bgBottom / readerBg`、HiddenTheme.bgTop/bgBottom |
| 分组卡片底 | `sys.color.ohos_id_color_card_bg` | `Theme.bgCard / glass / panel`、HiddenTheme.card |
| 悬浮/次级控件底 | `sys.color.ohos_id_color_component_normal` | `Theme.bgElevated / glassStrong / placeholder` |
| 组内分割线 | `sys.color.ohos_id_color_list_separator` | `Theme.divider`（ListItemGroup `divider` 0.5vp） |
| 品牌强调蓝 | `sys.color.ohos_id_color_emphasize` | `Theme.accent / accentStrong`（选中 chips、滑块、开关、按钮、刷新、链接文字） |
| 主/次/三级文字 | `sys.color.ohos_id_color_text_primary / _secondary / _tertiary` | `Theme.textPrimary / textSecondary / textMuted` |
| 彩色底上的反色文字 | `sys.color.ohos_id_color_text_primary_contrary` | `Theme.textContrary`（Dock 选中、主要按钮、选中 chips） |
| 警示/危险 | `sys.color.ohos_id_color_warning` | `Theme.danger`、HiddenTheme.danger |
| 成功 | `sys.color.ohos_id_color_connected` | `Theme.success` |
| 心形计数 | `sys.color.ohos_id_color_alert` | `Theme.accent2` |

- `AppState.applyTheme()` 通过 `applicationContext.setColorMode(COLOR_MODE_DARK / LIGHT / NOT_SET)` 同步应用资源色模式，
  `Theme.setLight()` 仅保留给系统栏反色判断。
- HiddenTheme（隐藏媒体 HAR）同样改用上述系统资源。
- 应用不再维护 `color.json` 深浅色表。

## 2. 选用的官方 `sys.float.*` 圆角（4 档连续曲率 + 语义形）

| 语义 | 资源 | 值（官方文档） | 使用 |
| --- | --- | --- | --- |
| 大 | `sys.float.corner_radius_level12` | 24vp | Dock 外框、大资料卡（`Radius.large`） |
| 组 | `sys.float.corner_radius_level10` | 20vp | ListItemGroup、Dock 滑块（`Radius.group`） |
| 中 | `sys.float.corner_radius_level8` | 16vp | 图卡、输入框、弹层、热门标签卡（`Radius.medium`） |
| 小 | `sys.float.corner_radius_level6` | 12vp | 组内嵌套输入框、小缩略图（`Radius.small`） |
| 角标 | `sys.float.corner_radius_level4` | 8vp | 封面角标（`Radius.badge`） |
| 胶囊 / 圆形 | 几何半高（999 数值） | 高度=全胶囊半径 | chips/按钮/头像/圆形图标按钮（`capsule` / `circle`，非设计圆角，随控件尺寸） |

（`HiddenRadius` 同步。`IconButton` 圆形区使用几何 999。）

## 3. 选用的官方 `sys.symbol.*`（SymbolGlyph，替代全部自绘 SVG 图标）

| 用途 | 资源 | 常量 |
| --- | --- | --- |
| Dock 推荐 | `sys.symbol.house` / `house_fill` | `ICON_RECOMMEND / _FILL` |
| Dock 排行 | `sys.symbol.ranking` / `ranking_fill` | `ICON_RANKING / _FILL` |
| 搜索 | `sys.symbol.magnifyingglass` | `ICON_SEARCH` |
| 星标/收藏 | `sys.symbol.heart` / `heart_fill` | `ICON_FAVORITES / _FILL` |
| 我的 | `sys.symbol.person` / `person_fill` | `ICON_PROFILE / _FILL` |
| 返回/前进 | `sys.symbol.chevron_backward` / `chevron_forward` | `ICON_BACK / ICON_FORWARD` |
| 下载 | `sys.symbol.download` | `ICON_DOWNLOAD` |
| 设置 | `sys.symbol.gearshape` | `ICON_SETTINGS` |
| 隐藏媒体 | `sys.symbol.eye_slash` | `ICON_HIDE` |
| 筛选 | `sys.symbol.slider_horizontal_2` | `ICON_FILTER` |
| 刷新 | `sys.symbol.arrow_clockwise` | `ICON_REFRESH` |
| 关闭/删除 | `sys.symbol.xmark` | `ICON_CLOSE` |
| 展开/收起 | `sys.symbol.chevron_down` / `chevron_up` | `ICON_EXPAND_MORE / _LESS` |
| 动图播放 | `sys.symbol.play_fill` | `ICON_PLAY` |

- `components/Icon.ets`：`Icon` / `IconButton` 改为 `SymbolGlyph(symbolOf(name)).fontSize(iconSize).fontColor([color]).fontWeight(Regular)`；
  隐藏媒体 `HdIcon.ets` 同样改用 `sys.symbol.*`。
- 已删除此前生成的 `resources/rawfile/icons/*.svg`（entry 与 HAR）及 `BackAction` 手写返回组件；`tools/convert-nexioui-icons.js`
  与 `docs/icon-sources.md` 留作历史记录（不再被应用引用）。

## 4. 原生组件 / 材质 / 动效 / 触感 / 沉浸

- **导航**：全部二级页（detail / viewer / actor / novel_reader / settings / downloads / login / hidden）由 `Navigation(navStack)` +
  `NavDestination` 承载并开启标题栏（`titleFor(name)`：作品详情/看图/画师主页/小说阅读/设置/下载队列/登录 pixiv/隐藏媒体），
  自动获得系统圆形毛玻璃返回按钮、右滑返回与标题过渡。已移除 DetailPage / ViewerPage / ActorPage / NovelReaderPage /
  DownloadsPage / LoginPage / HiddenMediaHome 的手写 `< 返回` 头部；隐藏媒体「媒体源管理」的内页返回改为圆形图标按钮
  （仍属 HAR 内部子页面切换，非路由返回）。
- **列表/分组**：我的、设置为原生 `List + ListItemGroup + ListItem + divider(0.5vp, startMargin 16)` + `edgeEffect(Spring)`；
  其他页面 Scroll/List 全部 `edgeEffect(Spring)`，一级 `contentEndOffset 80+indicator`、二级 `indicator+24`。
- **开关/搜索/弹窗**：原生 `Toggle(Switch, selectedColor=accent)`、原生 `Search`、系统 `AlertDialog`/`ActionSheet`。
- **毛玻璃**：Dock 使用 `backgroundBlurStyle(BlurStyle.COMPONENT_THICK)`。
- **物理动画**：Dock 滑块吸附与切换 `animateTo({ curve: curves.springMotion(0.32, 0.9) })`。
- **触感**：`vibrator.startVibration({ type: 'preset', effectId: 'ohos.vibrator.preset.impact', count: 1 }, { id: 0, usage: 'touch' })`
  （官方预设轻触效果，不再用 time 自定义时长）。
- **沉浸与深浅色**：`EntryAbility.onWindowStageCreate` → `setWindowLayoutFullScreen(true)`；
  `getWindowAvoidArea(TYPE_NAVIGATION_INDICATOR)` + `on('avoidAreaChange')` → `AppStorage('bottomIndicatorHeight')`；
  `onCreate` 默认 `COLOR_MODE_NOT_SET` 跟随系统；`onConfigurationUpdate` 中 `AppState.refreshSystemTheme()` 后
  同步调用 `mainWindow.setWindowSystemBarProperties({ statusBarContentColor: '#000000'|'#FFFFFF', navigationBarContentColor: ... })`
  更新状态栏反色。Index 同样在主题切换时更新系统栏前景色。
- **Dock**：保持居中悬浮定位与 `PanGesture` 拖拽滑块逻辑不变（仅图标/颜色/触感换为官方实现）。

## 5. 仍需保留的手写实现及原因

| 位置 | 内容 | 原因 |
| --- | --- | --- |
| `Index.dockBar` | `Stack` + `PanGesture` 滑块轨道、`#40FFFFFF`/`#33000000` 0.5vp 高光描边 | 系统无「可拖拽 Dock 滑块」组件；描边是玻璃折射高光（API 无法用 sys.color 表达渐变半透明描边） |
| `Theme.scrim` / 浮层遮罩 / 角标底 | `#99000000`、`#CCFF5C7A`、`#99B07CFF` | 半透明遮罩与图卡角标底无对应 sys.color；属视觉必需（官方 Token 为不透明语义色） |
| `SearchPage` 标签卡蒙层 | 透明→`#99000000` `linearGradient` | 图片文字防遮挡渐变，无系统 Token |
| `Index/EntryAbility.applySystemBarStyle` | `#FFFFFF`/`#000000`/`#00000000`、窗口背景 `#000000`/`#F1F3F5` | `setWindowSystemBarProperties` / `setWindowBackgroundColor` 仅接受字符串/Metrics，不能用 Resource |
| `Theme.glassBorder` / `HiddenTheme.cardBorder` | `#00000000` | 兼容旧 border 修饰的透明占位（无实际绘制） |
| `XxxPage` 按钮 `height/fontSize/padding` 数值 | 尺寸常量 | 本次只收敛颜色/圆角/图标到官方资源；系统 float 尺寸 Token（`ohos_id_text_size_*` 等）未逐一替换（非本次要求范围） |
| 隐藏媒体 HAR 内部子页返回（`HiddenSourcesPage`） | 圆形图标按钮 | HAR 内部页面切换（sources→home）非路由返回，NavDestination 仅覆盖 ROUTE_HIDDEN 入口 |

## 6. 修改文件清单（本轮）

- `entry/src/main/ets/common/Radius.ets`、`components/Glass.ets`（Theme→sys.color）、`components/Icon.ets`（SymbolGlyph + sys.symbol）
- `entry/src/main/ets/pages/Index.ets`（标题栏 titleFor、fill 符号对、textContrary、vibrator preset、窗口背景字符串）
- `entry/src/main/ets/pages/{DetailPage,ViewerPage,ActorPage,NovelReaderPage,DownloadsPage,LoginPage,ProfilePage,SettingsPage,SearchPage,RecommendPage,RankingPage}.ets`（去手写返回头部、badge 圆角、textContrary 等）
- `entry/src/main/ets/common/AppState.ets`（`applyResourceColorMode` / `isEffectiveLight`）、`entryability/EntryAbility.ets`（`applyStatusBarContentColor` + `mainWindow`）
- `features/hidden-media/src/main/ets/components/{HiddenMediaWidgets,HdIcon}.ets` 及 3 个 HAR 页面；删除 `entry` 与 HAR 的 `resources/rawfile/icons`

## 7. 构建与验证

| 项 | 值 |
| --- | --- |
| 构建 | `hvigorw assembleHap ... --no-daemon` → **BUILD SUCCESSFUL**（ArkTS 0 error；warning 均为既有 SDK 弃用类提示，如 `showToast/getContext` deprecated） |
| 新 HAP | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,653,462 B，sha256 `080202815537dc15453f055b413e28187c4cc72f5b2f368dccff00d3f8f3a8e1`）；unsigned `009a269f…`；上一版保留为 `…-signed-20261221-2216.hap`（`490cc6fa…`） |
| 模拟器实测 | **通过**（截图 `39_official_symbols_dock.jpeg`：系统 SymbolGlyph Dock 图标 + 蓝色选中胶囊 + 纯黑底；`40_official_profile.jpeg`：系统图标 + Grouped List；`41_official_settings_nav_bar.jpeg`：原生 NavDestination 标题栏 + 圆形毛玻璃返回按钮 + 系统蓝开关 + 分组分割线；`42_official_search.jpeg`：纯黑底 + 大标题 + 无边框胶囊 Search/分类 chips + 16vp 标签卡）；返回键从设置页正确回到上一页（NavDestination pop + 镜像同步） |
| 未复核 | 浅色模式截图、Dock 拖动实拍、其余二级页（detail/actor/viewer 等）标题栏样式（用户同时占用模拟器）；仅模拟器，未真机 |

## 8. 第十轮补充（2026-12-21 收尾）

- Dock 滑块几何在第十轮重做：`onAreaChange` 移入滑块所在内层 `Stack`，按扣掉左右 4vp padding 的 5 等分格宽计算滑块宽度与 `translate` 基准，`PanGesture` 拖拽与松手吸附均经 `clampDockX/nearestTabForX` 约束；详见 `docs/final-wrapup.md` §2。
- 原第九轮 16 条 SDK 建议告警（弃用 API ×51、可能抛出未捕获 ×2 等）已清零：`common/Toast.ets` / HAR `components/HdUi.ets` 迁移弃用弹窗/Toast，`getHostContext()` 替换 `getContext(this)`，`Prefs/AuthService/HiddenMediaStore/MediaSourceRegistry/HiddenPlayerController` 补 try/catch；media/crypto syscap 以 `canIUse` + `// @SuppressWarnings syscap` 标注，`WRITE_IMAGEVIDEO` 以 `// @SuppressWarnings permission` 标注（不申请 ACL 权限）。
- 修复 `AppState.applyResourceColorMode` 与 `EntryAbility.onConfigurationUpdate` 在「跟随系统」主题下的递归栈溢出；Clean + Debug 构建 0 error / 0 warning；Release 构建签名成功。
