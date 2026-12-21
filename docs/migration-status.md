# 迁移状态与阶段记录

- 最近更新：2026-12-21（第八轮：纯血 HarmonyOS NEXT 风格重构——新色板去描边、4 档圆角 Token、我的/设置原生 Grouped List、设置页 Navigation+NavDestination、毛玻璃可滑动 Dock+震动、`bottomIndicatorHeight` 与列表 Spring/contentEndOffset；详见 `docs/harmonyos-next-style-refactor.md`）
- 上游基线：`Rinrroy/Pexiov` `2f335c9`（v1.6.119）
- 当前分支：`harmony`

> 运行时验证状态（2026-12-21 21:15 更新，Pura 90 模拟器 + 模拟器内 FlClash VPN）：
> ✅ 已上机验证：应用启动/首页/我的/设置页渲染；ArkWeb 登录 PKCE 全链路与 Asset Store 持久化（重装后仍保持登录）；
> 推荐 Tab（登录后 app-api 个性化推荐 + 封面渲染）；排行 Tab（日排行 JSON 解析 + 封面 + 收藏数）；
> 搜索 Tab（登录态热门搜索 popular-preview、搜索历史、筛选面板显示与门槛选择）；详情页（web ajax 详情、封面、标签、相关推荐）；
> 收藏编辑弹窗（读取 bookmark_detail、可见性/标签/删除按钮渲染）；「收藏」按钮本地星标切换。
> ⚠️ 已修复但需复核：排行 404（空白日期参数）、排行空结果（网页 UA 改为上游桌面 Chrome UA）、排行收藏数恒 0（新 JSON 无 bookmark_count，回退 rating_count）；
> 画师搜索补 Authorization；收藏编辑弹窗已选标签语义（仅 is_registered）；原图下载候选回退、阈值筛选结果、屏蔽解除列表尚未上机验证。

## 1. 功能迁移状态总览

图例：✅ 已实现并编译通过（运行时未在真机验证，除法除外）；🟡 部分实现；⬜ 未开始；🚫 不兼容/不移植。

### 1.1 主界面与浏览

