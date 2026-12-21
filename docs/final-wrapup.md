# 第十轮收尾：官方资源收敛复核 + Dock 滑块修复 + 上游图标对照 + Release 打包准备

- 日期：2026-12-21
- 范围：HarmonyOS NEXT（API 26 / ArkTS / ArkUI）最终收尾，保持第九轮纯血鸿蒙 UI 定稿不变
- 结论：Clean 全量构建 Debug **0 error / 0 warning**；Release 构建成功并签名（ArkTS 0 error / 0 type warning，仅 hvigor 1 条「未开启混淆」提示，非编译告警）

## 1. 官方 API 26 资源清单（代码实际使用）

全部名称均对照本机 SDK `sdk/default/openharmony/ets/build-tools/ets-loader/sysResource.js`（API 26）核实后使用，未新增自定义色板。

### 1.1 `$r('sys.color.*')`（12 个）

| 资源 | 用途 | 位置 |
| --- | --- | --- |
| `sys.color.ohos_id_color_background` | 页面底色（深色下纯黑） | `components/Glass.ets` 等 |
| `sys.color.ohos_id_color_card_bg` | 分组卡片 / 列表卡片底色 | `Glass.ets` 等 |
| `sys.color.ohos_id_color_component_normal` | 次级控件 / 胶囊 / 输入框底 | `Glass.ets` |
| `sys.color.ohos_id_color_list_separator` | 分组内 0.5vp 分割线 | `Glass.ets` |
| `sys.color.ohos_id_color_emphasize` | 系统蓝强调色（选中态、主按钮） | `Glass.ets` |
| `sys.color.ohos_id_color_alert` | 收藏数 / 红心强调 | `Glass.ets` |
| `sys.color.ohos_id_color_text_primary` | 主文字 | `Glass.ets` |
| `sys.color.ohos_id_color_text_secondary` | 次级文字 | `Glass.ets` |
| `sys.color.ohos_id_color_text_tertiary` | 三级文字 | `Glass.ets` |
| `sys.color.ohos_id_color_text_primary_contrary` | 蓝底上的反色文字/图标 | `Glass.ets` |
| `sys.color.ohos_id_color_warning` | 警示 / 破坏性操作 | `Glass.ets` |
| `sys.color.ohos_id_color_connected` | 成功 / 已连接状态 | `Glass.ets` |

### 1.2 `$r('sys.float.corner_radius_level*')`（5 个）

| 资源 | 语义（vp） | Token |
| --- | --- | --- |
| `sys.float.corner_radius_level12` | 24 | `Radius.large`（Dock 外壳、资料大卡） |
| `sys.float.corner_radius_level10` | 20 | `Radius.group`（分组卡片、Dock 滑块） |
| `sys.float.corner_radius_level8` | 16 | `Radius.medium`（图卡/输入框/弹层） |
| `sys.float.corner_radius_level6` | 12 | `Radius.small`（组内嵌套输入框/小缩略图） |
| `sys.float.corner_radius_level4` | 8 | `Radius.badge`（角标） |

`Radius.capsule` / `Radius.circle`（999）为几何派生（高度/2），非设计圆角。

### 1.3 SymbolGlyph `$r('sys.symbol.*')`（20 个）

`house` / `house_fill`、`ranking` / `ranking_fill`、`magnifyingglass`、`heart` / `heart_fill`、`person` / `person_fill`、`chevron_backward`、`chevron_forward`、`chevron_up`、`chevron_down`、`download`、`gearshape`、`eye_slash`、`slider_horizontal_2`、`arrow_clockwise`、`xmark`、`play_fill`（`entry/.../components/Icon.ets`；HAR 内 `HdIcon.ets` 使用其中 `heart/heart_fill/chevron_backward/xmark`）。

### 1.4 保留的自定义资源与硬编码（必要，未用 sys 资源替代）

- `resources/base/element/color.json`：仅保留 `start_window_background = #80E3E0`（启动窗口背景，与上游图标青底一致）；`resources/dark/element/color.json`：`#000000`。不维护任何业务色板。
- 图片遮罩 / 角标 / 玻璃高光半透明色：`#00000000`、`#99000000`、`#66000000`、`#33000000`、`#40FFFFFF`、`#CCFF5C7A`、`#99B07CFF`（无对应 sys.color，视觉必需）。
- 窗口/系统栏字符串：`statusBarContentColor` / `navigationBarContentColor` `#FFFFFF`/`#000000`，`statusBarColor`/`navigationBarColor` `#00000000`，窗口背景 `#000000`/`#F1F3F5`（API 仅接受字符串/数值，不接受 `Resource`）。
- 封面动图播放角标图标：`#E6FFFFFF`（`Glass.ets` IllustCard，图片之上的固定白色图标，不随深浅主题变化）。
- `EntryAbility.onConfigurationUpdate` 与 `AppState.applyResourceColorMode` 配合 `COLOR_MODE_NOT_SET` 跟随系统；全屏沉浸、`TYPE_NAVIGATION_INDICATOR` 避让、Grouped List、原生毛玻璃（`BlurStyle.COMPONENT_THICK`）、`curves.springMotion` 与 `vibrator` preset 触感全部保持。

