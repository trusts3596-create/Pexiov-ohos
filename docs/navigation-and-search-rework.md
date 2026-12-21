# 导航返回逻辑与搜索体验改造记录（2026-12-21）

本文件记录 Pexiov HarmonyOS 的「原生返回逻辑专项修复」与「原生搜索体验改造」两项改动的实现方式、
代码文件清单、构建产物与逐项验收测试结果。所有测试均在 Pura 90 模拟器（HarmonyOS 6.1.1，API 26，
序列号 `7FE0226305002039`）上使用真实签名 HAP 实测，截图位于 `artifacts/screenshots/`。

---

## 1. 返回逻辑设计

### 1.1 系统返回入口

- 应用只有唯一的 `@Entry` 页面 `pages/Index.ets`（`windowStage.loadContent('pages/Index')`）。
- 系统返回（返回键与系统返回手势走同一条分发链）由 `Index.onBackPress(): boolean` 接管：
  返回 `true` 表示页面已消费该次返回，返回 `false` 交由系统默认处理（targetSdk 21 ≥ 12，系统将任务移到后台，
  不会销毁应用、不会回到空白页或重建首页）。

### 1.2 返回优先级（`Index.onBackPress` 实现顺序）

| 优先级 | 规则 | 实现 |
| --- | --- | --- |
| 1 | 关闭最上层弹窗 / 菜单 / 浮层 | `NavManager.closeTopOverlay()`：页面打开自定义浮层时 `registerOverlay(id, closer)`，返回时关闭栈顶并调用 closer（如详情页「收藏设置」）；系统 `AlertDialog` / `ActionSheet` 由系统自身处理 |
| 2 | 软键盘显示 → 先收起键盘 | `Index` 启动时监听 `window.on('avoidAreaChange')` 的 `TYPE_KEYBOARD` 高度，维护 `NavManager.keyboardVisible`；返回时调用 `inputMethod.getController().stopInputSession()` 并消费本次返回 |
| 3 | 搜索框编辑中 → 退出编辑 | 搜索页注册 `NavManager.setInterceptor('tab:search', handler)`：`editing=true` 时执行 `searchController.stopEditing()` + `editing=false` 并消费；键盘分支同时调用该拦截器保持状态一致 |
| 4 | 搜索子页面（结果视图）→ 返回搜索主页面 | 同一个 `tab:search` 拦截器：`searched=true` 时置 `searched=false`（保留关键词），回到热门标签 / 历史主页面 |
| 5 | 二级页面（详情 / 看图 / 画师 / 小说阅读 / 设置 / 登录 / 下载 / 隐藏媒体）→ 返回进入前的页面 | 路由栈 `Index.routes` 弹栈顶部；隐藏媒体内部子页（媒体源 / 播放器）通过 `HiddenMediaHome.onBackHandler` 先回到隐藏媒体首页，再弹栈 |
| 6 | 一级页面（五个 Dock Tab）→ 按实际导航历史返回 | `Index.tabHistory` 记录 Tab 访问历史（切 Tab 时压入旧 Tab，去重，上限 8），返回时弹回上一个访问过的 Tab |
| 7 | 应用根页面 → 交给系统 | 无所消费时 `return false`，系统把任务移到后台（实测回到桌面、进程存活、再次进入恢复原页面） |

### 1.3 导航模型（`Index.ets` + `common/NavManager.ets`）

- **统一管理器** `NavManager`：浮层栈（`registerOverlay / unregisterOverlay / unregisterOverlayIf / closeTopOverlay`）、
  页面返回拦截器（`setInterceptor / removeInterceptorIf / runInterceptor`，按 scope 注册）、键盘可见状态
  （`setKeyboardVisible / isKeyboardVisible / hideKeyboard`）、路由身份 `routeIdentity(route)`。
- **页面栈**：`routes: Route[]` 以 `Stack` + `ForEach` 渲染，**所有已入栈页面保持挂载**，仅栈顶 `Visibility.Visible`，
  其余 `Visibility.Hidden`（不销毁、不丢状态、不接收点击）。
- **防重复入栈**：`open(route)` 比较 `routeIdentity(top)` 与目标身份（detail/illust id、actor/userId、novel/id 等），相同则忽略。
- **页面保活**：五个 Dock Tab 页面采用「懒加载 + 常驻」策略（`visitedTabs`），首次访问时挂载，之后仅切换 `Visibility`；
  进入详情或切换 Tab 再返回时，列表组件不重建，**列表内容与滚动位置保留**；`RecommendPage / FavoritesPage / ProfilePage`
  通过 `@Prop @Watch('onActiveTick') activeTick` 在重新可见时做轻量刷新（登录后推荐刷新、收藏/历史计数刷新）。