| 功能 | 状态 | 说明 / 代码位置 |
| --- | --- | --- |
| 首页推荐（登录后，游标翻页） | ✅ | `RecommendPage.ets` + `PixivService.recommended` + Kotlin `PixivUrls.recommended` / `parseRecommendBatch`；**已上机验证**（登录后加载出推荐流与封面） |
| 排行榜（网页排行，多档位分页） | ✅ | `RankingPage.ets`；日/周/月/新人/原创/男性向/女性向；R-18 档位需登录 + 设置开启；**已上机验证**（日排行内容/封面/收藏数正常）。修复：空白日期参数导致 404；网页 UA 改为上游桌面 Chrome UA（否则 ranking.php 返回 HTML）；`bookmark_count` 缺失时回退 `rating_count` |
| R-18 排行（app-api） | ✅ 编译通过 | `rankingR18Request` + `parseAppRanking` |
| 推荐标签墙（trending-tags + 封面补齐 + 缓存） | ✅ 已实现，待上机 | 搜索页空闲态标签墙（`TagWallService.ets` + `PixivService.tagCover/trendingTags`）：登录后 trending-tags 与上游 `TagSeeds` 合并取 18 个，先显示 8 个「显示更多」铺满；封面=标签搜索首作缩略图（并发 4、10 分钟内存缓存、空封面不缓存并 3.5s 后低并发补一轮）；点击标签自动追加 `#标签` 搜索 |
| 搜索入口 / 作品搜索（排序、`#标签`、日期参数、游标/页码翻页） | ✅ | `SearchPage.ets` 使用 HarmonyOS 原生 `Search` 组件（圆角玻璃、内置清除/搜索按钮、编辑态「取消」、实时建议、过渡动画、`KeyboardAvoidMode.RESIZE`、`tab:search` 返回拦截）；排序 0/1/2；`#`/`＃` 标签解析；搜索历史；**已上机验证**（编辑/建议/清空/取消/提交/深浅主题） |
| 搜索画师 | ✅ | `PixivService.searchUsers` + `UserRow` → 画师主页；已补 app-api `Authorization` 头（上游要求登录，未登录返回提示）；**待复核** |
| 搜索小说（列表 + 翻页） | ✅ | `PixivService.novelSearch` → `NovelReaderPage` |
| 搜索筛选（收藏门槛、浏览量、标签过滤、自动翻页预算） | ✅ 已实现，部分上机 | `SearchPage.ets` 筛选面板（收藏门槛 8 档 / 浏览量门槛 4 档 persisting to `search.minBookmarks`/`search.minViews`）+ `PixivService.searchFiltered`（混合关键词+标签逐条过滤、最多 10 页预算、游标/页码策略同上游 `searchFiltered`）；上机验证面板显示与门槛选择，筛选结果列表待复核 |
| 在线标签联想 / 热门标签 | ⬜ | 未实现 |
| 收藏入口（本地星标 + 账号公开收藏同步） | ✅ | `FavoritesPage.ets`；本地星标独立；登录后可拉取公开收藏合并 |
| 底部导航 + 页面切换 | ✅ 已上机验证（第五轮重写） | `Index.ets` 自定玻璃 Dock + 5 Tab 懒加载保活（`Visibility` 切换，列表滚动/状态保留）+ Tab 访问历史；`NavManager` 统一返回优先级；详见 `docs/navigation-and-search-rework.md` |
| 页面切换动画 | 🟡 | 搜索页内（空闲/建议/结果/取消）有 `TransitionEffect` 淡入+位移过渡；Dock 切 Tab 与路由切换仍为瞬时可见性切换，无页面级转场动画 |
| 动态（关注画师新作） | 🟡 | 请求构造/解析 `followingRequest`/`parseFollowingUsers` 已移植；无 ArkTS 页面 |
| 珍藏册（collections） | ⬜ | 未移植 `CollectionApi.kt` |
| pixivision 特辑 | 🟡 | 模型 `PixivisionItem` 未移植；未实现 |

### 1.2 作品功能

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 作品卡片网格（自适应列数 1–5） | ✅ | `Glass.ets` IllustCard/IllustGrid；封面等比、分级/多页/AI 角标 |
| 作品瀑布流 | 🟡 | 当前为等高网格（按列数分行），不是真 Masonry；保持了图片比例 |
| 作品详情（元数据、标签、相关推荐） | ✅ | `DetailPage.ets`；Web 详情 `ajax/illust/{id}` + app-api `related`；**已上机验证**（详情/封面/标签/关联推荐均正常） |
| 原图查看 / 多图浏览 / 漫画阅读（左右翻页） | ✅ | `ViewerPage.ets`：页切换、双指缩放、下载本页；漫画标注提示 |
| 连续竖读漫画 | ⬜ | 未实现 |
| 动图（ugoira）逐帧播放 | ⬜ | 仅展示首帧并提示；未移植 `Ugoira.kt`/`UgoiraArchive.kt` |
| 图片缩放及手势操作 | 🟡 | 仅双指缩放（1x–4x）+ 还原按钮；无双击缩放/平移惯性 |
| 点赞/浏览量/日期展示 | ✅ | 详情页显示 |
| 站内链接接管（`PixivLink`） | ⬜ | 未移植（依赖 Android Uri） |