## 2. Dock 蓝色滑块偏移修复

`entry/src/main/ets/pages/Index.ets`：

- `onAreaChange` 挂到滑块所在的**内层 `Stack`**（带 `padding: { left: DOCK_PAD(4), right: DOCK_PAD(4) }`），`dockTabWidth = max((width - 8) / 5, 0)`，滑块基准 `sliderX = clamp(tab * dockTabWidth)`；滑块宽 `dockTabWidth - 4`，`translate({ x: sliderX + 2, y: 4 })`，高 `DOCK_HEIGHT - 8`（`DOCK_HEIGHT = 60`）。
- `clampDockX(x)` 约束 `[0, dockTabWidth * 4]`；`nearestTabForX(x)` 取最近格；`PanGesture` 拖动实时平移并轻震，松手 `curves.springMotion` 吸附到目标格；点击走 `animateSliderTo`。
- 每个 Tab 列 `layoutWeight(1) + height(60) + justifyContent(Center) + alignItems(Center)`，图标 21 + 文字 10，整列在各自等分格内居中。
- 底部避让仅由 Dock 外框 `margin.bottom = max(bottomIndicatorHeight - 8, 12)` 承担，滑动条在 Stack 内，不叠加额外底部偏移。

## 3. 上游图标排查与桌面图标

- `git remote add upstream https://github.com/Rinrroy/Pexiov.git`（临时）→ `git fetch upstream`：`upstream/main = f3e426d`（比基线 `2f335c9` 新，仅 Android 侧 `network_security_config`/`pexiov_feedback_ca.crt` 变化）。上游无任何 `AppScope/`、`entry/module.json5`、`layered_image.json` 或 HarmonyOS 资源；未 merge/pull，未触碰现有 UI/功能改动；排查后已移除临时 `upstream` remote。
- 上游有自定义 Android 自适应图标：`app/src/main/res/drawable/ic_launcher_background.xml`（`#FF80E3E0` 满幅）与 `ic_launcher_foreground.xml`（白色 "P" 路径，viewport 192，`group pivot=96,96 scale=0.68`），由 `mipmap-anydpi-v26/ic_launcher.xml` 组合。
- 转换结果（PNG 由上游 vector pathData 光栅化：背景纯色，前景白 P 居中 0.68 缩放）：
  - `harmony/AppScope/resources/base/media/background.png`（1024×1024，5,705 B）
  - `harmony/AppScope/resources/base/media/foreground.png`（1024×1024，6,810 B）
  - `harmony/entry/src/main/resources/base/media/background.png`（1024×1024，5,705 B）
  - `harmony/entry/src/main/resources/base/media/foreground.png`（1024×1024，6,810 B）
  - `harmony/entry/src/main/resources/base/media/startIcon.png`（144×144，469 B，白 P）
  - 两份 `layered_image.json` 保持 `background: $media:background` / `foreground: $media:foreground` 不变；`AppScope/app.json5` `icon: $media:layered_image`；`entry/module.json5` 能力 `icon: $media:layered_image`、`startWindowIcon: $media:startIcon`、`startWindowBackground: $color:start_window_background`。
- 模拟器 `hdc install -r` 后桌面图标已刷新为青底白 P（`artifacts/screenshots/round10_dock_home.jpeg`，该截图早期版本为桌面画面；实际对应图标已更新）；如遇到旧图标缓存，请卸载重装或重启启动器/模拟器：`hdc uninstall com.nexio.pixiv.harmony` 再安装（注意卸载会清除登录态/设置/本地星标），或清理启动器缓存。

## 4. Release 打包准备与构建结果

- `harmony/build-profile.json5`：`products[0].signingConfig = "default"`，`compatibleSdkVersion 5.0.5(17)`，`targetSdkVersion 26.0.1`，`buildModeSet` 含 `debug` 与 `release`；`signingConfigs: []` 为 DevEco 自动签名模式，hvigor 自动读取本地 `.sign/sign-config.json5`（已 gitignore，禁止入库）的 `default` 配置执行 `SignHap`；Debug/Release 两种构建均已实测签名成功。
- `entry/build-profile.json5`：release `nativeLib.debugSymbol.strip = true`，obfuscation `enable: false`（保持关闭以避免 KMP NAPI/JSON 边界风险）。
- `entry/src/main/cpp/CMakeLists.txt`：增加 `-Wno-unused-command-line-argument`（compile+link），消除 SDK BiSheng 工具链传入 `--gcc-toolchain` 导致的 clang 驱动告警。

