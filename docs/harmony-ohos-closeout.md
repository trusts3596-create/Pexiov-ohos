# Pexiov-ohos 双参考分工收口（2026-12-27 · 第六十三轮）

> 统一口径：**壳层/窗口/安全区/转场借鉴 `dev4harmony/PiliNara`（ohos 分支）；业务与全媒体契约对齐 `Rinrroy/Pexiov` Android 上游（只读契约，不搬 View/Compose 布局层级）**。
> 禁区：不改 `shared/` Kotlin FFI 与 `akinterop` KSP；不提交截图/录屏/临时测试产物；不用模糊/遮罩/硬编码色值掩盖问题；保持竖屏单轨、单一 `Stack` 根容器、默认跟随系统 `COLOR_MODE_NOT_SET`。

## 1. 本轮保留改动

### 壳层 / 状态栏 / 转场（对齐 PiliNara 思路）
- `common/WindowSafeArea.ets`：统一顶部安全区契约 `topInsetVp`（读取 `TYPE_SYSTEM.topRect` 换算 vp，失败/为 0 兜底 `48vp`），`EntryAbility.onWindowStageCreate` 在 `loadContent` 前发布，`avoidAreaChange` 更新。
- `EntryAbility.ets` / `Index.ets`：全屏沉浸（`setWindowLayoutFullScreen(true)`）、系统栏透明（`statusBarColor/navigationBarColor = #00000000`）、按主题同步前景反色；不再用 `setWindowBackgroundColor` 同色硬盖状态栏。
- 页面/顶栏容器延伸到状态栏后方，顶栏内容槽位只读 `topInsetVp` 避让：`GlassHeader.insetTop`（Recommend/Ranking）、`SearchPage` 标题/编辑态搜索行、`ProfilePage` 标题行；`NavDestination` 保留顶部安全区 padding。
- 转场：`NavDestination.systemTransition(DEFAULT)` 全屏容器整体转场；`routes.length > 0` 时隐藏一级页壳层（含 Dock），并在 `onShown/onHidden` 用真实 `NavPathStack` 校正 `routes` 镜像，消除旧页胶囊/Dock 侧边残影与回退空白。
- 主题：`ThemeModeController` 同步 emit 先应用系统栏/窗口再刷新 UI；`AppState` 切态先落定 `Theme.setLight/setColorMode`；默认 `system` → `COLOR_MODE_NOT_SET`。

### For you / Ranking / Search 刷新契约
- 新增 `services/FeedQuery.ets`：`QuerySpec` 全字段进入 `cacheKey`；`in-flight` 仅按完整 `cacheKey` 合并；每请求独立取消令牌；`latestSeq` 校验仅当前 seq 允许写回；显式四态 `loading/success/empty/error` 与重试；`FEED_QUERY` 结构化日志。
- Ranking 顶栏 40×40 刷新槽位对齐 For you 并绑定统一刷新入口；`IllustGrid.items` 改 `@Prop` 保证列表写回刷新；Ranking 切周期/刷新进入 loading 并清旧列表，翻页成功后才提交页码。

### 搜索与详情全媒体（对齐 Pexiov Android 契约）
- 画师头像：原始接口字段为 `profile_image_urls.medium`（共享旧解析按 `px_170x170` 取空）；ArkTS `PixivService` 保留原请求并解析原始响应补齐 `medium/large/px_170x170/px_128x128/px_50x50`。
- 小说封面：原始 `body.novel.data[].url` 补齐（兼容 `coverUrl/cover/image` 候选）。
- `ImageLoader.trim(protectKey)`：修复已 pin 条目超 90 时把刚解码未 pin 的新 PixelMap 立即 `release()` 导致详情主图/新卡片白图；`SearchPage` 的 `UserRow / NovelRow / TagTile` 补 `peek + pin/unpin + active` 保护（对齐 Android Coil 引用保护）。
- 请求头/缓存键/重试保持统一：`Referer: https://www.pixiv.net/`、完整 URL 作为 key、`MediaNetClient` 通道与 GET 短暂失败退避重试一次。

## 2. 真机复测（2026-12-27，LMR-AL00 `7FE0226305002039`）

- **已编译**：`hvigorw assembleHap` debug `BUILD SUCCESSFUL`（0 ERROR）；`libkn.so` 保持 `13,581,360 B`（2026-12-22），未改 `shared/` / KSP。
- **浅色实测**：
  - 一级页顶栏边界：For you `推荐` `[47,192][190,276]`；Ranking `排行` `[47,192][190,276]`、刷新槽 `[1110,174][1229,293]`；Search `搜索` `[47,174][226,279]`、搜索框 `[47,325][1229,456]`；Profile `我的` `[47,175][1110,280]`、主题槽 `[1110,168][1229,287]`，均在状态栏 `[0,133]` 下方零重叠。
  - 状态栏边缘 `row0/row132/col0` 全宽 `(242,243,245)`，无白边；For you 滚动后标题保持 `y=192`、状态栏区域无割裂/叠字。
  - 详情 `TitleBar [0,133][1276,300]`、标题 `[190,181][428,251]`；主图 `IMG_LOAD loading→success`（bytes 662783）正常渲染，非白图。
- **暗色实测**：
  - For you 滚动后 `推荐` `[47,192][190,276]`，状态栏边缘 `(0,0,0)`；Ranking `排行` `[47,192][190,276]`、`日排行` `[237,200][407,268]`、刷新槽 `[1110,174][1229,293]`，状态栏边缘 `(0,0,0)`，无白边/叠字。
  - 设备主题已恢复 `infra.theme.mode=system`。
- **转场**：壳层隐藏方案下浅色中帧左侧仅统一底色、右侧详情，竖向分界贯穿状态栏，无旧页/Dock 残影；转场模糊仅来自原生 `NavDestination.systemTransition(DEFAULT)`，无自定义 blur/mask。

## 3. 已知遗留（非阻塞，如实记录，不编造 PASS）

1. **状态栏“真透明”沉浸式形态暂缓**：当前已移除窗口底色同色硬盖并让页面/顶栏容器背景延伸至状态栏后方、顶栏内容槽位按契约避让；但“内容在状态栏后方滚动穿透/完整真透明沉浸”体验未作为本轮验收项，**暂缓至后续沉浸式/看图页迭代，本轮不再回改壳层**。
2. **搜索页全媒体/暗色截图待补齐**：搜索作品/画师/小说与详情主图已在真机加载并核对日志，但最终页面级安全区重构后的完整暗色搜索全媒体截图、转场中帧录屏尚未补齐入库（按红线截图不入 Git）。
3. 页面级安全区重构后，转场中帧仅验证了壳层隐藏/分界行为，最终版视频级 00:03/00:06 逐帧录屏待补。

## 4. 清理记录
- 删除临时草稿：`docs/codex-test-handoff-r49.md`、`docs/handoff-round-2026-12-22.md`、`docs/handoff-2026-12-27-round61.md`、`docs/round-readout.md`、`docs/material-probe.md`；统一收敛到本文件与 `CHANGELOG_AGENT.md` / `AGENT_HANDOFF.md`。