### 1.3 用户功能

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 登录（WebView + PKCE） | ✅ 已上机验证 | `LoginPage.ets` ArkWeb + `AuthService.beginLogin/exchangeCode`；`X-Client-Time/X-Client-Hash`（MD5）已实现；模拟器上完成真实账号登录并在重装后保持登录 |
| Refresh Token 登录 | ✅ | `LoginPage.ets` 备选模式 |
| Token 安全存储 | ✅ 已上机验证（持久化） | Asset Store Kit（`SecureStore.ets`） |
| Token 自动续期 | ✅ | `ensureAccessToken()`，到期前 120 秒刷新，互斥通过单飞逻辑简化 |
| 用户主页 / 个人资料 | 🟡 | 「我的」显示登录状态/UID/会员；完整账号资料页（邮箱、认证、等级）未做 UI |
| 画师主页（资料 + 作品 + 关注） | ✅ | `ActorPage.ets`；`userInfo`/`userWorkIds`/`userWorks`/`followDetail`/`followChange` |
| 收藏同步（单作品星标 → 私密同步 + 写后校验） | ✅ | `PixivService.changeBookmark`：写入后读取 `bookmark_detail` 校验状态一致 |
| 收藏编辑（公开/私密、标签编辑、删除账号收藏） | ✅ 已实现，部分上机 | 详情页「收藏设置」弹窗：读取 `bookmark_detail`（已选标签取 `is_registered`，其余与作品标签作为建议）、公开/私密切换、标签增删、保存（写后校验）、二次确认删除；上机验证弹窗读取与渲染，保存/删除待复核。「收藏」按钮：不覆盖已有账号收藏；取消本地星标时不删公开收藏 |
| 历史记录 | ✅ | `AppState.history` + 「我的」列表 + 清空（同时清空小说进度，与上游一致） |
| 屏蔽管理（作品/标签/画师/小说） | ✅ 已实现，待上机 | 数据与过滤已生效（`MuteRules` + `AppState.mute`）；设置页新增「屏蔽管理」列表（逐项解除 + 全部解除，`AppState.removeMute`） |
| 关注列表 / 分组（公开、匿名） | ⬜ | 请求构造已具备，无页面 |
| 通知 / 画师新作提醒 | ⬜ | 未实现 |

### 1.4 小说与翻译

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 小说详情与正文解析 | ✅ | `NovelParsers.parseDetail`；HTML `<br>` 转行、去标签 |
| 小说阅读器（段落、字号、行距） | ✅ | `NovelReaderPage.ets` |
| 阅读进度保存与续读 | ✅ | `AppState.novelProgress`（段落索引）+ `scrollToIndex` 续读/末尾自动保存 |
| 小说导出 TXT | ✅ 已实现，待上机 | 阅读页「导出TXT」：正文含标题/作者/系列/PID，通过系统 `picker.DocumentViewPicker` 保存（无需存储权限），默认文件名 `pixiv_novel_{id}.txt`（同上游 NovelSaver 文本格式） |
| AI 翻译设置（OpenAI 兼容 / Ollama / 目标语言 / 规则 / 测试连接） | ✅ | `SettingsPage.ets` + Kotlin `TranslationEngine/Response/Rules`；Key 存 Asset Store |
| 小说/漫画全文翻译、逐页漫画翻译、气泡回填、断点续译、缓存 | ⬜ | 仅实现请求构造/响应分类与单段测试；未移植 `AiTranslator.kt` 批量调度、`MangaInk/MangaLettering` 排版回填、`AiTranslationCache` |
| 标签译文 | 🟡 | `parseWebIllust` 解析 `tagTranslations`；未做界面展示开关 |

### 1.5 设置功能

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 内容过滤：R-18 / R-18G / AI（互锁） | ✅ | `SettingsPage.ets` + Kotlin `ContentFilter.applyInterlock` |
| 作品列数 1–5 | ✅ | 设置可调；列表页进入时读取 |
| 主题设置 | ✅ 已上机验证 | 深色 / 浅色 / 跟随系统（`Theme` 双色 token、`AppState.applyTheme`、设置页主题行循环切换、`onConfigurationUpdate` 跟随系统）；系统返回手势/返回键优先级统一；截图见 `artifacts/screenshots/` |
| 图片加载设置（画质、缓存上限、清理） | ⬜ | 未实现缓存管理页；内存缓存上限固定 90 |
| 下载设置（命名、按类型分目录） | ✅ | `SettingsPage.ets` + Kotlin `SaveFileName` |
| AI 翻译设置 | ✅ | 见上 |
| 关于页面 / 版本号 7 连击隐藏入口 | ✅ | `SettingsPage.ets` 关于区；7 次点击 → 说明确认 → 解锁隐藏媒体 |
| 检查更新 / 更新日志 | ⬜ | 未实现 |
| 跟随系统语言 / 多语言（简体、繁體、英、日） | ⬜ | 界面文案固定简体中文，未移植 `I18n.kt`（1299 行） |
| 首次使用引导（Onboarding） | ⬜ | 未实现 |
| 壁纸取色 / 四档材质 / 渐进模糊顶栏 | ⬜ | 未实现（仅固定玻璃样式） |

