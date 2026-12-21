# 图标体系与上游溯源（icon-sources）

> **2026-12-21 第九轮更新**：按「纯官方原生化」最新要求，应用内部图标已统一改为 HarmonyOS 官方 SymbolGlyph + $r('sys.symbol.*')（清单见 docs/official-native-convergence.md §3）；本文件转换的 SVG（resources/rawfile/icons/）已从工程移除，以下内容仅作为历史记录与上游备选素材保留（tools/convert-nexioui-icons.js 仍可复现）。

本文件记录 HarmonyOS 端内部图标的来源、转换方式与使用位置。原则：**不自行设计新图标**
（修正此前用字符/Emoji 代替图标的做法），全部复用 Pexiov Android 上游使用的图标定义并转换为 HarmonyOS 可用的 SVG。

## 1. 上游依据

| 项 | 值 |
| --- | --- |
| Android 上游 | `Rinrroy/Pexiov`（本仓库 `main` 基线 `2f335c9`，v1.6.119） |
| 内部图标库 | `com.github.HaoZai000.NexioUI:nexioui`（`gradle/libs.versions.toml` 固定 `0.1.13-pexiov1`，由 JitPack 提供，本地补丁见 `docs/nexioui-*.patch`） |
| 图标定义来源 | `https://github.com/HaoZai000/NexioUI`（本仓库转换基于 tag **0.1.11** 的 `nexioui/src/commonMain/kotlin/com/haooz/nexioui/icon/`） |
| 版权/许可 | NexioUI 图标文件头：`Copyright 2025, compose-miuix-ui contributors` / `SPDX-License-Identifier: Apache-2.0`；转换后的 SVG 保留同一许可，随工程一起分发 |
| 上游其他图标 | `ImageViewerScreen.kt`、`NovelScreen.kt` 少量 Material Filled 图标（见 §4，本轮未使用） |

上游 `NexioIcons.X` 是 `NexioIcons.Regular.X` 的别名（`imageVector` 为 24dp 规范，viewBox 约 1000–1400 单位，
采用 Y 轴翻转 `group(scaleY = -1f, translationY = H)`）。

## 2. 转换方式（可重复、可追踪）

- 工具：`tools/convert-nexioui-icons.js`（Node，无第三方依赖）。
  - 从 NexioUI 0.1.11 下载对应 `icon/extended|basic/<Name>.kt` 到临时目录（命名 `ext_<Name>.kt` / `basic_<Name>.kt`）；
  - 解析 `NexioIcons.Regular.<Name>` 的 `PathNode.MoveTo/LineTo/QuadTo/HorizontalTo/VerticalTo/Close`（或 `basic/*` 的
    `moveTo/lineTo/curveTo/quadTo/close` DSL），输出 `resources/rawfile/icons/ic_<name>.svg`（`fill="#000"`，由 `Image.fillColor` 运行时着色）；
  - 上游更新图标时：重新下载对应 `.kt` → 重新运行脚本 → 覆盖 rawfile SVG 即可，映射关系不变。
- HarmonyOS 渲染：统一组件 `harmony/entry/src/main/ets/components/Icon.ets`
  （`Icon`、`IconButton`、`BackAction`；`upstreamIconSource(name)` 返回上游文件路径）；
  隐藏媒体 HAR 因模块隔离自带同款 `HdIcon.ets` + 4 个 SVG（`features/hidden-media/src/main/resources/rawfile/icons/`）。
- 图标资源目录：`harmony/entry/src/main/resources/rawfile/icons/`（17 个 SVG，见 README.txt）。

## 3. 图标映射表

