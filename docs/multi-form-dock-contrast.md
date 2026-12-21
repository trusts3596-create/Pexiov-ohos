# 第十三轮：Dock 材质防透字 + 卡片对比度 + 多形态断点（2026-12-21）

任务书底线：仅用本地 SDK / 官方文档实际存在的 API；保持 `COLOR_MODE_NOT_SET` 跟随系统、
单层底部避让、Dock 滑块居中；不重写无关模块。本轮改动 7 个 ets 文件，Clean + Debug 构建 0 error / 0 warning。

## 1. 第一步只读审计结论（改码前）

用户横屏截图现象：暖灰半透明 Dock 透出下层卡片文字/点赞数（重影）；标题与点赞数压在封面图上。

| 位置 | 审计发现 | 处理 |
| --- | --- | --- |
| 网格列数 | 仅 `AppState.columns`（用户设置，默认 2），无窗口断点；第十一轮 `floor(width/240)` 上限 6 与官方断点语义不符 | `gridColumns(base)` 改用官方 GridRow 默认断点阈值 600/840vp + 矮视口规则 |
| 封面 Stack | 无 `clip`，横屏矮视口下 Image 按自身比例溢出卡片，标题/计数压图 | Stack `clip(true)` + 自身 `aspectRatio` 定高 + `maxHeight` 上限 |
| Dock 底座 | `backgroundBlurStyle(COMPONENT_THICK)` 上叠暖灰低不透明底色，下层文字透出 | 新增 `Theme.dockScrim` 中性高不透明底色（浅 `#E6F1F3F5` / 深 `#E0000000`） |
| 底部避让 | 各页独立写 `80 + ind`，与 Dock 外框 margin 口径不一 | 单一来源 `dockContentInset(ind) = 72 + max(ind-8,12)` |
| 动态模糊 | 第十二轮已踩坑：外壳叠 `backdropBlur(0)` 会擦除材质模糊 | 保留独立同足迹透明动态模糊层，本轮不动 |
| Scroll 内容 Column | 推荐/排行/星标三页缺 `width('100%')`（搜索页有），百分比宽度链失锚 → 星标页窄列 | 三页补 `.width('100%')` |
| 折叠态 | 无折叠监听，展开/折叠切换后避让与列数不刷新 | `display.on('foldStatusChange')` 重读避让区并发布 |

## 2. 官方 / 本地 SDK 依据摘要

| API | 依据（本地 SDK d.ts） | 用途 |
| --- | --- | --- |
| GridRow 默认断点 `["320vp","600vp","840vp"]` | `grid_row.d.ts:403-499`（参考 WindowSize） | 自定义等高网格取同阈值：`<600` 用户基准列；`<840` ≥3；`≥840` 且高 `<500vp`（手机横屏）≥3；其余 ≥4，上限 4 |
| `display.isFoldable / getFoldStatus / on('foldStatusChange')` | `display.d.ts:209 / 220 / 246`；`FoldStatus.FOLD_STATUS_EXPANDED = 1` | 折叠展开判定 + 切换时重读避让区 |
| `window.getWindowAvoidArea(TYPE_NAVIGATION_INDICATOR)` | window.d.ts（既有调用） | 单层底部避让唯一输入 |
| `backdropBlur(number)` / `backgroundBlurStyle` | `common.d.ts:21244 / 21263` / `19322` | 动态模糊层 / 底座材质；二者共享底层模糊半径（第十二轮实测），故分层 |
| `Scroll.onDidScroll` / `List` OnScrollCallback | `scroll.d.ts:1176 / 1568`（xOffset,yOffset,ScrollState）；`common.d.ts:27835`（scrollOffset,ScrollState）；`ScrollState` `list.d.ts:29` | 滚动活动度挂点（第十二轮沿用） |
| `linearGradient({angle, colors})`、`aspectRatio`、`constraintSize`、`clip`、`hitTestBehavior(HitTestMode.None)` | 通用公开属性（linearGradient 与 SearchPage 既有用法同源） | 封面底部暗角 / 定高 / 裁切 / 遮罩不拦手势 |

未引入任何私有接口；未新增 sys.color/sys.float/sys.symbol 之外的系统资源依赖。

## 3. 改动文件清单（7）