### 1.6 下载

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 下载队列持久化（version=1 JSON） | ✅ | Kotlin `DownloadStoreCodec` 与上游磁盘格式一致；ArkTS `DownloadManager.ets` |
| 批量入队全部页 / 指定页 | ✅ | 详情页「下载」全部；看图页「下载本页」 |
| 暂停 / 继续 / 单项重试 / 全部重试 / 清理已完成 | ✅ | `DownloadsPage.ets` |
| 命名规则（画师-标题-id_p页，非法字符清理） | ✅ | Kotlin `SaveFileName.base` |
| 原图下载（jpg→png→gif 候选回退） | ✅ 已实现，待上机 | Kotlin `PixivOriginal.candidates` → `DownloadManager.run` 逐一尝试；仅 HTTP 403/404 换下一个候选，其余错误直接失败（同上游 ImageSaver）；按成功候选 URL 决定扩展名 |
| 文件保存位置 | 🟡 | 保存到应用沙箱 `files/Downloads/Pexiov/...`，并尝试用 MediaLibraryKit `createAsset` 导出到相册；相册导出需要的权限与运行时行为**未验证** |
| 后台下载 / 下载通知 / 断点续传 | ⬜ | 未实现（仅前台运行期间顺序下载） |
| 小说导出 | ✅ | 同 1.4 小说导出 TXT（系统文档选择器） |

### 1.7 隐藏媒体扩展（独立 HAR：`harmony/features/hidden-media`）

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 版本号 7 连击隐藏入口 + 首次说明 + 启用/关闭 | ✅ 编译通过 | 入口在 `SettingsPage.ets`；状态在独立 `HiddenMediaStore`（`pexiov_hidden_media_store`） |
| 与 Pixiv 功能/数据隔离 | ✅ | 独立 HAR、独立偏好文件；不参与推荐/搜索/收藏 |
| 媒体库 / 收藏 / 历史 / 播放进度 / 偏好 | ✅ | `HiddenMediaStore.ets`（每个条目独立 key，历史上限 200，进度 300） |
| 媒体源管理（增删改、启停、分类、可用性检查、解析入库） | ✅ | `HiddenSourcesPage.ets` + `MediaSourceRegistry`（直链 / HLS / 本地文件）；可注册自定义 Provider |
| 本地视频播放 + 授权在线地址播放 | ✅ 编译通过，运行时未验证 | `HiddenPlayerController`（AVPlayer）+ `HiddenPlayerPage`（XComponent SURFACE、播放/暂停、±10s、拖动进度、倍速、音量、横竖屏、播放列表、位置记忆、收藏） |
| 字幕 | 🟡 | `attachSubtitle` 在运行期检测 `addSubtitleFromFd` 可用时挂载；未在播放页提供字幕文件选择入口，未验证 |
| 播放错误提示 / 网络中断处理 | 🟡 | `error` 事件与加载失败展示错误卡片 + 重试；无网络变化监听与自动恢复 |
| 在线媒体源 HTTP 头 | 🟡 | 媒体源配置含 `headers` 字段，但 `HiddenPlayerController` 当前直接赋 `player.url`，未把自定义头传给 AVPlayer（待验证 `createMediaSourceWithUrl` 等能力后接入） |

