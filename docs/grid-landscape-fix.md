# 第十一轮：卡片网格统一 + 横屏/宽屏断点适配

- 日期：2026-12-21
- 范围：仅「星标 / 排行 / 推荐」卡片网格与悬浮 Dock 的宽屏约束，未改动其他模块

## 1. 统一网格度量

- 新增 `components/Glass.ets` 导出：`GRID_MARGIN = 12`（页面左右边距）、`GRID_GAP = 12`（行/列间距）。
- `IllustGrid` 行 `Column({ space })` 与列 `Row({ space })` 统一使用 `GRID_GAP`（原 8）。
- 三个页面（`RecommendPage` / `RankingPage` / `FavoritesPage`）的标题行、副标题、筛选 chip 行与网格容器左右 padding 统一为 `GRID_MARGIN`（原 16），网格与页面边缘、卡片之间间距一致。
- 卡片图文内边距统一为 `{ left: 10, right: 10, top: 6, bottom: 8 }`（原 8/8/6/8）。
- 三个页面的网格 `Scroll` 补 `.align(Alignment.Top)`：内容不足一屏时顶部对齐，消除星标页内容垂直居中的大片空白。

## 2. 行内等高与防裁切

- `IllustGrid.rowRatio(row)`：行内取各作品封面比例的最小值（最高者）并收敛到 `0.66–1.45`，作为该行统一 `coverRatioOverride` 传入 `IllustCard`；同行封面等高、标题/作者/收藏数基线对齐，消除行间高度失衡与卡片下方空洞。
- `IllustCard` 封面 `Stack` 增加 `.constraintSize({ maxHeight: windowHeightVp * 0.5 })`（`windowHeightVp` 来自 `AppStorage`，由 `Index` 根容器 `onAreaChange` 写入）：横屏/矮视口下封面高度封顶，标题文字不再被挤出视口（裁切）。

## 3. 横屏/宽屏断点

- `Index` 根内容 `Stack` 的 `onAreaChange` 写入 `AppStorage('windowWidthVp' / 'windowHeightVp')`（vp）。
- `gridColumns(base)`：`width >= 0` 时 `max(base, min(6, floor(width / 240)))`；竖屏（≈365vp）保持用户设置列数，横屏（≈800vp）自动 ≥3 列，卡片不再被拉成超宽条。
- Dock：外层 `Stack` 在 `width('94%')` 基础上增加 `.constraintSize({ maxWidth: 560 })`；父容器 `Stack({ alignContent: Alignment.Bottom })` 水平居中，横屏下 Dock 保持居中紧凑不变形。
- 底部避让维持单一来源：列表 `contentEndOffset/padding bottom = 80 + bottomIndicatorHeight`，Dock `margin.bottom = max(bottomIndicatorHeight - 8, 12)`，未叠加。
- 排行顶部筛选 chip 行保持横向 `Scroll + edgeEffect(Spring)`，横屏下随 `GRID_MARGIN` 收窄边距，高度不变（不挤占卡片区域）。

## 4. 保持的规范

- 官方资源不变：`sys.color.*` / `sys.float.corner_radius_level*` / `sys.symbol.*`（清单见 `docs/final-wrapup.md` §1）；保留遮罩渐变、角标半透明底、`statusBarContentColor` 硬编码；`COLOR_MODE_NOT_SET`、全屏沉浸、`TYPE_NAVIGATION_INDICATOR` 避让、Grouped List、毛玻璃 Dock 与滑块居中逻辑（内层 Stack `onAreaChange` + clamp）均未改动。

## 5. 构建与验证

- `hvigorw assembleHap -p buildMode=debug` → `BUILD SUCCESSFUL`，0 error / 0 warning。
- 模拟器（Pura 90）实测竖屏：星标页顶部对齐、两卡等高、文字基线一致（`round11_favorites_grid.jpeg`）；排行页两行卡片封面等高、间距统一、标题无裁切（`round11_ranking_grid.jpeg`）。
- 横屏未上机验证：模拟器 `hdc uitest` 无旋转注入命令（`uiInput help` 仅 click/swipe/keyEvent 等），横屏断点为代码级适配（`windowWidthVp` 驱动列数与封面封顶、Dock maxWidth 居中）。
- 产物：`artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,577,643 B，sha256 `3a2a19f7…a3ed`），旧包归档为 `…-20261221-2247.hap`；同包已复制到 `C:\Users\muzi\Downloads\Pexiov-1.6.119-harmony-arm64-debug-signed.hap`。

## 6. 改动文件清单

- `harmony/entry/src/main/ets/components/Glass.ets`（GRID_MARGIN/GRID_GAP/gridColumns、IllustCard coverRatioOverride + 封面 maxHeight + 文本内边距、IllustGrid 行比例与间距）
- `harmony/entry/src/main/ets/pages/RecommendPage.ets`、`RankingPage.ets`、`FavoritesPage.ets`（边距统一、`gridColumns`、Scroll 顶部对齐）
- `harmony/entry/src/main/ets/pages/Index.ets`（根容器 onAreaChange 写窗口尺寸、Dock maxWidth 560 居中）
- 文档：本文件、`CHANGELOG_AGENT.md`、`AGENT_HANDOFF.md`