- `components/Glass.ets`：`Theme.dockScrim`；封面 Stack `aspectRatio(coverRatio()) + constraintSize(maxHeight=windowHeightVp*0.5) + clip(true)`，Image/占位/暗角全部 `width/height 100%`；暗角整高渐变 stop 0.6→1（`#00000000→#59000000`，必要硬编码）；`gridColumns` 断点重写；新增 `dockContentInset`。
- `pages/Index.ets`：Dock 外壳叠 `Theme.dockScrim` 底色；`setupFoldObserver()`（isFoldable 时发布 foldExpanded + 重读避让区，`foldStatusChange` 订阅，aboutToDisappear 解订）。
- `pages/RecommendPage.ets` / `RankingPage.ets` / `FavoritesPage.ets`：`dockContentInset` 替换旧避让表达式；`@StorageProp('windowWidthVp')` 断点响应；Scroll 内容 Column 补 `width('100%')`。
- `pages/SearchPage.ets`：`gridColumns` 与主网格同断点；`dockContentInset` 替换。
- `pages/ProfilePage.ets`：`List.contentEndOffset(dockContentInset(ind))`。

## 4. 灰块回归：两级根因与最终修复（诚实记录）

1. 现象：加暗角后封面与标题之间出现灰带，星标页同时出现窄列（`round13_bug_fav.jpeg`、`round13_bug_drag.jpeg`）。
2. 一级误判：以为 `height('40%') + position('60%')` 子节点参与 Stack  sizing；改整高渐变后灰块仍在（`round13_mid_rec.jpeg`）。
3. 真根因：**内容自适应 Stack 中的百分比高度子节点按 `constraintSize maxHeight` 约束解析**。实测灰带 Stack 高 ≈467vp ≈ `windowHeightVp 938 × 0.5 = 469vp`，与封面自身比例无关；且解析结果随布局时机变化（同组件排行页无灰带、推荐页有）。
4. 最终修复：高度改由 Stack 自身 `aspectRatio(coverRatio())` 定死（`maxHeight` 仍封顶横屏），Image/占位/暗角一律 100% 填充，百分比不再参与父容器 sizing；行内等高仍由 `IllustGrid.rowRatio` 的 `coverRatioOverride` 保证。
5. 窄列根因：Scroll 内容 Column 自动宽度使 `width('100%')` 链失锚（搜索页因早有 `width('100%')` 而正常）；三页补齐。
6. 验证级别：最终修复（r13d）已 Clean 编译 0 error / 0 warning；**真机重装复核待补**——交付时手机正被用户操作（23:26 前台为他应用、23:31 前台为用户自行进入的看图页），已停止一切真机自动化，未强行安装/抢前台。r13c 曾于 23:30 Clean 重装成功（`install bundle successfully`），其截图暴露残留灰块从而定位真根因。

## 5. 四形态逐项自检

vp 换算：真机 hidumper 1276×2848px、phyWidth 70mm → ≈463dpi；模拟器参数取自 `Emulator.exe -list -details`。
注意 `windowHeightVp` 为状态栏下内容区高度（真机竖屏 ≈938vp）。

| 形态 | 窗口 vp | 列数 | 滑块居中 | 无透字重影 | 无裁切/灰块 | 单层避让 | 验证级别 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 手机竖屏 | 441×938 | 2（基准） | ✓ 94%+maxWidth560 | ✓ dockScrim | 最终修复待真机复核 | ✓ dockContentInset | 真机实测（r13b/r13c：`round13_phone_portrait/rank/snap`、`round13_mid_rec`） |
| 手机横屏 | ≈984×441 | 3（≥840 且高<500） | ✓ 宽屏 maxWidth560 居中 | ✓ 同材质 | ✓ clip+maxHeight+定高 | ✓ 折叠/旋转重读避让 | 代码级断点自检 |
| 折叠展开（Mate X7） | 707×773 | 3（600–840） | ✓ | ✓ | ✓ | ✓ foldStatusChange 重读 | 代码级断点自检 |
| 平板（MatePad Pro 13） | 1440×960 | 4（≥840 且高≥500） | ✓ | ✓ | ✓ | ✓ | 代码级断点自检 |

横屏/折叠/平板**未做真机或模拟器实测**：所有 DevEco 模拟器为 x86_64，而 `akinterop-annotation:1.2.0`
发布变体不含 `ohos_x64`（上游硬阻塞，版本被架构决策锁死），arm64 HAP 无法装入模拟器（安装错误 9568347）；
唯一 arm64 目标是用户真机。曾尝试给 ohos-bridge 加 ohosX64 目标，依赖解析失败后已完整回滚（`shared/` git 干净）。
用户配合旋转真机或提供折叠/平板真机后可补实测。