### 1.8 平台适配记录（不兼容 / 未实现）

| 上游能力 | HarmonyOS 现状 | 记录 |
| --- | --- | --- |
| ECH 免代理直连 | 不支持 | 上游依赖 OkHttp 自定义传输；HarmonyOS 使用系统网络栈/系统代理，无等价公开 API（未验证替代方案） |
| 系统分享 / 划词打开 / 站内链接接管 | 未实现 | 需 HarmonyOS 分享与 Want/AppLinking 适配 |
| 通知（下载、关注更新） | 未实现 | 需通知权限与后台任务 |
| 后台下载 | 未实现 | 需 BackgroundTasksKit / request 服务 |
| 桌面小组件、快捷方式 | 未实现 | 属 Android 专属扩展 |
| Android 签名/安装包体系 | 不适用 | 鸿蒙 HAP 签名需在 DevEco 配置自动/手动签名；当前构建为**未签名 HAP** |
| x86_64 模拟器产物 | 未验证 | akinterop KSP 仅配置 `ohosArm64`；`libkn.so` 仅 arm64-v8a |

## 2. 修改文件清单（本次新增，均在 `harmony` 分支）

### 2.1 共享层 `shared/`（独立 Gradle 工程）

- 构建：`settings.gradle.kts`、`build.gradle.kts`、`gradle.properties`、`gradle/libs.versions.toml`、`gradlew(.bat)`、`gradle/wrapper/*`、`local.properties`（不入库）
- `core`：`CoreInfo.kt`、`Json.kt`、`Platform.kt`、`src/commonTest/.../CoreInfoTest.kt`
- `models`：`Illust.kt`、`Novel.kt`、`User.kt`、`Mute.kt`、`SaveFileName.kt`
- `pixiv-api`：`PixivUrls.kt`、`PixivParsers.kt`、`NovelParsers.kt`、`SearchQuery.kt`、`SearchRules.kt`、`ContentFilter.kt`、`PixivOriginal.kt`、`Auth.kt`、`MuteCodec.kt`、`PixivCodec.kt`
- `repository`：`Requests.kt`、`Responses.kt`
- `translation`：`TranslationEngine.kt`
- `download`：`DownloadStore.kt`
- `ohos-bridge`：`build.gradle.kts`、`src/ohosArm64Main/kotlin/com/nexio/pexiov/bridge/BridgeModule.kt`
- 各模块 `build.gradle.kts`

### 2.2 鸿蒙工程 `harmony/`

- 应用级：`build-profile.json5`、`oh-package.json5`、`hvigorfile.ts`、`hvigor/hvigor-config.json5`、`AppScope/app.json5`、`AppScope/resources/base/element/string.json`、若干从官方示例复制的图标资源
- `entry`：`build-profile.json5`、`hvigorfile.ts`、`obfuscation-rules.txt`、`oh-package.json5`、`src/main/module.json5`、`src/main/resources/base/element/string.json`、`src/main/resources/base/profile/main_pages.json`
- `entry/src/main/cpp/`：`CMakeLists.txt`、`napi_init.cpp`、`types/libentry/Index.d.ts`、`types/libentry/oh-package.json5`
- `entry/src/main/ets/entryability/EntryAbility.ets`（官方模板）
- `entry/src/main/ets/common/`：`Types.ets`、`Defaults.ets`、`Bridge.ets`、`Http.ets`、`Prefs.ets`、`SecureStore.ets`、`AppState.ets`、`ImageLoader.ets`、`Router.ets`
- `entry/src/main/ets/services/`：`AuthService.ets`、`PixivService.ets`、`DownloadManager.ets`
- `entry/src/main/ets/components/`：`Glass.ets`
- `entry/src/main/ets/pages/`：`Index.ets`、`RecommendPage.ets`、`RankingPage.ets`、`SearchPage.ets`、`FavoritesPage.ets`、`ProfilePage.ets`、`DetailPage.ets`、`ViewerPage.ets`、`ActorPage.ets`、`NovelReaderPage.ets`、`DownloadsPage.ets`、`SettingsPage.ets`、`LoginPage.ets`
- `features/hidden-media`：`build-profile.json5`、`hvigorfile.ts`、`oh-package.json5`、`Index.ets`、`src/main/module.json5`、`src/main/ets/model/Models.ets`、`.../store/HiddenMediaStore.ets`、`.../source/MediaSourceRegistry.ets`、`.../player/HiddenPlayerController.ets`、`.../components/HiddenMediaWidgets.ets`、`.../pages/HiddenMediaHome.ets`、`.../pages/HiddenSourcesPage.ets`、`.../pages/HiddenPlayerPage.ets`
- 生成产物（git 忽略）：`harmony/entry/libs/arm64-v8a/libkn.so`、`harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts`、`harmony/entry/build/**`、`harmony/oh_modules/**`、`harmony/features/hidden-media/build/**`

