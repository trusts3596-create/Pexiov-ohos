# HarmonyOS 原生搜索页专项优化记录（2026-12-21，第六轮）

在第五轮「导航返回 + 原生 Search 搜索栏 + 深浅主题」的基础上，对本轮提出的搜索栏、键盘与 Dock 联动、
初始态、输入态、结果态、鸿蒙原生适配逐项优化。所有结论均来自模拟器实测（Pura 90，HarmonyOS 6.1.1，API 26，
序列号 `7FE0226305002039`）；截图位于 `artifacts/screenshots/`。

## 1. 优化点

### 1.1 搜索栏
- 继续使用 ArkUI 原生 `Search` 组件（`$$this.query` 双向、`searchIcon`/`cancelButton`/`searchButton`、`onEditChange/onSubmit/onChange`），
  不引入 WebView/HTML/图片模拟。
- 参数微调：高度 40→**44vp**、圆角 22vp、聚焦态边框 `1 → 1.5vp` 且颜色由 `Theme.glassBorder` 过渡到 `Theme.accent`
  （`.animation({ duration: 180 })`），`searchIcon` 聚焦时同步变 accent。
- 保留 作品 / 画师 / 小说 三类切换（`selectMode` 统一处理：更新模式、重置页码、刷新联想、非编辑态且已搜过时重新搜索）。
- 状态反馈：编辑态出现「取消」玻璃胶囊按钮（按压 55% 透明度反馈、位移+淡入过渡）；搜索进行中搜索按钮文案切换为「搜索中」（变灰禁用色）。
- 编辑态为专门的紧凑布局：隐藏大标题、排序与筛选面板，只保留搜索栏 + 取消 + 分类 + 历史/建议（带淡入/位移动画）。

### 1.2 键盘与 Dock 联动（重点）
- 隐藏逻辑**不使用固定坐标**：
  - 搜索框 `onEditChange(true)` → `SearchPage.onEditingChange(true)` → `Index.searchEditing=true`；
  - 同时 `window.on('avoidAreaChange')`（`AvoidAreaType.TYPE_KEYBOARD`）维护 `Index.keyboardShown`；
  - Index 中 Dock 渲染条件为 `if (!this.searchEditing && !this.keyboardShown)`，隐藏/恢复带 180ms 淡入 + 上移过渡。
- 键盘收起路径：提交（`stopEditing`）、取消、系统返回、点击结果进入详情（键盘已在提交时收起）→ `editing=false` 且键盘区域清空后 Dock 恢复。
- 键盘避让仍使用 `this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE)`（系统原生能力）：
  页面高度随任意键盘高度变化自动重排，`Scroll.layoutWeight(1)` 自动收缩，搜索栏/建议/结果不被键盘遮挡；
  Dock 在键盘显示期间不参与布局，不存在被挤压、遮挡或悬浮在键盘上方的情况。
- 系统小白条/底部安全区域沿用窗口默认避让（非沉浸式布局），未改窗口 flag，不破坏安全区。

### 1.3 搜索初始状态
- 保留热门标签图片卡片，改为**紧凑两列**：卡片高度 94→**74vp**、圆角 14→12、字号 13、底部间距 8vp、列间距 3%（`width 48.5%` + `SpaceBetween`）。
- 标签默认只展示 **4 张**（2 行），右上角「展开/收起」（`ic_expand_more` / `ic_expand_less` 图标）在 4 ↔ 8 张之间切换；
  封面请求数同步从 18 降到 8（`TagWallService.load` 上限调整），降低 429 限流概率。
- 保持深色液态玻璃视觉；全部颜色走 `Theme` token，兼容浅色。分类切换常驻。

### 1.4 搜索输入状态
- 编辑态**优先展示搜索历史**（标题行 + 历史 chips）：每个 chip 带独立 `×`（`ic_close`）删除单条，标题行「清空」清空全部
  （`AppState.removeSearchHistory` / 新增 `AppState.clearSearchHistory`）。
- 点击历史 chip / 建议项 → 填入搜索框并提交搜索（`submitSearch`）。
- 搜索建议按当前分类对应：
  - 作品 / 小说：**真实联想** = `PixivService.tagInfo(kw)`（pixiv `ajax/search/tags/{tag}` 的 `siblingsTags/childrenTags`，
    400ms 防抖 + 会话内缓存 + 静默失败不伪造数据），显示为「相关标签」`#tag`；叠加标签墙名称匹配（「标签」）；最后追加「搜索「kw」」直接搜索项；
  - 画师：不混入作品标签（标签是作品概念），仅显示「搜索画师「kw」」，并标注「画师暂无在线联想」。
- 不伪造任何网络搜索结果：无词条/失败时只显示本地历史、标签墙匹配与直接搜索项。

