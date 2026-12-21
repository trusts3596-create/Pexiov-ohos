# CHANGELOG_AGENT — Agent 修改记录（HarmonyOS 移植）

> 按任务书执行纪律记录每一轮改动；详细说明见各轮文档与 `AGENT_HANDOFF.md`。

## 2026-12-21（第十三轮）— Dock 防透字 + 卡片对比度 + 多形态断点 + 图标包核对
- Dock 材质：新增 `Theme.dockScrim` 中性高不透明底（浅 `#E6F1F3F5` / 深 `#E0000000`）叠在 `backgroundBlurStyle(COMPONENT_THICK)` 上，消除暖灰偏色与下层卡片文字/点赞数重影；第十二轮动态模糊独立层、滑块居中、单层避让、`COLOR_MODE_NOT_SET` 全部保持。
- 断点：`gridColumns` 改用官方 GridRow 默认阈值（`grid_row.d.ts:403-499`）：`<600vp` 用户基准列、`<840` ≥3、`≥840` 且高 `<500vp`（手机横屏）≥3、其余 ≥4（上限 4）；`display.on('foldStatusChange')` 折叠切换重读避让区；四页 `@StorageProp('windowWidthVp')` 响应。
- 卡片：封面 Stack `aspectRatio + maxHeight + clip(true)` 修横屏标题压图；底部整高暗角渐变 stop 0.6→1 提升浅色插画角标对比；`dockContentInset(ind)=72+max(ind-8,12)` 单一来源替换各页旧避让；推荐/排行/星标 Scroll 内容 Column 补 `width('100%')` 修窄列。
- 灰块回归诚实记录：百分比高度子节点在内容自适应 Stack 中按 `maxHeight` 约束解析（实测 467vp≈938×0.5），一级改整高渐变无效，最终改 Stack 自身定高；证据 `round13_bug_*` / `round13_mid_*`。最终修复 Clean 0 error / 0 warning；真机重装复核待用户设备空闲（交付时手机正被用户操作，已停止真机自动化）。
- 四形态自检：竖屏真机实测；横屏 ≈984×441→3 列、折叠展开 707×773→3 列、平板 1440×960→4 列为代码级断点自检（模拟器全 x86_64，akinterop 1.2.0 无 ohos_x64 变体，arm64 HAP 装不进模拟器；ohosX64 尝试已回滚）。
- 图标包：`小果冻的素材.zip` 仅启动器分层素材（192×192 #80E3E0+白 P），与已确认启动图标同源；新增 0 / 替换 0 / 未覆盖 0，launcher 与 COLOR_MODE_NOT_SET 未动（`docs/icon-sources.md` §6）。
- 产物：签名 HAP 16,601,893 B / `bb30549e…`，旧包归档 `…-20261221-2333.hap`，Downloads 副本刷新。文档 `docs/multi-form-dock-contrast.md`。
- 补充（23:35–23:43）：r13d 真机实测灰块消除（`round13d_*`）；r13e 封面 Stack 统一 `borderRadius(Radius.medium)+clip`、移除 Image/占位各自圆角；`GRID_MARGIN/GRID_GAP 12→16` 单源、搜索页 5 处 16vp 改引常量；占位与插画共用 Stack 定高约束。r13e Clean 0/0 + 真机实测（`round13e_rec0/rec1`）。HAP 16,601,782 B / `74873b94…`，r13d 归档 `…-20261221-2343.hap`。看图页顶栏红圈为用户标注非 Bug 未动。
- 折叠屏/横屏模拟器实测：用户批准解锁工具链（Kotlin 2.4.21-0.2.0-05 + akinterop 1.3.0-12 含 ohos_x64），交接见 `docs/x64-unlock-handover.md`。