### 2.3 文档

- `docs/dependency-audit.md`、`docs/architecture.md`、`docs/migration-status.md`、`docs/upstream-sync.md`
- `HARMONYOS_MIGRATION.md`、`AGENT_HANDOFF.md`、`docs/agent-history/handoff-2026-12-21-01.md`

## 3. 各阶段报告

### 第一阶段：代码审计（完成）

- 修改文件：`docs/dependency-audit.md`、`docs/architecture.md`
- 完成内容：上游仓库审计（158 文件 / 30,739 行）、依赖逐项兼容性表、纯 Kotlin 可复用清单、KMP 鸿蒙工具链调研与实测（Kotlin 2.2.21-1.3.0 / akinterop 1.2.0 / eazytec Maven / Konan LLVM 手动缓存）。
- 编译/测试结果：上游 Android 工程未构建（缺少 Android SDK 与 NexioUI 本地补丁，且不属于本阶段目标）；工具链以第 4 节实测为证。
- 尚存问题：无设备/模拟器，运行时未验证。

### 第二阶段：工程搭建（完成编译链路验证）

- 修改文件：`shared/**`、`harmony/**`（如 2.1/2.2）
- 完成内容：独立 KMP Gradle 工程、6 个共享库模块 + `ohos-bridge`；akinterop 导出 `PexiovCore` 约 45 个方法；HarmonyOS 工程（entry + hidden_media HAR）、CMake/NAPI 桥、`ffi_export.d.ts` 自动生成与拷贝、`libkn.so` 自动拷贝；ArkTS 侧 `Bridge.ets` 以类型化接口调用 Kotlin。
- 编译结果：
  - KMP：`BUILD SUCCESSFUL`（`linkDebugSharedOhosArm64`，产物 `libkn.so` 12.95 MB）
  - 鸿蒙：`ohpm install --all` 成功；`hvigorw assembleHap ...` → `BUILD SUCCESSFUL`，产出 `entry-default-unsigned.hap`（15.3 MB，含 `libentry.so` + `libkn.so` + `modules.abc`）
- 测试结果：宿主侧 JVM 单测 `.\gradlew.bat :core:jvmTest :pixiv-api:jvmTest --no-daemon --console=plain` → `BUILD SUCCESSFUL`，11 个用例全部通过（0 失败）；ArkTS↔Kotlin 调用**未在设备上运行验证**（无设备、未签名）。
- 尚存问题：未签名、无设备；模拟器 x86_64 产物未接入。

### 第三阶段：核心功能（大部分实现，待真机验证）