- **隐藏媒体**（独立 HAR）：`HiddenMediaHome` 新增 `onBackHandler` 回调注册内部返回处理器（播放器/媒体源 → 首页）。
- **Dock 手势**：底栏仅响应点击，不注册横向滑动手势，不与系统边缘返回手势冲突。
- **主题重挂载**：主题切换通过 `AppStorage('themeTick')` 触发 `Index.build` 内的 `ForEach([themeTick])` 重建整棵 UI；
  旧实例销毁时使用 `removeInterceptorIf` / `unregisterOverlayIf` 按处理器身份注销，避免误删新实例的注册。

---

## 2. 搜索体验改造（`SearchPage.ets`）

- 搜索框改用 **HarmonyOS 原生 `Search` 组件**（不使用 WebView / HTML / 静态图）：
  - `Search({ value: $$this.query, placeholder, controller: searchController })`，圆角 21vp、玻璃背景 `Theme.glass`、
    边框随 `editing` 高亮为 `Theme.accent`；内置 `searchIcon`、`cancelButton(INPUT)` 清除按钮、`searchButton('搜索')`。
  - `enterKeyType(EnterKeyType.Search)`、`enableKeyboardOnFocus(true)`、`onChange / onEditChange / onSubmit`。
- 交互状态机：
  - 点击搜索框 → `onEditChange(true)` → 显示「取消」文字按钮（淡入过渡）与实时建议面板；
  - 输入中 → 实时建议（本地搜索历史匹配 + 热门标签墙名称匹配，带「历史 / 标签」标签），无匹配时提示按回车/点搜索；
  - 清空 → 原生清除按钮（`cancelButton`）清空关键词并回到主页面内容；
  - 提交 → `onSubmit` / 搜索按钮 / 回车键 → `submitSearch()`：`stopEditing()` 收起键盘、记录历史、`doSearch(true)`；
  - 取消 → `cancelEditing()`：`stopEditing()` + `hideKeyboard()` + 退出编辑；
  - 返回 → 由 `tab:search` 拦截器按「编辑中 → 退出编辑」「结果页 → 搜索主页面」逐级消费。
- 动画：`idleArea`（淡入 180ms）、`suggestionArea`（淡入 + 上移 8vp，160ms）、结果区（淡入 + 上移 12vp，200ms）、
  「取消」按钮（淡入 150ms），均由 `TransitionEffect … .animation({ duration, curve: Curve.EaseOut })` 驱动；
  提交搜索后 `stopEditing()` 收起键盘，避免动画干扰输入。
- 键盘与安全区域：`Index.aboutToAppear` 调用 `this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE)`；
  页面高度随键盘收缩，结果列表 `Scroll.layoutWeight(1)` 不被键盘遮挡，Dock 上移到键盘之上；布局全部使用
  `width('100%') / layoutWeight / 百分比`，适配不同宽度；系统状态栏/导航条区域沿用窗口默认避让。
- 业务逻辑未改动：`PixivService.searchFiltered / searchUsers / novelSearch`、搜索历史、门槛筛选、标签墙、人物/小说行等保持原样。

---

## 3. 主题（深色 / 浅色 / 跟随系统）

- `components/Glass.ets` 的 `Theme` 由静态常量改为成对配色的 getter（`Theme.setLight(bool)` 切换），新增 token：
  `dock / dockActive / scrim / panel / placeholder / readerBg`；`AppState.applyTheme()` 解析
  `dark / light / system`（system 读 `UIAbilityContext.config.colorMode`），并递增 `AppStorage('themeTick')`。
- 设置页「外观 → 主题」行可点击循环：深色 → 浅色 → 跟随系统；`EntryAbility.onConfigurationUpdate` 在跟随系统时重新解析。
- 主题切换后整棵 UI 重建（`ForEach([themeTick])`），所有页面读取新调色板；已实测设置页/搜索页/我的/编辑态/弹出键盘
  在深色与浅色下均正常。

---

## 4. 修改文件清单

### 4.1 导航 / 返回