## 2026-12-21（第十二轮）— Dock 动态模糊（仅公开 ArkUI API）
- 新增 `common/DockMotion.ets`：拖拽 `GestureEvent.velocityX` / 滚动 `onDidScroll` 逐帧偏移归一化为 0..1 活动度，32ms + 死区 0.04 节流写 `AppStorage('dockMotion')`，Idle/松手立即归零 + 140ms 空闲兜底。
- `Index.ets` 双层材质：底座 `backgroundBlurStyle(COMPONENT_THICK)` 不变；新增与 Dock 同足迹的透明层 `backdropBlur(dockBlur)`（上限 24vp、`HitTestMode.None` 不拦手势），归零时 260ms EaseOut 恢复基准；拖拽期滑块胶囊 `scale 1→1.06` 中心缩放过渡。踩坑：外壳直接叠 `backdropBlur(0)` 会覆盖材质模糊（静态底座消失），故改独立层；证据 `round12_regression_single_layer.jpeg`。
- 五板块滚动挂点：推荐/排行/星标/搜索主 `Scroll` 用 `(xOffset,yOffset,state)` 签名，`ProfilePage` `List` 用 `(scrollOffset,state)` 签名（SDK d.ts 核实）。
- 圆角统一：`Icon.ets` IconButton 唯一数字圆角 `999` → `Radius.capsule`；其余板块已全 Token 化。
- 构建 0 error / 0 warning；模拟器实测静态底座、fling 增强、拖拽中滑块跟随+增强模糊、松手吸附居中（`round12_dock_*.jpeg`）。HAP 16,595,604 B / `07f58131…`，旧包归档 `…-20261221-2308.hap`，Downloads 副本同步刷新。文档 `docs/dock-dynamic-blur.md`。

## 2026-12-21（第十一轮）— 卡片网格统一 + 横屏/宽屏断点
- 统一度量：`Glass.ets` 新增 `GRID_MARGIN=12` / `GRID_GAP=12` / `gridColumns(base)`；推荐/排行/星标三页边距、行列间距、卡片文本内边距（10/10/6/8）统一；网格 `Scroll` 补 `.align(Alignment.Top)` 消除星标页垂直居中空白。
- 行内等高：`IllustGrid.rowRatio` 取行内最高封面比例（收敛 0.66–1.45）作为 `coverRatioOverride`，同行封面等高、文字基线对齐；`IllustCard` 封面 `constraintSize({ maxHeight: windowHeightVp * 0.5 })` 防横屏标题裁切。
- 横屏断点：`Index` 根容器 `onAreaChange` 写 `AppStorage('windowWidthVp'/'windowHeightVp')`；宽屏自动扩列（`floor(width/240)`，上限 6）；Dock `width('94%') + constraintSize({ maxWidth: 560 })` 保持居中紧凑；底部避让仍单一来源不叠加。
- 构建 0 error / 0 warning；模拟器竖屏实测星标/排行网格对齐无裁切（`round11_*.jpeg`）；横屏为代码级适配（模拟器无旋转注入）。HAP 16,577,643 B / `3a2a19f7…`，旧包归档 `…-20261221-2247.hap`，并复制一份到 `C:\Users\muzi\Downloads\`。文档 `docs/grid-landscape-fix.md`。

## 2026-12-21（第十轮）— 最终收尾：官方资源复核 + Dock 滑块修复 + 上游图标 + Release 打包
- Dock 滑块：`Index.ets` 将 `onAreaChange` 移入滑块所在内层 `Stack`，按 `(width - 8) / 5` 计算格宽与 `translate` 基准（gap 2、滑块高 52/y 4），`clampDockX`/`nearestTabForX` 约束 PanGesture 拖动与松手吸附，Tab 列 `justifyContent/alignItems Center` 居中；底部避让仅保留 Dock 外框 `margin.bottom`。模拟器逐 Tab 点击 + 拖动吸附验证（`round10_*.jpeg`）。
- 启动崩溃修复：`AppState.applyResourceColorMode` 记录 `appliedColorMode` 并在 `setColorMode` 前赋值，阻止 `onConfigurationUpdate → refreshSystemTheme → applyTheme` 在「跟随系统」主题下无限递归 `RangeError: Stack overflow!`。
- 上游图标：临时 `git fetch upstream`（`f3e426d`）确认上游仅 Android；按上游 `ic_launcher_background/foreground.xml`（#80E3E0 + 白 P scale 0.68）生成 `AppScope` 与 `entry` 的 `background/foreground`（1024）与 `startIcon`（144），`layered_image.json` 引用不变，`start_window_background` 改 `#80E3E0`；模拟器桌面图标已刷新。
- 编译告警清零：新增 `common/Toast.ets` / HAR `components/HdUi.ets`（safeToast/safeAlert/safeActionSheet，58 处弃用 API 迁移）、`getHostContext` 2 处；`Prefs/AuthService/HiddenMediaStore/MediaSourceRegistry/HiddenPlayerController` 补 try/catch；media/crypto syscap 加 `canIUse` + `// @SuppressWarnings syscap`；`DownloadManager.exportToAlbum` 受限权限 `WRITE_IMAGEVIDEO` 用 `// @SuppressWarnings permission` 并保留沙箱回退；`entry/src/main/cpp/CMakeLists.txt` 加 `-Wno-unused-command-line-argument` 消除 SDK clang 驱动告警。Clean + Debug 全量构建 **0 error / 0 warning**。
- Release：`buildMode=release` 构建签名成功（仅 hvigor 1 条未开混淆提示）；产物 `Pexiov-1.6.119-harmony-arm64-release-signed.hap`（8,170,195 B，`7668d334…`）；Debug 最终包 16,569,455 B / `b41921b9…`；旧包全部时间戳归档。文档 `docs/final-wrapup.md`（资源清单/改动清单/保留手写实现/图标与缓存提醒）。