| rawfile（`icons/`） | 上游 NexioUI 定义（0.1.11） | 上游 Pexiov 使用位置 | HarmonyOS 使用位置 |
| --- | --- | --- | --- |
| `ic_promotions.svg` | `extended/Promotions.kt`（Regular） | `NexioPixivApp.kt` 底栏「推荐」 | Dock「推荐」 |
| `ic_sort.svg` | `extended/Sort.kt`（Regular） | `NexioPixivApp.kt` 底栏「排行」 | Dock「排行」 |
| `ic_search.svg` | `basic/Search.kt`（Basic.Search，fill EvenOdd） | `MainTopBar.kt` 搜索入口 | Dock「搜索」 |
| `ic_favorites.svg` | `extended/Favorites.kt`（Regular） | `DetailScreen.kt` 未收藏 / `IllustTile.kt` | Dock「星标」未选中、详情「收藏」未选中、收藏数、卡片收藏数、隐藏媒体收藏 |
| `ic_favorites_fill.svg` | `extended/FavoritesFill.kt`（Regular） | `NexioPixivApp.kt` 底栏「星标」、`DetailScreen.kt` 已收藏 | Dock「星标」选中、详情「已收藏」、隐藏媒体已收藏 |
| `ic_contacts_circle.svg` | `extended/ContactsCircle.kt`（Regular） | `NexioPixivApp.kt` 底栏「我的」 | Dock「我的」、「我的」头像占位 |
| `ic_chevron_backward.svg` | `extended/ChevronBackward.kt`（Regular） | `DetailScreen.kt` / `SearchScreen.kt` / `NovelScreen.kt` 返回 | 全部页面「返回」按钮（`BackAction`） |
| `ic_chevron_forward.svg` | `extended/ChevronForward.kt`（Regular） | `FollowingScreen.kt` 列表项进入 | 我的页入口、设置主题行、搜索建议/画师行 |
| `ic_download.svg` | `extended/Download.kt`（Regular） | `DetailActions.kt` 下载、`NovelScreen.kt` 导出 | 详情「下载」、看图「下载本页」、小说「导出TXT」、我的「下载队列」 |
| `ic_settings.svg` | `extended/Settings.kt`（Regular） | 设置图标集（同库） | 我的「设置」入口 |
| `ic_hide.svg` | `extended/Hide.kt`（Regular） | `MuteActions.kt` 隐藏/屏蔽 | 我的「隐藏媒体」入口 |
| `ic_filter.svg` | `extended/Filter.kt`（Regular） | `SearchScreen.kt` 筛选、`FavoritesScreen.kt` | 搜索「筛选」行 |
| `ic_refresh.svg` | `extended/Refresh.kt`（Regular） | `FavoritesScreen.kt` / `FollowingScreen.kt` / `CacheScreen.kt` | 推荐/排行「刷新」 |
| `ic_close.svg` | `extended/Close.kt`（Regular） | `SearchScreen.kt` 清除（Basic.Close 同义）、`MuteActions` 等 | 搜索历史单条删除、收藏编辑已选标签移除、隐藏媒体移除条目 |
| `ic_expand_less.svg` | `extended/ExpandLess.kt`（Regular） | 同库展开/收起 | 搜索热门标签「收起」 |
| `ic_expand_more.svg` | `extended/ExpandMore.kt`（Regular） | 同库展开/收起 | 搜索热门标签「展开」 |
| `ic_play.svg` | `extended/Play.kt`（Regular） | `UgoiraPlayer.kt` 播放 | 作品卡片动图（ugoira）角标 |

隐藏媒体 HAR 复制了其中 4 个：`ic_favorites`、`ic_favorites_fill`、`ic_close`、`ic_chevron_backward`
（`harmony/features/hidden-media/src/main/resources/rawfile/icons/`）。

### 状态约定

- **普通/选中**：`ic_favorites`（线框）→ `ic_favorites_fill`（实心）用于「星标」Tab 与详情「收藏」按钮；
  其余 Dock 图标沿用上游单图标 + 主题色高亮（选中 `Theme.accent`，未选中 `Theme.textMuted`）。
- **禁用**：`IconButton` 通过 `isEnabled=false` 降为 35% 透明度；`Icon` 颜色由调用方状态决定。
- **点击反馈**：`IconButton` 按压 50% 透明度；Dock 选中态胶囊背景（沿用上游选中滑块语义，HarmonyOS 端用玻璃胶囊实现）。
- **着色**：所有 SVG `fill="#000"`，由 `Image.fillColor(color)` 按深/浅主题 token 覆盖。

## 4. 已知差异 / 未移植图标

- 上游 `NexioIcons.Basic.Close` 是描边（stroke）X，`Image.fillColor` 无法给描边着色；清除/关闭类场景改用上游同义的
  `Regular.Close`（填充 X），外观语义一致。
- 上游 `ImageViewerScreen.kt` / `NovelScreen.kt` 的 Material Filled 图标（`Close / Translate / Download / SwapHoriz /
  SwapVert / GridView / ContentCopy`）对应的 HarmonyOS 看图/小说页当前使用文字按钮 + 上述 Downloaded/Export 图标，
  其余功能（翻译、旋转、网格）尚未在 HarmonyOS 端实现，未引入未使用的 Material 图标资源。
