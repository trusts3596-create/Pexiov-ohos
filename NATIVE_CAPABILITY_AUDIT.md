# NATIVE_CAPABILITY_AUDIT — Pexiov HarmonyOS 原生能力审计（2026-12-21）

> 本文件按任务书要求，对当前工程逐项核验 HarmonyOS 官方 / ArkUI 原生能力的**实际可用性**与接入状态。
> 所有「官方可用接口 / 最低 API」均以本机已安装 SDK 的 `.d.ts` 实查为准
> （DevEco Studio `D:\ai\DevEco Studio` DS-261.23567.138.36.2601450，HarmonyOS SDK 26.0.1，API 26，
> `D:\ai\DevEco Studio\sdk\default\openharmony\ets\api|kits|component`），**未核验的能力不做假设**。
> 状态图例：✅已实现并模拟器验证 ｜ 🔵已实现已编译(未验证) ｜ ⬜可用未接入 ｜ ❌当前 SDK 不提供

## 0. 工程环境（实查）

| 项 | 值 |
| --- | --- |
| SDK / API | HarmonyOS 26.0.1 / API 26（`ets/kits` 共 51 个 Kit，无 `@kit.UIDesignKit`；无 `@kit.ShareKit`） |
| 模块结构 | `entry`（ArkTS + ArkUI + C++ NAPI `libentry.so`）+ `features/hidden-media`（独立 HAR）+ `shared/`（KMP `libkn.so`） |
| 页面/导航 | 单 `@Entry` `pages/Index.ets`：自研路由栈（`ForEach`+`Visibility` 保活）+ Tab 历史 + `common/NavManager.ets` + `onBackPress` 优先级 |
| 窗口/安全区 | **本轮新增**：`setWindowLayoutFullScreen(true)` + `AvoidArea(TYPE_SYSTEM/TYPE_NAVIGATION_INDICATOR/TYPE_KEYBOARD)` 动态 insets + `GlassBackground.expandSafeArea` + `setWindowSystemBarProperties`；`KeyboardAvoidMode.RESIZE` |
| 图标 | `components/Icon.ets`（`Icon/IconButton/BackAction`）；17 个 SVG 由上游 NexioUI@0.1.11 转换，见 `docs/icon-sources.md` |
| 图片加载/缓存 | `common/ImageLoader.ets`：`@ohos.net.http` + `ImageKit`(`createImageSource/createPixelMap`)，内存 LRU 90，无磁盘缓存 |
| 网络 | `common/Http.ets`（`@ohos.net.http`）+ Kotlin 共享层构造请求/解析响应（`shared/*`） |
| 业务 | 登录 Web PKCE（ArkWeb + Asset Store）、推荐/排行/搜索/详情/收藏/画师/小说/下载/翻译/隐藏媒体等（见 `docs/migration-status.md`） |

## 1. 全局系统适配

