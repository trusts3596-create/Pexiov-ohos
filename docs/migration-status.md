# 迁移状态与阶段记录

- 最近更新：2026-12-21
- 上游基线：`Rinrroy/Pexiov` `2f335c9`（v1.6.119）
- 当前分支：`harmony`

## 1. 功能迁移状态总览

图例：✅ 已实现并编译通过（运行时未在真机验证，除法除外）；🟡 部分实现；⬜ 未开始；🚫 不兼容/不移植。

### 1.1 主界面与浏览

| 功能 | 状态 | 说明 / 代码位置 |
| --- | --- | --- |
| 首页推荐（登录后，游标翻页） | ✅ | `RecommendPage.ets` + `PixivService.recommended` + Kotlin `PixivUrls.recommended` / `parseRecommendBatch` |
| 排行榜（网页排行，多档位分页） | ✅ | `RankingPage.ets`；日/周/月/新人/原创/男性向/女性向；R-18 档位需登录 + 设置开启 |
| R-18 排行（app-api） | ✅ 编译通过 | `rankingR18Request` + `parseAppRanking` |
| 推荐标签墙（trending-tags + 封面补齐 + 缓存） | 🟡 | Kotlin `parseTrendingTags` / `trendingTags` 已有；ArkTS 未做标签墙 UI 与封面并发补齐 |
| 搜索入口 / 作品搜索（排序、`#标签`、日期参数、游标/页码翻页） | ✅ | `SearchPage.ets`；排序 0/1/2；`#`/`＃` 标签解析；搜索历史 |
| 搜索画师 | ✅ | `PixivService.searchUsers` + `UserRow` → 画师主页 |
| 搜索小说（列表 + 翻页） | ✅ | `PixivService.novelSearch` → `NovelReaderPage` |
| 搜索筛选（收藏门槛、浏览量、标签过滤、自动翻页预算） | 🟡 | Kotlin `SearchRules` 与 `filterIllustsWithRules` 已实现并导出；ArkTS 搜索页未接入门槛 UI |
| 在线标签联想 / 热门标签 | ⬜ | 未实现 |
| 收藏入口（本地星标 + 账号公开收藏同步） | ✅ | `FavoritesPage.ets`；本地星标独立；登录后可拉取公开收藏合并 |
| 底部导航 + 页面切换 | ✅ | `Index.ets`（自定义玻璃底栏 + 5 Tab；未做 Compose 式滑动动画） |
| 页面切换动画 | ⬜ | 未实现，当前为条件渲染直接切换 |
| 动态（关注画师新作） | 🟡 | 请求构造/解析 `followingRequest`/`parseFollowingUsers` 已移植；无 ArkTS 页面 |
| 珍藏册（collections） | ⬜ | 未移植 `CollectionApi.kt` |
| pixivision 特辑 | 🟡 | 模型 `PixivisionItem` 未移植；未实现 |

### 1.2 作品功能

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 作品卡片网格（自适应列数 1–5） | ✅ | `Glass.ets` IllustCard/IllustGrid；封面等比、分级/多页/AI 角标 |
| 作品瀑布流 | 🟡 | 当前为等高网格（按列数分行），不是真 Masonry；保持了图片比例 |
| 作品详情（元数据、标签、相关推荐） | ✅ | `DetailPage.ets`；Web 详情 `ajax/illust/{id}` + app-api `related` |
| 原图查看 / 多图浏览 / 漫画阅读（左右翻页） | ✅ | `ViewerPage.ets`：页切换、双指缩放、下载本页；漫画标注提示 |
| 连续竖读漫画 | ⬜ | 未实现 |
| 动图（ugoira）逐帧播放 | ⬜ | 仅展示首帧并提示；未移植 `Ugoira.kt`/`UgoiraArchive.kt` |
| 图片缩放及手势操作 | 🟡 | 仅双指缩放（1x–4x）+ 还原按钮；无双击缩放/平移惯性 |
| 点赞/浏览量/日期展示 | ✅ | 详情页显示 |
| 站内链接接管（`PixivLink`） | ⬜ | 未移植（依赖 Android Uri） |

### 1.3 用户功能

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 登录（WebView + PKCE） | ✅ 编译通过，运行时未验证 | `LoginPage.ets` ArkWeb + `AuthService.beginLogin/exchangeCode`；`X-Client-Time/X-Client-Hash`（MD5）已实现 |
| Refresh Token 登录 | ✅ | `LoginPage.ets` 备选模式 |
| Token 安全存储 | ✅ 编译通过，运行时未验证 | Asset Store Kit（`SecureStore.ets`） |
| Token 自动续期 | ✅ | `ensureAccessToken()`，到期前 120 秒刷新，互斥通过单飞逻辑简化 |
| 用户主页 / 个人资料 | 🟡 | 「我的」显示登录状态/UID/会员；完整账号资料页（邮箱、认证、等级）未做 UI |
| 画师主页（资料 + 作品 + 关注） | ✅ | `ActorPage.ets`；`userInfo`/`userWorkIds`/`userWorks`/`followDetail`/`followChange` |
| 收藏同步（单作品星标 → 私密同步 + 写后校验） | ✅ | `PixivService.changeBookmark`：写入后读取 `bookmark_detail` 校验状态一致 |
| 收藏编辑（公开/私密、标签编辑、删除账号收藏） | 🟡 | 仅默认私密同步与取消；完整编辑弹窗（标签、可见性选择）未做 |
| 历史记录 | ✅ | `AppState.history` + 「我的」列表 + 清空（同时清空小说进度，与上游一致） |
| 屏蔽管理（作品/标签/画师/小说） | 🟡 | 数据与过滤已生效（`MuteRules` + `AppState.mute`），设置页无解除屏蔽列表 UI |
| 关注列表 / 分组（公开、匿名） | ⬜ | 请求构造已具备，无页面 |
| 通知 / 画师新作提醒 | ⬜ | 未实现 |