- 修改文件：`pixiv-api/**`、`repository/**`、`entry/ets/{common,services,pages,components}/**`、`features/hidden-media/**`
- 完成内容：登录（PKCE + Token 登录 + 刷新）、推荐、排行、搜索（作品/画师/小说）、作品详情、看图/多图、收藏（本地 + 账号同步）、画师主页、小说阅读与续读、设置（内容过滤/外观/下载/AI 翻译/隐藏入口）、下载队列、隐藏媒体扩展。
- 编译结果：KMP `BUILD SUCCESSFUL`；鸿蒙 `hvigorw assembleHap` → `BUILD SUCCESSFUL`（15.3 MB HAP）。期间修复的编译错误：`arkts-no-props-by-index`（Base64URL 字母表改用 `charAt`）、`fs.writeSync` 参数需 `WriteOptions`、`IllustCard.aspectRatio` 与组件属性重名（改名 `coverRatio`）、`ViewerPage.scale` 与组件属性重名（改名 `zoom`）、AVPlayer `prepare/setSpeed/setVolume/seek` 返回 `void` 不能 `.catch`、API 26 无 `bufferingUpdate` 事件（移除监听）、`ActionSheet` 需 `message` 字段。
- 测试结果：宿主 JVM 单测 11/11 通过（见第二阶段）；ArkTS 页面、原生库加载、登录与播放器未上机验证。
- 尚存问题：见第 1 节 🟡/⬜ 与第 4 节。

### 第四阶段及以后：完整 UI / 隐藏媒体 / 优化（部分完成）

- 隐藏媒体已按第五阶段目标完成独立模块与播放器页面（编译通过，未上机）。
- 优化、性能/内存/网络测试、兼容性测试均未开展（无设备与签名环境）。

### 2026-12-21 第四轮：模拟器上机验证 + 运行期修复（进行中）

- 环境：Pura 90 模拟器（`7FE0226305002039`）+ 模拟器内 FlClash VPN（`com.follow.clash`）；hdc 需 `OHOS_HDC_SERVER_PORT=8711`。
- 上机验证通过：
  - ArkWeb 登录页加载与真实账号 PKCE 登录：回调截获、`tokenExchangeRequest`、`parseResponse('token')`、Asset Store 写入全部生效；重装 HAP 后仍保持登录（「我的」显示 Yun_mua / UID 85328589）。
  - 推荐 Tab：登录后 app-api 推荐流、封面（`ImageLoader` Referer + ImageKit）、收藏数/多页角标正常。
  - 排行 Tab：修复后日排行封面/标题/画师/收藏数正常（见下）。
  - 搜索 Tab：登录态热门搜索返回结果、搜索历史、筛选面板（收藏/浏览量门槛）显示并可选择。
  - 详情页：web 详情元数据、封面、标签、相关推荐正常；本地星标切换与「收藏设置」弹窗（读取 `bookmark_detail`）正常渲染。
  - 设置页：内容过滤/外观/下载/AI 翻译/关于渲染正常（用户侧切换过 R-18 等开关）。
- 本轮修复：
  1. **排行 HTTP 404**：ArkTS 传空字符串 `date=""`，Kotlin `if (date != null)` 生成 `&date=` → 改为 `!date.isNullOrBlank()`（`PixivUrls.ranking/r18Ranking`），补单测。
  2. **排行 200 但 HTML/空结果**：网页版 `ranking.php?format=json` 仅在桌面 UA 下返回 JSON；`PixivUrls.USER_AGENT_WEB` 改为上游 `UserAgents.DESKTOP`（Chrome/120 Windows）。
  3. **排行收藏数恒 0**：2026 版 ranking JSON 无 `bookmark_count`，只有 `rating_count`；`PixivParsers.parseRankingWeb` 做回退并补单测。
  4. **画师搜索 401**：上游 `searchUsers` 走 app-api 且要求登录；`PixivRequests.searchUsers` 增加 `accessToken`，`PexiovCore.searchUsersRequest(query, accessToken)` 签名更新，未登录时 ArkTS 直接提示。
  5. 新增功能：原图下载候选回退（`Http.fetchBytesWithStatus` + `DownloadManager`）、收藏编辑弹窗（`DetailPage`）、屏蔽管理解除列表（`SettingsPage` + `AppState.removeMute`）、搜索门槛筛选 UI 与 `PixivService.searchFiltered`（`AppState.minBookmarks/minViews/filterIllustsWithRules/updateSearchFilters`）。