| 能力 | 当前实现 | 官方接口（实查） | 最低 API | 状态 |
| --- | --- | --- | --- | --- |
| 沉浸式窗口 | `EntryAbility.onWindowStageCreate` → `windowStage.getMainWindowSync().setWindowLayoutFullScreen(true)` | `@ohos.window` `Window.setWindowLayoutFullScreen(boolean): Promise<void>` | 9 | ✅ 本轮（模拟器） |
| 状态栏/导航区域 Insets | `Index`：`getWindowAvoidArea(TYPE_SYSTEM)` + `TYPE_NAVIGATION_INDICATOR`，`on('avoidAreaChange')` 动态更新 `topInset/bottomInset`（vp） | `Window.getWindowAvoidArea(AvoidAreaType)`、`Window.on('avoidAreaChange', Callback<AvoidAreaOptions>)`（`AvoidAreaType`: TYPE_SYSTEM=0, CUTOUT=1, SYSTEM_GESTURE=2, KEYBOARD=3, NAVIGATION_INDICATOR=4） | 9（`on` API 12 返回 AvoidAreaOptions） | ✅ 本轮（模拟器） |
| 背景延伸至系统栏区域 | `GlassBackground` `.expandSafeArea([SafeAreaType.SYSTEM], [TOP, BOTTOM])` | `CommonMethod.expandSafeArea(types, edges)`，`SafeAreaType.SYSTEM/KEYBOARD`，`SafeAreaEdge` | 10 | ✅ 本轮（模拟器，黑边消失） |
| 系统栏前景色 | `Index.applySystemBarStyle()` 按主题 `setWindowSystemBarProperties({ statusBarContentColor, navigationBarContentColor, statusBarColor:'#00000000', navigationBarColor:'#00000000' })` + `setWindowBackgroundColor(Theme.bgBottom)` | `Window.setWindowSystemBarProperties(SystemBarProperties)`、`setWindowBackgroundColor(color)` | 9 / 9 | ✅ 本轮（深色；浅色逻辑同源） |
| 系统手势指示条 | 保持系统原生（未隐藏/未伪装）；深色主题下由系统绘制灰色指示条 | `setWindowSystemBarEnable(['status','navigation'])` 可控制显隐，本工程未调用隐藏 | 9 | ✅ |
| 深色/浅色主题 | `Theme` 双色 getter + `AppState.applyTheme/setTheme/themeLabel` + 设置页切换 + `onConfigurationUpdate` | ArkUI `UIContext.setKeyboardAvoidMode` / `Configuration.colorMode` / `getHostContext` | 11/9 | ✅ 模拟器（深/浅/跟随系统切换截图 `12–18`） |
| 系统字体/显示缩放 | 未做专门适配；布局使用 `layoutWeight/百分比/vp` 随窗口缩放 | `Configuration.fontSizeScale / screenDensity` | 9 | ⬜ 未接入 |
| 系统返回手势/返回键 | `@Entry Index.onBackPress()` 统一优先级（浮层→键盘→二级页→搜索编辑/结果→Tab 历史→系统）；隐藏媒体内部 `onBackHandler` | `CustomComponent.onBackPress?(): void \| boolean`（@Entry） | 7 | ✅ 模拟器（返回键/手势同一分发链；注入手势不被模拟器识别） |
| 键盘弹出与布局避让 | `UIContext.setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE)` + `avoidAreaChange(TYPE_KEYBOARD)` 维护 `keyboardShown`，搜索编辑/键盘显示时隐藏 Dock；取消/返回 `inputMethod.getController().stopInputSession()` | `@ohos.arkui.UIContext.setKeyboardAvoidMode`、`window.AvoidAreaType.TYPE_KEYBOARD`、`@kit.IMEKit inputMethod` | 11/9/9 | ✅ 模拟器（上一轮截图；本轮 insets 后键盘态待补拍复核） |

## 2. UI Design Kit（HDS）与高级组件核验

| 组件 | 实查结果 | 结论 / 降级 |
| --- | --- | --- |
| `HdsNavigation` / `HdsNavDestination` | SDK `ets/api`、`ets/kits`、`ets/component` 中**无定义**；`@kit.UIDesignKit` 不存在（SDK 仅含 openharmony 51 个 Kit） | ❌ 不可用 → 保留 ArkUI 原生导航（自研路由栈 + `onBackPress`，已保活/去重/返回优先级） |
| `HdsTabs` / `HdsTabsController` | 同上，无定义 | ❌ 不可用 → 悬浮 Dock 以 ArkUI `Row + Icon + backdropBlur + TransitionEffect` 实现（玻璃胶囊 + 选中态） |
| `hdsMaterial`（沉浸光感材质） | 无定义 | ❌ 不可用 → `backdropBlur`（Dock）+ 半透明 `Theme.dock/glass` 渐变+边框；未做全页实时背景模糊（性能） |
| `SymbolGlyphModifier` | `SymbolGlyph` 组件与 `SymbolGlyphModifier` 在 ArkUI 中存在（API 11+） | ⬜ 可用；本工程图标来自上游 SVG（`Image.fillColor`），未用系统符号表（避免改变上游图标语言） |
| 悬浮式底部页签 / 半模态 / 标题栏气泡 | ArkUI 原生 `bindSheet`(半模态)、`bindPopup`、`Menu` 可用（API 10+） | ⬜ 未接入（当前用系统 `ActionSheet`/`AlertDialog` 与自研浮层；后续可按需接入 `bindSheet`） |

## 3. 页面级原生能力现状