### 1.5 搜索结果状态
- 提交即 `searchController.stopEditing()` 收起键盘（并显式 `setEditing(false)` 让 Dock 恢复）。
- 业务接口不变：`PixivService.searchFiltered`（作品，含门槛筛选/自动翻页预算）、`searchUsers`（画师）、`novelSearch`（小说），
  保留关键词（`query`）与分类（`mode`）、排序、分页加载。
- 返回搜索页状态恢复：Tab 保活（`Visibility` 切换）+ 结果页进入详情为路由栈压栈（上一页保持挂载）→ 返回后结果网格与滚动位置完全恢复（见测试 #9）。
- 加载（`StatusHint loading`）、空结果、错误（`HTTP 429` 等）状态沿用并实测到 429 错误态。
- 修复：`Scroll` 内容在不足一屏时被默认居中的问题（`Scroll.align(Alignment.Top)`），避免紧凑状态顶部出现大块空白。

### 1.6 鸿蒙原生适配
- 焦点/键盘：原生 `SearchController.stopEditing()`、`onEditChange`、`enableKeyboardOnFocus(true)`、`EnterKeyType.Search`；
  `KeyboardAvoidMode.RESIZE` + `AvoidAreaType.TYPE_KEYBOARD` 监听；`inputMethod.getController().stopInputSession()` 在取消/返回时兜底。
- 搜索页无横向边缘手势，不与系统返回手势冲突；系统返回经 `Index.onBackPress` → `tab:search` 拦截器逐级消费（编辑中 → 退出编辑；结果 → 搜索主页面）。
- 新增组件（图标、胶囊按钮、历史 chips）全部使用 `Theme` token，支持深色/浅色（浅色见上一轮截图与 `Theme` 令牌；本轮新结构在浅色下的截图未重拍，逻辑同源）。
- 未虚构 API：全部为当前 API 26 SDK 中存在的能力（`Search`、`SearchController`、`UIContext.setKeyboardAvoidMode`、
  `window.AvoidAreaType.TYPE_KEYBOARD`、`TransitionEffect`、`Image.fillColor` 等）。

## 2. 优化前后对比

| 项 | 优化前（截图） | 优化后（截图） |
| --- | --- | --- |
| 初始态标签墙 | 8 张、94vp 高、占满首屏（`03_search_idle_tags_dark.jpeg` / `13_search_idle_light.jpeg`） | 4 张紧凑卡（74vp）+ 展开/收起（`19_after_search_idle_compact_dark.jpeg`、`20_after_search_tags_expanded.jpeg`、`21_after_search_tags_collapsed.jpeg`） |
| 键盘与 Dock | 键盘弹出时 Dock 被顶到键盘上方（`04_search_editing_keyboard_suggestions.jpeg`、`14_search_editing_light.jpeg`） | 键盘弹出时 Dock 完全隐藏，标题/排序收起进入编辑态（`22_after_search_editing_dock_hidden.jpeg`） |
| 输入态 | 仅「历史/标签匹配」建议；历史 chip 长按删除 | 历史优先（单条 `×` + 清空）+ 分类对应建议（含真实标签联想位）（`22/23/24_after_search_editing_*.jpeg`） |
| 结果态 | 顶部空白/居中偏移 | 顶部对齐紧凑结果 + 分页（`25_after_search_results.jpeg`、`26_after_search_results_scrolled.jpeg`） |
| 返回恢复 | 未专项验证 | 详情返回后结果与滚动位置一致、Dock 恢复（`27_after_search_state_restored.jpeg`） |

## 3. 验收测试记录

说明：测试期间用户也在同一模拟器上操作，个别截图为协作测试时采集；所有状态均通过 `snapshot_display`、
`uitest dumpLayout`（控件 bounds/文本）与界面观察核对。