### 1.4 小说与翻译

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 小说详情与正文解析 | ✅ | `NovelParsers.parseDetail`；HTML `<br>` 转行、去标签 |
| 小说阅读器（段落、字号、行距） | ✅ | `NovelReaderPage.ets` |
| 阅读进度保存与续读 | ✅ | `AppState.novelProgress`（段落索引）+ `scrollToIndex` 续读/末尾自动保存 |
| 小说导出 TXT | ⬜ | 未实现 |
| AI 翻译设置（OpenAI 兼容 / Ollama / 目标语言 / 规则 / 测试连接） | ✅ | `SettingsPage.ets` + Kotlin `TranslationEngine/Response/Rules`；Key 存 Asset Store |
| 小说/漫画全文翻译、逐页漫画翻译、气泡回填、断点续译、缓存 | ⬜ | 仅实现请求构造/响应分类与单段测试；未移植 `AiTranslator.kt` 批量调度、`MangaInk/MangaLettering` 排版回填、`AiTranslationCache` |
| 标签译文 | 🟡 | `parseWebIllust` 解析 `tagTranslations`；未做界面展示开关 |

### 1.5 设置功能

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 内容过滤：R-18 / R-18G / AI（互锁） | ✅ | `SettingsPage.ets` + Kotlin `ContentFilter.applyInterlock` |
| 作品列数 1–5 | ✅ | 设置可调；列表页进入时读取 |
| 主题设置 | 🟡 | 仅深色液态玻璃主题；`theme` 字段已存但无浅色/其他主题实现 |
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
| 原图下载（jpg→png→gif 候选回退） | 🟡 | Kotlin `PixivOriginal.candidates` 已导出；`DownloadManager` 目前直接取 `masterUrl` 页面地址，未接原图候选回退 |
| 文件保存位置 | 🟡 | 保存到应用沙箱 `files/Downloads/Pexiov/...`，并尝试用 MediaLibraryKit `createAsset` 导出到相册；相册导出需要的权限与运行时行为**未验证** |
| 后台下载 / 下载通知 / 断点续传 | ⬜ | 未实现（仅前台运行期间顺序下载） |
| 小说导出 | ⬜ | 未实现 |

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

## 4. 已知问题与未验证清单（重要）

1. **无真机/模拟器验证**：`hdc list targets` 为空；所有 ArkTS 页面、Kotlin 共享层运行时行为（FFI 注册、`import nativeModule from 'libentry.so'`、Asset Store、WebView、AVPlayer、ImageKit、相册导出）均未实机验证。
2. **未签名**：`harmony/build-profile.json5` 的 `signingConfigs` 为空，HAP 未签名；需在 DevEco Studio 打开 `harmony/` 目录并登录华为账号配置自动签名（勾选 Support HarmonyOS + Automatically generate signature）后才能安装。
3. **API 版本声明**：本机仅装 API 26 SDK；`build-profile.json5` 沿用模板的 `targetSdkVersion 6.0.1(21)` / `compatibleSdkVersion 5.0.5(17)`，在 API 26 工具链下编译通过，但 17/21 系统上的运行兼容性未验证。
4. **`base64UrlNoPad` 实现细节**：按 3 字节分组编码，若输入长度不是 3 的倍数且 `remain === 1` 时只输出 2 个字符（正确），`remain === 2` 输出 3 个字符（正确）；`==` 填充已去除，符合 RFC 7636 的 BASE64URL 无填充要求。若实机登录失败，优先核对 verifier/challenge 与回调截获。
5. **akinterop 生成代码告警**：链接阶段 C++ 出现大量 `-Wreorder` 类告警（生成胶水），非错误；未影响链接。
6. **KMP 单元测试范围**：已通过新增 `jvm()` 目标在宿主运行 `:core:jvmTest` 与 `:pixiv-api:jvmTest`（11/11 通过）。`ohosArm64/ohosX64` 原生目标上的测试未执行（无设备）；`repository/translation/download` 尚无测试用例（`jvmTest NO-SOURCE`）。
7. **下载原图候选回退、字幕挂载、AVPlayer 自定义请求头、相册写入**均只停留在编译通过或代码路径存在，运行时未验证；`DownloadManager.exportToAlbum` 的 `createAsset` 可能需要 `ohos.permission.WRITE_IMAGEVIDEO`（编译告警提示），当前 `module.json5` 未声明该权限，失败时会回退为「已存沙箱，未能写入相册」。
8. **`SettingsPage.testAi` 请求格式**：使用 `postJson` 直接发送 Kotlin 生成的 JSON body；未对真实 OpenAI/Ollama 服务联调。
9. **`SearchPage` 翻页策略**：网页搜索（未登录）用页码，app-api 用 `next_url` 游标；当 `batch.nextUrl === null` 且返回数量 >= 20 时仍允许按页码请求（兼容网页接口），但登录后非会员热度翻页会在 `searchRequest` 返回空串时立即结束，符合上游语义。
10. **Mute 规则字段兼容**：Kotlin `MuteCodec` 与上游一致（`kind/value/label`）；ArkTS `AppState.mute` 使用同结构 JSON 直接传给 Kotlin 过滤，没有单独调用 `MuteCodec.decode`。