- 上游 `Share / Link / Notes / Translate / Update` 等图标对应功能（分享、链接、更新、批量翻译）在 HarmonyOS 端尚未实现或未接入按钮，暂未引入。

## 5. 桌面应用图标

> 第十轮更新：应用内图标已在第九轮全部切换为官方 `SymbolGlyph` + `$r('sys.symbol.*')`，上文第 1–4 节的 SVG rawfile 图标体系仅作为历史记录保留。

桌面（启动器）应用图标已在第十轮按上游 Android 自适应图标转换替换（2026-12-21）：

- 上游来源：`app/src/main/res/drawable/ic_launcher_background.xml`（`#FF80E3E0` 满幅）与
  `ic_launcher_foreground.xml`（白色 "P" 路径，viewport 192，`group pivot=96,96 scale=0.68`），
  由 `mipmap-anydpi-v26/ic_launcher.xml` 组合。
- 转换产物（矢量 pathData 按 0.68 比例居中光栅化）：
  - `harmony/AppScope/resources/base/media/background.png`（1024×1024，青底）
  - `harmony/AppScope/resources/base/media/foreground.png`（1024×1024，白 P 前景）
  - `harmony/entry/src/main/resources/base/media/background.png`（1024×1024）
  - `harmony/entry/src/main/resources/base/media/foreground.png`（1024×1024）
  - `harmony/entry/src/main/resources/base/media/startIcon.png`（144×144，白 P，启动窗口图标）
- 引用关系未变：`AppScope/app.json5` `icon: $media:layered_image`；`entry/module.json5` `icon: $media:layered_image`、
  `startWindowIcon: $media:startIcon`、`startWindowBackground: $color:start_window_background`；
  两份 `layered_image.json` 仍为 `background: $media:background` / `foreground: $media:foreground`。
  `entry/src/main/resources/base/element/color.json` 的 `start_window_background` 设为 `#80E3E0`（`dark` 为 `#000000`）。
- 上游仓库（fetch 到 `f3e426d`）没有 HarmonyOS 工程/图标资源，未 merge/pull 覆盖现有改动；仅按上游 Android 图标生成上述 PNG。
- 若设备仍显示旧图标，请卸载重装（`hdc uninstall com.nexio.pixiv.harmony` 后重新安装，注意会清数据）或清理启动器缓存/重启模拟器。

## 6. 第十三轮：外部素材包「小果冻的素材.zip」核对（2026-12-21）

用户附件 `C:\Users\muzi\Downloads\小果冻的素材.zip`（解压核对目录 `D:\12.21\.nexioui\jelly\`）内容清点：

| 文件 | 规格 | 内容 |
| --- | --- | --- |
| 画板 1 副本 3.png | 192×192 | `#80E3E0` 青底 + 白色 "P" 合成图 |
| 画板 1 副本 4.png | 192×192 | 纯 `#80E3E0` 青底（背景层） |
| 画板 1 副本 5.png | 192×192 | 透明底白色 "P"（前景层） |
| 画板 1 副本 3.svg | viewBox 192 | `.cls-1{fill:#80e3e0}` 满幅 rect + 白色 "P" path |

结论：

- 该包**仅含启动器图标素材**（背景/前景/合成 + 同源 SVG），与第 5 节已确认的启动图标同源同色
  （`#80E3E0` + 白 P，viewport 192），**不含任何业务图标**。
- 新增图标 0、替换图标 0：现有 1024×1024 分层 PNG 分辨率高于包内 192×192，替换只会降质；
  `layered_image.json`、`app.json5`、`module.json5` 引用与 `COLOR_MODE_NOT_SET` 全部保持不动。
- 未覆盖项：无。业务语义图标已由 20 个官方 `sys.symbol.*` 覆盖（见第 5 节约定），
  包内素材无法补充任何业务缺口；包内 SVG 的 P 路径与上游 `ic_launcher_foreground.xml` 语义一致，无需二次转换。
- 命名冲突核对：包内文件名（画板 1 副本 *）与 `AppScope/resources/base/media/`、
  `entry/src/main/resources/base/media/` 现有资源（background/foreground/startIcon 等）无重名，未落盘任何包内文件。