## 2026-12-21（第九轮）— 纯官方原生化规范收敛
- 全部颜色改官方 sys.color（background / card_bg / component_normal / list_separator / emphasize / text_primary·secondary·tertiary / text_primary_contrary / warning / connected / alert），AppState.applyTheme 同步 setColorMode 使系统资源跟随深浅色；HiddenTheme 同步。
- 圆角改官方 sys.float.corner_radius_level12/10/8/6/4（24/20/16/12/8）。
- 图标全部改官方 SymbolGlyph + sys.symbol（house/ranking/magnifyingglass/heart/person/gearshape/download/eye_slash/slider_horizontal_2/arrow_clockwise/xmark/chevron_*/play_fill 及 _fill 对）；删除自绘 SVG rawfile 与 BackAction。
- 所有二级页启用 NavDestination 系统标题栏（圆形毛玻璃返回按钮），移除 Detail/Viewer/Actor/Novel/Downloads/Login/HiddenHome 手写返回头部；隐藏媒体内页返回改圆形图标按钮。
- 触感改官方 preset（ohos.vibrator.preset.impact, count 1）；EntryAbility.onConfigurationUpdate 同步 setWindowSystemBarProperties 状态栏反色。
- 文档 docs/official-native-convergence.md（含官方资源清单与保留手写项）；HAP 08020281…；截图 39–42。

## 2026-12-21（第八轮）— 纯血 HarmonyOS NEXT 风格重构
- 色板：`Theme` 去灰去描边（bgPrimary `#000000`、bgCard `#1A1A1D`、bgElevated `#262629`、divider `#1AFFFFFF`、accent `#0A59F7`、文字 `#E6/99/66FFFFFF`；glassBorder 透明全局停用 1px 描边；`GlassBackground` 纯黑 + expandSafeArea）。
- 圆角：`Radius` 改为 24/20/16/12 + capsule/circle（HiddenRadius 同步）；63+ 处引用已用 Token。
- 原生 Grouped List：`ProfilePage` 重写（24vp 资料卡、下载+设置同组 20vp、浏览历史整组平铺 + 0.5vp 缩进分割线）；`SettingsPage` 重写为 ListItemGroup（内容过滤/外观/屏蔽/下载/AI/隐藏媒体/关于）并由 `Navigation + NavDestination` 承载（系统标题栏/返回按钮，AI 输入框 12vp `#262629` 无描边）。
- Index：路由栈迁移到 ArkUI 原生 `Navigation(this.navStack)` + `NavDestination`（mirror routes + onPop 同步）；Dock 改为 `backgroundBlurStyle(COMPONENT_THICK)` 毛玻璃浮动栏 + `Stack` 分离的 `#0A59F7` 高亮滑块 + `PanGesture` 拖动/`curves.springMotion()` 吸附 + `vibrator.startVibration` 轻震（新增 VIBRATE 权限）；底部间距 `Math.max(bottomIndicatorHeight-8,12)`。
- EntryAbility：全屏布局 + `TYPE_NAVIGATION_INDICATOR` 高度写入 `AppStorage('bottomIndicatorHeight')` + `avoidAreaChange` 更新。
- 搜索页：Search 44/胶囊/`#1A1A1D` 无边框；分类 chip 无边框（选中 `#0A59F7`）；标签卡 16vp + `#99000000` 蒙层；大标题 30fp。
- 列表：推荐/排行/星标/搜索/详情/画师/小说/下载/我的/设置 全部补 `edgeEffect(Spring)` 与底部偏移（一级 `80+indicator`，二级 `indicator+24`）。
- 构建成功；HAP `490cc6fa…`；文档 `docs/harmonyos-next-style-refactor.md`；截图 `37`–`38`。