- 测试：JVM 单测 13 例全部通过（新增 2 例）；KMP link 成功；HAP 签名构建成功（含标签墙/导出TXT：16,374,210 字节；sha256 `09e40ba729db605ccaef5f45210757cd0bc46d92cd7cecd73cbefeeeef946075`；前一次 21:15 构建 16,327,766 字节 / `2e734a85…`）。
- 补充（21:18）：`TagWallService.ets`（热门标签墙）+ `PixivService.tagCover` + `SearchPage` 标签墙 UI + `NovelReaderPage` 导出TXT；ArkTS 编译通过（修复 `arkts-no-implicit-return-types`），已安装到模拟器，标签墙/导出TXT 尚未上机验证。

## 4. 已知问题与未验证清单（重要）

1. **上机验证进度**：截至 2026-12-21 21:15，登录/推荐/排行/搜索/详情/图片/收藏编辑弹窗打开已在模拟器验证（见上方运行时验证状态）；**未验证**：看图页（多图浏览/缩放/下载本页）、画师主页、小说阅读、下载队列（含原图候选回退与相册导出）、设置页屏蔽解除列表、隐藏媒体（7 连击解锁 + AVPlayer 播放器）、搜索画师/小说模式、门槛筛选后的结果列表、收藏编辑保存/删除写后校验。
2. **模拟器网络**：模拟器内需开启 FlClash VPN（`com.follow.clash`）；直连时 `www.pixiv.net` DNS 被污染。宿主机（Windows）无法直连 pixiv，调试验证一律走模拟器。
3. **`rating_count` 回退口径**：2026 版 ranking JSON 只给 `rating_count`，当前按收藏数展示；若 pixiv 后续恢复 `bookmark_count` 会自动优先使用。
4. **`hdc file recv` 路径**：Git Bash 下需 `MSYS_NO_PATHCONV=1` 且目标路径用反斜杠 Windows 路径（`D:\12.21\...`），远程路径保持 `/data/local/tmp/...`。
5. **签名**：已配置 DevEco 自动签名（材料 `harmony/.sign/sign-config.json5`，不入库），`hvigorw assembleHap` 会执行 `SignHap` 并产出 `entry-default-signed.hap`。
6. **API 版本声明**：本机仅装 API 26 SDK；`build-profile.json5` 沿用模板的 `targetSdkVersion 6.0.1(21)` / `compatibleSdkVersion 5.0.5(17)`，在 API 26 工具链下编译通过，但 17/21 系统上的运行兼容性未验证。
7. **akinterop 生成代码告警**：链接阶段 C++ 出现大量 `-Wreorder` 类告警（生成胶水），非错误；未影响链接。
8. **KMP 单元测试范围**：`:core:jvmTest` 与 `:pixiv-api:jvmTest` 共 13 例通过；`ohosArm64/ohosX64` 原生目标测试未执行；`repository/translation/download` 尚无测试用例。
9. **下载原图候选回退、字幕挂载、AVPlayer 自定义请求头、相册写入**均未上机验证；`DownloadManager.exportToAlbum` 的 `createAsset` 可能需要 `ohos.permission.WRITE_IMAGEVIDEO`（当前 `module.json5` 未声明），失败时会回退为「已存沙箱，未能写入相册」。
10. **`SettingsPage.testAi` 请求格式**：使用 `postJson` 直接发送 Kotlin 生成的 JSON body；未对真实 OpenAI/Ollama 服务联调。
11. **`SearchPage` 翻页策略**：已改为 `PixivService.searchFiltered` 统一处理（会员热度走游标，否则页码；一页不足 20 视为到底；登录后非会员热度首页即到底；`SearchRules` 预算最多 10 页），与上游 `searchFiltered` 一致。
12. **Mute 规则字段兼容**：Kotlin `MuteCodec` 与上游一致（`kind/value/label`）；ArkTS `AppState.mute` 使用同结构 JSON 直接传给 Kotlin 过滤。