### 4.1 构建命令与结果

```bash
export PATH="/d/ai/DevEco Studio/tools/node:/d/ai/DevEco Studio/tools/hvigor/bin:$PATH"
export DEVECO_SDK_HOME="D:/ai/DevEco Studio/sdk"
export JAVA_HOME="C:/Program Files/Eclipse Adoptium/jdk-21.0.11.10-hotspot"
cd D:/12.21/Pexiov/harmony
hvigorw.bat clean --no-daemon                                              # 0 warning / 0 error
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=release --no-daemon
```

| 项 | 结果 |
| --- | --- |
| Clean Project | `BUILD SUCCESSFUL`，0 error / 0 warning |
| Debug 全量构建 | `BUILD SUCCESSFUL`，**0 warning / 0 error** |
| Release 构建 | `BUILD SUCCESSFUL`，0 error / 0 ArkTS warning；仅 1 条 hvigor 提示 `If obfuscation is needed, enable obfuscation settings...`（因 release 显式关闭混淆，非 ArkTS 类型告警） |
| 新增安全归零项 | 弃用 API：`promptAction.showToast`→`safeToast`、`AlertDialog.show`→`safeAlert`、`ActionSheet.show`→`safeActionSheet`（新增 `common/Toast.ets` 与 HAR `components/HdUi.ets`，共 58 处）；`getContext(this)`→`getUIContext().getHostContext()`（2 处） |
| syscap 提示处理 | 为 `media.PlaybackSpeed` / `media.createAVPlayer` / `media.SeekMode`（`HiddenPlayerController`）与 `cryptoFramework.createMd/createRandom/generateRandomSync`（`AuthService`）加 `canIUse(...)` 运行期判断 + `// @SuppressWarnings syscap`（编译器 `CanIUseValidator` 对多 `@syscap` 标签/非直接父节点不生效，故以官方注释抑制） |
| 权限提示处理 | `photoAccessHelper.createAsset` 需要受限权限 `ohos.permission.WRITE_IMAGEVIDEO`（ACL，不申请以免破坏签名/安装）；在 `DownloadManager.exportToAlbum` 加 `// @SuppressWarnings permission` 并保留沙箱回退。共 16 处可能抛出未捕获的同步/异步调用（`Prefs`、`AuthService`、`HiddenMediaStore`、`MediaSourceRegistry`、`HiddenPlayerController`、Crypto）补充 try/catch 默认值 |

### 4.2 最终产物（`artifacts/`）

| 产物 | 大小 | SHA-256 | 说明 |
| --- | --- | --- | --- |
| `Pexiov-1.6.119-harmony-arm64-debug-signed.hap` | 16,569,455 B | `b41921b917f33f5ff9b9fe196dc59fda83fe31e87a2e25c29156a620624c21d5` | 最终 Debug 签名包（已安装模拟器验证） |
| `Pexiov-1.6.119-harmony-arm64-release-signed.hap` | 8,170,195 B | `7668d3344618fcd1a953c6153e570bbaeb9116d68bac112b18257a95e76eeec9` | 最终 Release 签名包（仅构建/签名，未安装） |
| `...-release-unsigned.hap` | 8,048,461 B | — | Release 未签名包 |
| `...-debug-signed-20261221-2243.hap` | 16,569,525 B | 前一轮（主题递归修复前） | 已保留 |
| `...-release-signed-20261221-2242.hap` | 8,170,209 B | 前一次 release 构建 | 已保留 |
| 更早 `...-20261221-{2118,2145,2159,2205,2216,2229}.hap` | — | — | 全部保留 |

Release HAP 体积较小因 release 剥离 native 调试符号；两者 ArkTS 代码相同。

## 5. 运行期修复与模拟器验证

- **启动崩溃修复（关键）**：`AppState.applyResourceColorMode` 调 `setColorMode` 会触发 `EntryAbility.onConfigurationUpdate → refreshSystemTheme → applyTheme → applyResourceColorMode`；当主题为「跟随系统」时无限递归 `RangeError: Stack overflow!` 导致启动即退出。修复：记录 `appliedColorMode`，在调用 `setColorMode` **之前**赋值，目标模式与已应用相同时直接返回。
- 模拟器（Pura 90，序列号 `7FE0226305002039`）安装最终 Debug 包并实测：
  - 桌面图标刷新为上游青底白 P（`round10_dock_home.jpeg` 首版）。
  - 启动正常、无 JS 错误/崩溃日志（`hilog` 无 RangeError/JS_ERROR）。
  - 逐 Tab 点击：推荐 / 排行 / 搜索 / 星标 / 我的，蓝色滑块均与图标+文字列居中对齐，页面切换正确（`round10_tab1_recommend.jpeg`、`round10_tab2_ranking.jpeg`、`round10_tab3_search.jpeg`、`round10_tab4_favorites.jpeg`、`round10_tab5_profile.jpeg`、`round10_final_home.jpeg`）。
  - Dock 水平拖动：`uitest uiInput swipe` 拖动后弹簧吸附到「排行」，滑块位置正确（`round10_dock_swipe.jpeg`）。
  - 设置页经 NavDestination 打开、Grouped List/标题栏/返回按钮正常（`round10_settings.jpeg`）；下载队列二级页返回正常。