## 6. 图标包补充与融合

见 `docs/icon-sources.md` 第 6 节。结论：`小果冻的素材.zip` 仅含启动器分层素材（192×192 `#80E3E0` + 白 P + 同源 SVG），
与已确认启动图标同源同色且分辨率更低；**新增 0 / 替换 0 / 未覆盖项 0**（业务语义已由 20 个 `sys.symbol.*` 覆盖）；
`layered_image.json`、`app.json5`、`module.json5`、`COLOR_MODE_NOT_SET` 全部未动；包内文件未落盘进工程，无命名冲突。

## 7. 系统资源实际清单（本轮复核）

- `sys.color.*` 12 个：background / card_bg / component_normal / list_separator / emphasize /
  text_primary / text_secondary / text_tertiary / text_primary_contrary / warning / connected / alert。
- `sys.float.*` 5 个：corner_radius_level12 / 10 / 8 / 6 / 4。
- `sys.symbol.*` 20 个：house(_fill) / ranking(_fill) / magnifyingglass / heart(_fill) / person(_fill) /
  gearshape / download / eye_slash / slider_horizontal_2 / arrow_clockwise / xmark / play_fill /
  chevron_backward / chevron_forward / chevron_up / chevron_down。
- 必要硬编码（无对应系统资源）：`Theme.dockScrim` 中性防透字底、封面暗角渐变 `#00000000→#59000000`、
  角标半透明底（`#CCFF5C7A / #99000000 / #99B07CFF`）、状态栏/导航栏透明与反色内容色。

## 8. Clean Project 与产物

- r13c：Clean + Debug 0/0，23:30 真机 Clean 重装成功（核对发现残留灰块 → 触发 r13d 真根因修复）。
- r13d（最终）：Clean + Debug **0 error / 0 warning**（`artifacts/build_r13d_clean.log` / `build_r13d.log`）；
  真机重装待用户设备空闲后执行。
- 签名 HAP：`artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`，16,601,893 B，
  sha256 `bb30549e4b0413f1a380ac310e19c103be12fb05381e7a9b8308ade9d48e4fd3`；
  未签名 16,420,954 B / `48e3f710…`；第十二轮包归档 `…-20261221-2333.hap`；Downloads 副本已刷新。
- 截图：`round13_phone_portrait/rank/snap`（真机竖屏）、`round13_bug_fav/bug_drag`（回归证据）、
  `round13_mid_fav/mid_rec`（一级修复后仍残留灰块的证据）。
## 9. 第十三轮补充（23:35–23:43）：灰块真机消除 + 卡片边角/间距统一

- r13d 真机重装（23:35）实测：星标/排行封面与标题紧密衔接，灰块消除（`round13d_fav/rank/rec.jpeg`）；
  Dock 居中、防透字、单层避让保持。证实第 4 节真根因修复有效。
- 用户追加：推荐页卡片两侧边角与间距。改动（r13e）：
  - 封面 Stack 增 `.borderRadius(Radius.medium)`（官方 level8=16vp）+ 既有 `clip(true)`：
    Image/占位/暗角/角标统一被同一圆角矩形裁切，移除 Image 与占位各自的 borderRadius，消除侧角直角/裁切不一致。
  - `GRID_MARGIN 12→16`、`GRID_GAP 12→16`（单一常量，推荐/排行/星标/搜索共用）：消除外侧贴边与中缝过窄；
    搜索页 5 处硬编码 16vp 页边距改引 `GRID_MARGIN`，全仓页边距单源。
  - 占位灰块与已加载插画共用同一 Stack 的 `aspectRatio + maxHeight` 约束（均 100% 填充），同排比例由
    `IllustGrid.rowRatio` 统一，轮廓不再错位。
- r13e Clean + Debug 0 error / 0 warning（`build_r13e*.log`）；真机重装实测推荐页边距/中缝/圆角/无灰块
  （`round13e_rec0/rec1.jpeg`）。签名 HAP 16,601,782 B / `74873b94…`；r13d 包归档 `…-20261221-2343.hap`；
  Downloads 副本刷新。
- 看图页顶栏「1/1」红圈为用户手动标注，非 Bug，未改动。
- 折叠屏模拟器实测与横屏实测：见 `docs/x64-unlock-handover.md`（用户已批准解锁工具链升级）。