| 页面 | 已接入原生能力 | 缺口（⬜） |
| --- | --- | --- |
| 首页（推荐） | 玻璃 Dock、`ImageKit` 加载、`Refresh` 组件可用未接；列表 `Scroll` 保活 | 下拉刷新（ArkUI `Refresh`）、真瀑布流（当前等高两列） |
| 搜索页 | 原生 `Search`（`SearchController`、`cancelButton`、`searchButton`、`onEditChange/onSubmit`）、键盘 RESIZE + Dock 隐藏、`TransitionEffect`、历史/建议、标签墙折叠 | 真实标签联想在无词条/限流时仅显示直接搜索项（已接入 `tagInfo`） |
| 排行页 | 横向 `Scroll` 分类 chips、`onBackPress`、图标 | 原生页签（`Tabs`/胶囊分段）可选；日期选择器 |
| 星标页 | 本地/账号收藏、`AlertDialog` 确认 | 下拉刷新、长按菜单（当前为 `AlertDialog` 确认移除） |
| 我的页 | 图标体系、`activeTick` 保活刷新 | 头像选择（`PhotoViewPicker` 可用未接）、系统权限入口页 |
| 作品详情页 | 图标、收藏编辑浮层（`NavManager` 浮层优先关闭）、下载队列、相关推荐 | 分享（SDK 无 `ShareKit`/`systemShare`，见 §4）、评论输入、底部悬浮操作栏 |
| 看图页 | `ImageKit`、`PinchGesture` 缩放、原图候选下载 | 双击缩放、网格/旋转（Material 图标对应功能未实现） |
| 小说阅读页 | `DocumentViewPicker` 导出 TXT、字号/进度 | 阅读主题/行距设置面板 |
| 隐藏媒体 HAR | `AVPlayer`、独立存储、`MediaSourceProvider`、返回回调 | 字幕选择入口、自定义请求头 |

## 4. 系统媒体 / 文件 / 分享 / 剪贴板能力

| 能力 | 官方接口（实查） | 最低 API | 接入状态 |
| --- | --- | --- | --- |
| 系统文件保存/选择 | `@kit.CoreFileKit` `picker.DocumentViewPicker`（`@ohos.file.picker`） | 9 | ✅ 小说导出 TXT（`NovelReaderPage.exportTxt`：`DocumentSaveOptions` + `fs`） |
| 图片/视频选择 | `photoAccessHelper.PhotoViewPicker`（`@kit.MediaLibraryKit`，`@ohos.file.picker` 旧类已标弃用） | 12 | ⬜ 未接入（用户主动选文件场景应优先此 Picker，避免申请媒体库权限） |
| 图片保存到相册 | `photoAccessHelper.getPhotoAccessHelper().createAsset` | 10 | 🔵 `DownloadManager.exportToAlbum`（已知风险：`createAsset` 可能需 `WRITE_IMAGEVIDEO` 权限，失败回退沙箱） |
| 系统分享 | **SDK 无 `@kit.ShareKit` / `systemShare`**；仅有 `@ohos.app.ability.ShareExtensionAbility`（被拉起方）与 Want | — | ❌ 当前 SDK 无法调起系统分享面板；未用伪造方案替代 |
| 剪贴板 | `pasteboard`（`@kit.BasicServicesKit` `@ohos.pasteboard`） | 9 | ⬜ 可用未接入（如复制作品标题/链接/小说文本） |
| 视频播放 | `@kit.MediaKit` `media.AVPlayer` | 9 | ✅ 隐藏媒体播放器（🔵 未上机） |
| 文件访问/缓存 | `@kit.CoreFileKit` `fileIo`；本工程沙箱 `filesDir/Downloads` | 9 | ✅ 下载/导出；图片磁盘缓存 ⬜ |
| 安全控件/权限 | `AssetStoreKit`（`@kit.AssetStoreKit`）安全存取 Token/API Key | 12 | ✅ 登录令牌持久化 |

## 5. 交互 / 动画 / 反馈

| 项 | 现状 |
| --- | --- |
| 点击反馈 | Dock/图标 `IconButton` 按压缩放/透明度；搜索「取消」按压 55% 透明度；卡片/按钮 ArkUI 默认按压态 |
| 长按反馈 | 星标卡片长按移除、标签长按屏蔽、搜索历史长按删除（`LongPressGesture`） |
| 滑动/页面切换 | Tab 保活瞬时切换 + `TransitionEffect`（搜索编辑/结果/浮层/Dock 隐藏）；页间转场动画 ⬜ |
| 返回手势 | 系统返回统一走 `onBackPress`；Dock 无横向手势（避免与系统边缘返回冲突） |
| 弹窗动画 | 自研浮层 `TransitionEffect`；系统 `AlertDialog/ActionSheet` 原生动画 |
| 触觉反馈 | ⬜ 未接入 `@kit.SensorServiceKit` `vibrator`（可按需添加轻触觉） |
| 加载反馈 | `LoadingProgress` + `StatusHint`（加载/空/错误/重试） |

## 6. 性能 / 兼容性注意事项