| 文件 | 说明 |
| --- | --- |
| `harmony/entry/src/main/ets/common/NavManager.ets`（新增） | 统一导航/返回协调器：浮层栈、页面拦截器、键盘状态、`routeIdentity` |
| `harmony/entry/src/main/ets/pages/Index.ets`（重写） | `onBackPress` 返回优先级、路由栈保活 `ForEach` + `Visibility`、Tab 懒加载保活与 Tab 历史、键盘避让/监听、`open` 去重、`activeTick`、主题重挂载 |
| `harmony/entry/src/main/ets/pages/DetailPage.ets` | 「收藏设置」浮层注册到 `NavManager`（返回优先关闭）、`Theme.scrim/panel`、卸载时按身份注销 |
| `harmony/entry/src/main/ets/pages/RecommendPage.ets` | `@Prop @Watch('onActiveTick') activeTick` 可见时刷新（登录后） |
| `harmony/entry/src/main/ets/pages/FavoritesPage.ets` | `activeTick` 可见时刷新本地星标 |
| `harmony/entry/src/main/ets/pages/ProfilePage.ets` | `activeTick` 可见时刷新账号/历史/隐藏入口状态 |
| `harmony/features/hidden-media/src/main/ets/pages/HiddenMediaHome.ets` | 新增 `onBackHandler` 回调，内部模式（sources/player）→ home |
| `harmony/entry/src/main/ets/pages/NovelReaderPage.ets` | 阅读背景改用 `Theme.readerBg`（浅色适配） |

### 4.2 搜索 / 主题

| 文件 | 说明 |
| --- | --- |
| `harmony/entry/src/main/ets/pages/SearchPage.ets` | 原生 `Search` 搜索栏、编辑/取消/提交/清除、实时建议、ArkUI 过渡动画、`tab:search` 返回拦截器、浅色适配 |
| `harmony/entry/src/main/ets/components/Glass.ets` | `Theme` 双色令牌 + 新增结构性 token；作品卡占位色 |
| `harmony/entry/src/main/ets/common/AppState.ets` | 主题解析/应用/循环、`refreshSystemTheme`、`themeLabel` |
| `harmony/entry/src/main/ets/pages/SettingsPage.ets` | 「主题」行点击循环 深色/浅色/跟随系统 |
| `harmony/entry/src/main/ets/entryability/EntryAbility.ets` | `onConfigurationUpdate` → 跟随系统时重解析主题 |

（此前一轮已合入的 `NavManager` 依赖文件：`common/Router.ets` 未改动。）

---

## 5. 验收测试记录

说明：测试期间用户也在同一模拟器上手动操作，部分场景由「用户操作 + 自动化返回键」共同完成；
每项均给出截图（`artifacts/screenshots/`）或 `hilog`（临时 `PexiovNav` 调试日志，交付构建已移除）作为证据。

### 5.1 导航 / 返回

| # | 场景 | 结果 | 证据 |
| --- | --- | --- | --- |
| 1 | 五个底部 Dock 页面切换 | **通过** | `02_tab_profile.jpeg`（我的）；`03_search_idle_tags_dark.jpeg`（搜索）；切换后各页状态保留 |
| 2 | 推荐页进入作品详情再返回 | **通过** | 21:30 日志 `pop route detail` → `o3_state` 截图显示返回后仍为原推荐列表（同一批卡片、未重新加载、位置保持）；`08_viewer_back_to_detail.jpeg`（看图→详情） |
| 3 | 搜索页进入作品详情再返回 | **通过** | 21:33 日志：`routes=2 → pop route viewer`、`routes=1 → pop route detail`（用户从搜索“miku”结果进入详情/看图后逐级返回）；返回后结果页保留 |
| 4 | 搜索输入时返回 / 搜索子页面返回搜索主页面 | **通过** | 21:33:05 日志 `tab:search interceptor` → `11_search_results_back_to_search_main.jpeg`（回到标签墙 + 历史，关键词保留） |
| 5 | 键盘显示时返回 | **通过** | `04_search_editing_keyboard_suggestions.jpeg` → 返回键 → `06_search_after_back_keyboard_hidden.jpeg`（键盘收起、退出编辑态、取消按钮消失；系统在键盘显示时优先消费返回以收起输入法，进入编辑态已同步复位） |
| 6 | 用户主页返回 | **部分通过（内容 429 限流）** | 日志 `onBackPress routes=2 → pop route actor` 正确弹回上一页（画师主页请求因当日 pixiv 429 限流显示错误态，返回逻辑正常） |
| 7 | 小说阅读页返回 | **未验证（429 限流）** | 小说搜索/详情在测试末段持续 HTTP 429（请求过密被限流），未能打开阅读页；代码路径与其它二级页面一致（`routes` 弹栈 + 组件保活），429 恢复后按同法复测即可 |
| 8 | 弹窗/浮层关闭 | **通过** | `09_bookmark_overlay_open.jpeg`（「收藏设置」浮层打开）→ 返回键 → 日志 `overlay=true → overlay closed` → `10_bookmark_overlay_closed_by_back.jpeg`（详情页保持） |
| 9 | 登录页面返回 | **未实测（限制）** | 模拟器处于已登录状态（退出会清除 Asset Store 令牌且需重新网页登录），无法无副作用进入登录页；登录页是标准二级路由（`ROUTE_LOGIN`），返回走 `routes` 弹栈，与设置/下载页一致 |
| 10 | 首页根页面退出行为 | **通过** | `07_tab_history_root_system_home.jpeg`：Tab 历史 4→3→2→1→0 逐级返回后，根页面返回交由系统，应用进入后台（进程存活，重新进入恢复原页面，无空白页/重复首页） |
| 11 | 系统返回手势 | **部分通过（环境限制）** | 模拟器上左边缘滑动被系统「智慧多窗」侧栏占用，`uitest` 注入的右边缘滑动未被系统识别为返回手势；返回手势与返回键在系统侧共用同一 `onBackPress` 分发链，返回键路径已完整验证 |