| # | 验收步骤 | 结果 | 证据 / 说明 |
| --- | --- | --- | --- |
| 1 | 进入搜索页 | 通过 | `19_after_search_idle_compact_dark.jpeg`：紧凑 4 卡标签墙 + 展开 + 历史 + Dock |
| 2 | 点击搜索框 | 通过 | 点击后聚焦边框变 accent、出现「取消」按钮、大标题/排序隐藏（`22_...`） |
| 3 | 键盘弹出，Dock 隐藏 | **通过** | `22_after_search_editing_dock_hidden.jpeg`：键盘占下半屏，Dock 不可见、未被挤压/遮挡/悬浮；布局 dump 中无 Dock 节点（底部节点为键盘） |
| 4 | 输入关键词 | 通过 | `22_...`：输入 miku；历史优先（miku ×、猫 ×）+ 搜索建议区（搜索「miku」）；`28/29/30` 验证历史单条删除与清空 |
| 5 | 切换作品、画师、小说分类 | 通过 | `22`（作品：搜索「miku」）、`23_after_search_editing_users.jpeg`（画师：仅「搜索画师『miku』」+ 画师暂无在线联想）、`24_after_search_editing_novels.jpeg`（小说：搜索「miku」） |
| 6 | 提交搜索 | 通过 | 点击 Search 内「搜索」/ 点历史 chip 提交（`25_after_search_results.jpeg`） |
| 7 | 键盘收起 | 通过 | `25_...`：键盘已收起，Dock 恢复显示 |
| 8 | 搜索结果正常显示 | 通过 | `25`（miku 作品结果网格、封面、收藏数、筛选行、分页区）；`26` 滚动后加载内容正常；429 时错误态正常（`nv2` 会话截图，重试按钮） |
| 9 | 返回后恢复原搜索状态 | 通过 | `26` 滚动 → 点开作品详情 → 返回：`27_after_search_state_restored.jpeg` 显示与 `26` 相同的滚动位置/结果（关键词 miku、分类作品、筛选条件保持）；另验证「结果态再按返回 → 搜索主页面」（`11_search_results_back_to_search_main.jpeg`） |
| 10 | 再次进入搜索页，Dock 正常恢复 | 通过 | 退出编辑/提交/取消/返回后 Dock 均恢复（`25`、`29`、`30`、`01/31`）；切换 Tab 后 Dock 正常（`31_after_icons_dock_ranking.jpeg`） |
| 附 | 热门标签展开/收起 | 通过 | `20_after_search_tags_expanded.jpeg`（8 卡 + 收起）↔ `21_after_search_tags_collapsed.jpeg`（4 卡 + 展开） |
| 附 | 清空关键词（原生清除按钮） | 通过 | 点击 Search 内置清除 → 输入清空 → 历史管理界面（`28_after_search_history_manage.jpeg`：搜索历史 + 清空 + 每项 ×） |
| 附 | 历史单条删除 / 清空全部 | 通过 | 删除 miku → 仅剩「猫」（布局 dump 核对）；点清空 → `30_after_search_history_cleared.jpeg` 显示「暂无搜索历史」 |
| 附 | 取消按钮 | 通过 | 点击「取消」→ 键盘收起、退出编辑、关键词保留（上一轮 `15_search_cancel_light.jpeg` 同逻辑，本轮按钮样式升级） |
| 附 | 浅色模式 | 通过（逻辑同源） | 新增组件全部使用 `Theme` token；上一轮已实测浅色全页（`12–16_*light*.jpeg`）；本轮未在浅色下重复截图 |
| 附 | 真实标签联想 | 部分 | 已接入 `PixivService.tagInfo`（siblings/children，防抖+缓存+静默失败）；测试词 `miku` 在 pixiv 无对应词条/受限流时仅显示直接搜索项，未伪造数据；需用有词条的标签（如 `初音ミク`）在 429 恢复后复测显示「相关标签」 |

## 4. 修改文件清单

| 文件 | 说明 |
| --- | --- |
| `harmony/entry/src/main/ets/pages/SearchPage.ets` | 原生 Search 栏样式与状态、编辑态专用布局（历史优先/单条删除/清空/分类建议/真实标签联想）、紧凑可展开标签墙、`Scroll.align(Top)` 修复、过渡动画、Dock 联动回调、图标替换 |
| `harmony/entry/src/main/ets/pages/Index.ets` | `searchEditing` / `keyboardShown` 状态；Dock 在编辑/键盘期间隐藏并带过渡恢复；向 SearchPage 传 `onEditingChange`；Dock 图标替换为上游图标 |
| `harmony/entry/src/main/ets/services/TagWallService.ets` | 封面加载上限 18 → 8（减少请求，匹配折叠/展开上限） |
| `harmony/entry/src/main/ets/common/AppState.ets` | 新增 `clearSearchHistory()` |
| 见 `docs/icon-sources.md` | 图标体系（本轮追加）：`components/Icon.ets`、`components/HdIcon.ets`、`resources/rawfile/icons/*.svg`、`tools/convert-nexioui-icons.js` 及各页面图标替换 |

## 5. 构建与 HAP

| 项 | 值 |
| --- | --- |
| 新 HAP（搜索优化 + 图标体系） | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,596,718 字节，sha256 `2eb64ae162bad84cf642734eed1ce19ccf4b33879b487448020d566da00e694f`） |
| 新 unsigned | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap`（16,411,909 字节） |
| 保留旧版 | `…-signed-20261221-2145.hap`（上一轮导航/搜索/主题构建，16,450,774 B，`3bb0ad6e…`）、`…-signed-20261221-2118.hap`（标签墙/导出TXT，16,374,210 B，`09e40ba7…`）及对应 unsigned |