- 未对整个页面做实时背景模糊；仅 Dock 使用 `backdropBlur(18)`（单组件小面积）。
- 页面保活：Tab 懒加载 + 路由 `ForEach`+`Visibility`，避免返回/切页重复创建与重复请求；`ImageLoader` 内存 LRU 90。
- 标签墙封面请求上限 18→8；真实联想 400ms 防抖 + 会话缓存 + 静默失败，减少 429 风险。
- 旧版本兼容：`build-profile` 沿用 `compatibleSdkVersion 5.0.5(17)`，`expandSafeArea`(10) / `setWindowLayoutFullScreen`(9) / `AvoidArea`(9–12) 均在范围内；API 12 以下 `avoidAreaChange` 回调类型为 `AvoidArea` 而非 `AvoidAreaOptions`（本工程仅按当前 API 26 工具链验证，低版本运行未验证）。
- 业务层未改动（Pixiv 登录/API/筛选、隐藏媒体均保持原逻辑）。

## 7. 明确未实现清单（不虚报）

1. HDS 官方组件（HdsNavigation / HdsNavDestination / HdsTabs / hdsMaterial）——当前 SDK 不可用，已用 ArkUI 原生能力降级；接入需升级到提供 UI Design Kit 的 SDK。
2. 系统分享——当前 SDK 无 ShareKit/systemShare 接口。
3. 下拉刷新（ArkUI `Refresh`）、图片/视频 Picker、剪贴板、通知、后台下载、触觉反馈、图片磁盘缓存、页间转场动画——可用未接入，列为后续迭代。
4. 真机验证：全部结论来自 Pura 90 模拟器（HarmonyOS 6.1.1）；未在真机验证。
5. 测试性质区分：**已实现** = 代码已接入；**已编译** = `hvigorw assembleHap` 通过；**模拟器验证通过** = 见 `docs/radius-and-window-fix.md` / `docs/search-page-optimization.md` / `docs/navigation-and-search-rework.md` 的截图与记录；**真机验证通过** = 无。

## 8. 2026-12-22 光感能力补充

- 环境光传感器：本机 API 26 `@ohos.sensor.d.ts:317` `sensor.on(SensorId.AMBIENT_LIGHT, callback, options)`（API 9，无 `@permission` 标注）、`:1205` `sensor.off`、`:4826/:4833` `LightResponse.intensity`。已接入 `common/AmbientLight.ets`，订阅失败/无传感器 catch 降级 NORMAL，设置页可关闭并持久化；状态：**已编译，真机待补**。
- 系统材质等级/环境光材质档位：本地 SDK `ets/api`、`ets/component` 未检索到 `materialLevel/material_level/blurLevel/blur_level/environmentLight/ambientLight` 公开符号；未硬写私有接口。Dock 继续使用公开 `COMPONENT_ULTRA_THICK` + 独立 `backdropBlur`，仅按环境光调整 scrim 透明度。
- 真机说明：本轮检查时手机前台为 DeepSeek（用户在用），未抢占前台、未安装新包、无真机截图/hilog；`docs/round-readout.md` 已记录逐项待补。

## 9. 2026-12-22 UIDesignKit 复核更正

- 此前「无 @kit.UIDesignKit / HdsTabs」结论有误：本机 API 26 SDK 的 **hms** 目录包含 `@kit.UIDesignKit.d.ts`，导出 `HdsTabs`、`HdsTabsController`、`HdsTabsAttribute`、`HdsTabsFloatingStyle`、`HdsTabsBackgroundStyle`、`hdsMaterial` 等；声明见 `hms/ets/api/@hms.hds.hdsBaseComponent.d.ets`（HdsTabs since 6.0.0(20)，`barFloatingStyle`/`hdsMaterial` since 6.1.0(23)）。
- 已接入底部导航：竖屏使用 `HdsTabs` + `BottomTabBarStyle` + `TabBarSymbol`（sys.symbol.* / sys.color.* 语义色），≥600vp 条件渲染卸载并用 Side Rail。
- 真机 LMR-AL00 运行时缺系统图案资源 `ohos_hmos_hds_tab_pattern`，`barFloatingStyle` 悬浮样式降级为原生标准底栏（未崩溃、未回退自绘）。

## 10. 2026-12-22 HdsTabs 接入结论回写

- `@kit.UIDesignKit` / `HdsTabs` 在 API 26 hms SDK 中确实存在并可通过编译，但真机 LMR-AL00 系统缺少图案资源 `ohos_hmos_hds_tab_pattern`，运行时 `barFloatingStyle` 悬浮材质不生效、底栏退化为整宽标准白条。
- 按用户策略已暂停 HdsTabs 替换并回滚竖屏 Dock 到此前可用的悬浮毛玻璃实现（`5335b9b` 状态 + Side Rail 质感优化）；待系统/机型补齐 HDS 图案资源后再评估迁移。