### 5.2 搜索体验

| # | 场景 | 结果 | 证据 |
| --- | --- | --- | --- |
| 1 | 输入关键词 | **通过** | `04_search_editing_keyboard_suggestions.jpeg`（`Search` 聚焦高亮、输入 miku、原生清除按钮、搜索按钮、进场「取消」） |
| 2 | 实时搜索建议 | **通过** | 同上：输入 miku 出现「历史 miku」建议行（布局 dump 也确认 `历史 @ [84,1041]` / `miku @ [209,1036]`） |
| 3 | 清空关键词 | **通过** | `05_search_clear_button_idle.jpeg`：点击原生清除按钮 → 文本清空、占位符恢复、仍处编辑态、键盘保持、主页面内容恢复 |
| 4 | 提交搜索 | **通过** | 点击 `Search` 内置「搜索」按钮提交（miku 搜索会话中结果→详情→看图均正常，见 5.1 #3）；搜索中可正常得到结果网格 |
| 5 | 查看搜索历史 | **通过** | `03_search_idle_tags_dark.jpeg` / `13_search_idle_light.jpeg`：历史 chips（miku、猫，长按删除）；点击历史直接搜索 |
| 6 | 取消编辑（取消按钮） | **通过** | `14_search_editing_light.jpeg`（编辑 + 取消按钮）→ 点击取消 → `15_search_cancel_light.jpeg`（键盘收起、退出编辑、关键词保留） |
| 7 | 键盘弹出与收起 / 不被遮挡 | **通过** | `04` / `14`：键盘弹出时布局 RESIZE，搜索栏与建议完整可见，Dock 位于键盘之上，无遮挡 |
| 8 | 深色 / 浅色 / 跟随系统 | **通过** | 深色：`01_home_dark.jpeg`、`03_search_idle_tags_dark.jpeg`；浅色：`12_settings_light.jpeg`、`13_search_idle_light.jpeg`、`14_search_editing_light.jpeg`、`15_search_cancel_light.jpeg`、`16_profile_light.jpeg`；跟随系统（系统为深色时解析为深色）：`17_theme_follow_system.jpeg`；切回深色：`18_theme_dark_restored.jpeg` |
| 9 | 返回上一页面 | **通过** | 见 5.1 #3/#4/#5 |

### 5.3 未覆盖 / 待复测

- 小说阅读页返回、画师主页内容加载（429 限流恢复后复测）。
- 登录页返回（需要未登录状态；可退出登录后单独验证）。
- 真机系统返回手势（模拟器注入滑动手势不被系统识别；返回键已验证同一分发链）。

---

## 6. 构建与产物

| 项 | 值 |
| --- | --- |
| 构建命令 | `hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon`（`SignHap` 自动签名） |
| 新 HAP（已安装到模拟器） | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,450,774 字节，sha256 `3bb0ad6eb4c30bd5a8ada2723ea42b42e748d296179ac3cf6c9f769c9980817f`） |
| 新 unsigned | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap`（16,268,721 字节，sha256 `933fe6498af290cf1ac069e54350cfdb40e2a0c783b1a84aec4aae86c80ea04d`） |
| 保留的旧版 HAP（上一轮 21:18 标签墙/导出 TXT 构建） | `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed-prev.hap`（16,374,210 字节，sha256 `09e40ba7…`）与 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-unsigned-prev.hap`（16,191,149 字节，sha256 `62ea061f…`） |
| 截图 | `artifacts/screenshots/01…18_*.jpeg` |

---

## 7. 备注

- 本次改造未重写应用：PixivService / AuthService / DownloadManager / 标签墙 / 收藏编辑 / 隐藏媒体播放器等业务代码保持不变；
  仅导航壳、搜索页 UI/交互、主题令牌做了改造。
- 交付构建已移除临时 `PexiovNav` hilog 日志；`Index.onBackPress` 中保留注释说明优先级顺序。