## 2026-12-21（第七轮）— 圆角规范统一 + 底部黑边修复 + 原生能力审计
- 新增 `common/Radius.ets`（capsule/large/medium/small/circle/badge）与隐藏媒体 `HiddenRadius`；全工程 **63 处** `borderRadius` 硬编码全部替换为语义 Token（entry 12 文件 + hidden-media 4 文件）。
- 修复窗口底部黑边：`EntryAbility` 启用 `setWindowLayoutFullScreen(true)`；`GlassBackground` `expandSafeArea(SYSTEM, TOP|BOTTOM)`；`Index` 以 `getWindowAvoidArea(TYPE_SYSTEM/TYPE_NAVIGATION_INDICATOR)` + `avoidAreaChange` 动态计算 `topInset/bottomInset` 并仅对内容容器统一 padding；`applySystemBarStyle` 按主题设置系统栏前景/背景色（`themeTick` 驱动）。
- 新增 `NATIVE_CAPABILITY_AUDIT.md`（SDK 实查：无 UIDesignKit/HDS、无 ShareKit；PhotoViewPicker/pasteboard/Refresh 可用未接入）、`docs/radius-and-window-fix.md`、`CHANGELOG_AGENT.md`。
- 构建：`hvigorw assembleHap` BUILD SUCCESSFUL；新 HAP 存入 `artifacts/` 并安装模拟器验证（黑边消失、Dock 位置/手势条/圆角）；上一版 HAP 保留。

## 2026-12-21（第六轮）— 搜索页专项优化 + 图标体系上游化
- 搜索页：键盘/编辑时隐藏 Dock（`onEditingChange` + `avoidAreaChange TYPE_KEYBOARD`）；编辑态专用布局—历史优先（单条删除/清空）、分类对应建议（真实 `tagInfo` 相关标签，防抖+缓存）、紧凑可展开标签墙（4↔8 张 74vp）、原生 Search 样式与状态反馈、`Scroll.align(Top)` 修复；`AppState.clearSearchHistory`；`TagWallService` 封面上限 18→8。
- 图标：`tools/convert-nexioui-icons.js` 将上游 NexioUI@0.1.11 `Regular` 矢量定义转换为 17 个 SVG（`resources/rawfile/icons/`）；`components/Icon.ets`（Icon/IconButton/BackAction + 上游溯源）；隐藏媒体 `HdIcon`；替换全部字符/Emoji 图标（Dock/返回/收藏/下载/刷新/筛选/隐藏等）；`docs/icon-sources.md`。
- 文档 `docs/search-page-optimization.md`；截图 `19–32`；新 HAP `2eb64ae1…`。

## 2026-12-21（第五轮）— 导航返回统一 + 原生 Search 栏 + 深浅主题
- `NavManager.ets`（浮层栈/页面拦截器/键盘状态/routeIdentity）；`Index` 重写 `onBackPress` 优先级、路由与 Tab 保活、Tab 历史、`open` 去重、`KeyboardAvoidMode.RESIZE`、`themeTick` 重挂载；`SearchPage` 原生 `Search` 组件；`Theme` 双色 token + 设置页主题循环 + `EntryAbility.onConfigurationUpdate`；隐藏媒体内部返回；`docs/navigation-and-search-rework.md`；截图 `01–18`。

## 2026-12-21（第四轮）— 上机验证与运行期修复
- 排行 404（空日期）/HTML（桌面 UA）/收藏数（rating_count 回退）；画师搜索补 Authorization；原图 jpg→png→gif 候选回退；收藏编辑弹窗（`is_registered` 语义、写后校验、删除）；屏蔽管理解除列表；搜索门槛筛选 + `searchFiltered` 自动翻页预算；`docs/migration-status.md` 更新。

## 2026-12-21（第一~三轮）— 审计、工程搭建、核心功能
- 共享层 KMP（core/models/pixiv-api/repository/translation/download/ohos-bridge，`PexiovCore` FFI）；ArkTS 客户端与隐藏媒体 HAR；签名 HAP 上模拟器首页渲染；见 `docs/dependency-audit.md`、`docs/architecture.md`、`docs/migration-status.md`。