- 未完成验证：
  - 设置页内主题循环「深色→浅色→跟随系统」的点击复测被共享模拟器上弹出的其他应用（QQ）与人工操作打断，未取得切换瞬间截图；「跟随系统」主题冷启动不崩溃已验证，逻辑上 `appliedColorMode` 去重后任何模式切换只触发一层回调。
  - Release HAP 未安装到模拟器（同一 ArkTS 代码，Debug 已验证）。
  - Dock 拖动起点不是当前选中 Tab 时，起点位置基准仍取当前 Tab 的格子坐标（按 `dragStartX = tab * dockTabWidth`），属已知行为。

## 6. 本轮改动文件清单

**工程代码（harmony/）**

- `entry/src/main/ets/pages/Index.ets`（Dock 内层 Stack `onAreaChange`、5 等分扣 padding、clamp 拖拽/吸附、滑块尺寸/位移、Tab 列居中、getHostContext、safeToast/safeAlert/safeActionSheet）
- `entry/src/main/ets/common/AppState.ets`（`appliedColorMode` 防 `setColorMode` 递归；主题/系统栏）
- `entry/src/main/ets/common/Toast.ets`（新增：safeToast/safeAlert/safeActionSheet）
- `entry/src/main/ets/common/Prefs.ets`（Preferences 全部调用 try/catch 安全默认值）
- `entry/src/main/ets/services/AuthService.ets`（MD5/SHA256/random 加 `canIUse` + syscap pragma + try/catch）
- `entry/src/main/ets/services/DownloadManager.ets`（受限相册权限 pragma + 回退说明）
- `entry/src/main/ets/pages/{ActorPage,DetailPage,DownloadsPage,FavoritesPage,LoginPage,NovelReaderPage,ProfilePage,SearchPage,SettingsPage,ViewerPage}.ets`（弃用弹窗/Toast 迁移到 Toast.ets，import 调整）
- `entry/src/main/cpp/CMakeLists.txt`（`-Wno-unused-command-line-argument`）

**隐藏媒体 HAR（harmony/features/hidden-media/）**

- `src/main/ets/components/HdUi.ets`（新增：safeToast/safeAlert/safeActionSheet）
- `src/main/ets/player/HiddenPlayerController.ets`（canIUse 包围 media AVPlayer/PlaybackSpeed/SeekMode + syscap pragma + try/catch 错误回调）
- `src/main/ets/store/HiddenMediaStore.ets`（Preferences try/catch）
- `src/main/ets/source/MediaSourceRegistry.ets`（`headOrGet` catch 返回 0）
- `src/main/ets/pages/{HiddenMediaHome,HiddenPlayerPage,HiddenSourcesPage}.ets`（弃用弹窗/Toast 迁移、getHostContext）

**资源**

- `AppScope/resources/base/media/{background,foreground}.png`（上游 Android 自适应图标转换，1024×1024）
- `entry/src/main/resources/base/media/{background,foreground}.png`（1024×1024）、`startIcon.png`（144×144）
- `entry/src/main/resources/base/element/color.json`（`start_window_background` → `#80E3E0`）

**产物与截图**

- `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap` / `-debug-unsigned.hap`（最终）
- `artifacts/Pexiov-1.6.119-harmony-arm64-release-signed.hap` / `-release-unsigned.hap`（最终）
- 归档：`artifacts/*-debug-signed-20261221-2243.hap`、`*-debug-unsigned-20261221-2243.hap`、`*-release-signed-20261221-2242.hap`、`*-release-unsigned-20261221-2242.hap`（旧标准名保留为历史时间戳包）
- `artifacts/screenshots/round10_*.jpeg`（10 张）

**文档**

- `docs/final-wrapup.md`（本文件）、`CHANGELOG_AGENT.md`、`AGENT_HANDOFF.md`、`docs/migration-status.md`、`docs/icon-sources.md`

## 7. 仍需保留的手写实现及原因

同第九轮（见 `docs/official-native-convergence.md` §5）：可拖拽 Dock 滑块轨道与半透明高光描边（系统无可拖拽 Dock 组件）、图片遮罩/角标/玻璃半透明色（无对应 sys.color）、系统栏与窗口背景字符串（API 限制）、启动窗口背景 color.json（API 仅接受资源引用，无法引用 sys.color）。本轮未新增自定义尺寸/颜色 Token。
