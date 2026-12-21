# Pexiov HarmonyOS 架构说明（第一阶段交付）

## 1. 目标与原则

- 跟随上游 `Rinrroy/Pexiov`（v1.6.119）的功能与数据结构；上游 Android 工程（`app/`、根构建脚本）**保持原样**。
- HarmonyOS 界面全部使用 **ArkTS + ArkUI** 原生实现，不使用 Compose。
- 公共业务逻辑使用 **Kotlin Multiplatform（KMP）**，通过 CPF-KMP-CMP 的 Kotlin 2.2.21-1.3.0 OHOS 目标编译为 `libkn.so`，经 akinterop 以 NAPI 暴露给 ArkTS。
- 鸿蒙专属代码放在独立目录：`shared/`（KMP Gradle 工程）与 `harmony/`（DevEco 工程），不修改、不移动上游文件，便于后续同步上游。
- 隐藏媒体扩展为独立 HAR 模块 `harmony/features/hidden-media/`，与 Pixiv 业务、存储、历史完全隔离。

## 2. 仓库结构（`Pexiov/`，分支 `harmony`）

```text
Pexiov/
├── app/                            # 上游 Android 工程（未修改）
├── build.gradle.kts / settings.gradle.kts / gradle/ ...   # 上游根构建（未修改）
├── docs/
│   ├── dependency-audit.md         # 第一阶段依赖与代码审计
│   ├── architecture.md             # 本文件
│   ├── migration-status.md         # 功能迁移状态与未完成项
│   ├── upstream-sync.md            # 上游同步流程
│   └── agent-history/              # 交接历史
├── shared/                         # 独立 KMP Gradle 构建（不污染上游 :app 构建）
│   ├── settings.gradle.kts         # 仅 include shared 子模块
│   ├── gradle/libs.versions.toml   # Kotlin 2.2.21-1.3.0, coroutines 1.10.2-1.0.0, serialization 1.9.1-1.0.0, akinterop 1.2.0
│   ├── local.properties            # 本机路径（local.deveco.path，已 gitignore）
│   ├── core/                       # PexiovJson 宽松 JSON 工具、平台抽象接口、CoreInfo（库模块另声明 jvm() 目标用于宿主单测）
│   ├── models/                     # Illust/Novel/PixivUser/TagInfo/MuteRules/SaveFileName
│   ├── pixiv-api/                  # PixivUrls、PixivParsers、NovelParsers、SearchQuery、SearchRules、
│   │                               # ContentFilter、PixivAuth、MuteCodec、PixivCodec、PixivOriginal
│   ├── repository/                 # HttpRequestSpec + PixivRequests（请求构造） + PixivResponses（解析分发/过滤）
│   ├── translation/                # TranslationEngine / TranslationResponse / TranslationRules
│   ├── download/                   # DownloadPage / DownloadState / DownloadStoreCodec（version=1 磁盘格式）
│   └── ohos-bridge/                # ohosArm64 sharedLib(libkn.so) + @KNExportClass PexiovCore + registerAkInterop
├── harmony/                        # DevEco Studio 工程（API 26 SDK 实测编译通过）
│   ├── AppScope/app.json5          # bundleName: com.nexio.pixiv.harmony
│   ├── build-profile.json5         # products/modules（entry + hidden_media）
│   ├── entry/                      # 主模块：ArkTS 页面 + NAPI C++ 桥 + CMake
│   │   └── src/main/
│   │       ├── cpp/napi_init.cpp   # dlopen libkn.so / dlsym register / 转交 env,exports,bundleName,moduleName
│   │       ├── cpp/CMakeLists.txt  # 编译 libentry.so，链接 libace_napi.z.so
│   │       ├── cpp/types/libentry/ # Index.d.ts -> ffi_export.d.ts（akinterop 生成）
│   │       ├── ets/common/         # Types、Bridge、Http、Prefs、SecureStore、AppState、ImageLoader、Router、Defaults
│   │       ├── ets/services/       # AuthService、PixivService、DownloadManager
│   │       ├── ets/components/     # Glass.ets（Theme/GlassBackground/IllustCard/IllustGrid/StatusHint）
│   │       └── ets/pages/          # Index、Recommend、Ranking、Search、Favorites、Profile、Detail、Viewer、Actor、
│   │                               # NovelReader、Downloads、Settings、Login
│   └── features/hidden-media/      # 独立 HAR 模块（isolated store/provider/player/pages）
└── HARMONYOS_MIGRATION.md / AGENT_HANDOFF.md
```

## 3. 分层与数据流

```text
┌──────────────────────────── HarmonyOS App (ArkTS / ArkUI) ────────────────────────────┐
│  pages/* (UI, 状态展示)                                                                │
│    └─ services/PixivService ── services/AuthService ── services/DownloadManager        │
│    └─ common/{Bridge, Http, AppState, Prefs, SecureStore, ImageLoader, Router}        │
│         │                        │                        │                            │
│         │ import 'libentry.so'   │ @ohos.net.http         │ Preferences/AssetStore/   │
│         │ (NAPI)                 │ (系统网络栈/代理/TLS)   │ WebView/ImageKit/AVPlayer │
└─────────┼────────────────────────┼────────────────────────┴────────────────────────────┘
          │ libentry.so: dlopen("libkn.so") + dlsym("org_cpf_kotlin_akinterop_register")
┌─────────▼────────────────────────▼────────────────────────────────────────────────────┐
│  shared (Kotlin Multiplatform, ohosArm64)                                             │
│   ohos-bridge/PexiovCore (akinterop @KNExportClass)                                    │
│     ├─ 请求构造: PixivRequests.*(…返回 JSON HttpRequestSpec)                            │
│     ├─ 响应解析: PixivResponses.parse(op, body, argsJson) -> JSON                      │
│     ├─ 纯逻辑: 内容过滤(ContentFilter+互锁)、SearchQuery/SearchRules、MuteRules、       │
│     │         SaveFileName、PixivOriginal、TranslationEngine/Response、DownloadState、 │
│     │         PixivAuth(PKCE URL/表单/请求头/token 响应)                                │
│     ├─ core: PexiovJson (kotlinx.serialization JsonElement 宽松读取)                    │
│     └─ models: Illust/Novel/PixivUser/UserProfile/TagInfo/MuteEntry/SaveFileName       │
└───────────────────────────────────────────────────────────────────────────────────────┘
```

### 3.1 为什么网络与存储在 ArkTS 侧

- 上游 `PixivRepository` 直接依赖 OkHttp，在 Kotlin/Native OHOS 上不可用；Ktor 虽有 CPF 适配版本（3.3.3-1.2.0），但本机未对 Ktor OHOS 引擎做行为验证，且 `@ohos.net.http` 原生支持系统代理/TLS/证书配置。
- 因此把「怎么发请求、怎么解析响应」留在 Kotlin（与上游 URL 规则、鉴权头、解析语义逐条对应），把「发请求」交给 ArkTS；FFI 边界只传 `String/Int/Boolean/Double`，批量数据用 JSON 字符串，规避 akinterop 默认生成模式的类型映射限制并保持升级稳定。
- 平台能力差异通过 ArkTS 服务类隔离，commonMain 不出现任何平台 API，后续可方便添加 Android/JVM 目标或同步上游纯逻辑修改。

### 3.2 请求/响应契约

- `HttpRequestSpec`：`{ method: 'GET'|'POST', url, headers: Record<string,string>, formBody }`（JSON 字符串由 Kotlin 生成，ArkTS `JSON.parse` 后交 `Http.ets` 执行）。
- POST 使用 `application/x-www-form-urlencoded`（与上游 OkHttp `FormBody` 一致）；AI 翻译 JSON 请求由 `Http.postJson` 单独发送。
- 图片请求：`core().imageRequest(url)` 提供带 `Referer: https://www.pixiv.net/` 与 `User-Agent` 的头，`ImageLoader`/`DownloadManager` 复用。
- 错误语义：`PixivService` 把非 2xx 映射为 `ERR:HTTP xxx` 或网络错误文本；搜索在非会员热度翻页时 `searchRequest` 返回空串表示「已到底」（与上游 `appSearch` 返回 null 一致）。

### 3.3 内容过滤与设置互锁

- 设置存放在 `pexiov_settings` Preferences；`updateContentSettings` 调用 Kotlin `applyContentInterlock` 实现互锁（开 R-18G 自动开 R-18；关 R-18 自动关 R-18G），与上游设置层规则一致。
- 列表渲染前统一经 `core().filterIllusts(listJson, settingsJson, muteJson)`，内部实现 `ContentFilter.visible`（xRestrict + 标签兜底 + AI 标记 + 本地屏蔽规则）。

### 3.4 认证与安全

- 登录：ArkWeb 打开 `https://app-api.pixiv.net/web/v1/login?code_challenge=...&code_challenge_method=S256&client=pixiv-android`；`code_verifier` 由 `cryptoFramework.createRandom().generateRandomSync(48)` 生成，SHA-256 后 Base64URL（无填充）；回调 `pixiv://` 或含 `auth/pixiv/callback` 的 URL 截获 `code`。
- `exchangeCode` 表单、`tokenRequestHeaders`（含 `X-Client-Time` / `X-Client-Hash`，MD5(time+HASH_SALT)）由 Kotlin `PixivAuth` 生成；ArkTS 用 `cryptoFramework.createMd('MD5')` 计算哈希。
- Token 与 AI Key 存入 **Asset Store Kit**（别名 `pexiov.auth.access_token` / `pexiov.auth.refresh_token` / `pexiov.ai.api_key`），Accessibility 为 `DEVICE_FIRST_UNLOCKED`，不写日志、不入库；`AuthService.ensureAccessToken()` 在到期前 120 秒用 refresh_token 续期（与上游 `isTokenExpired` 一致）。
- 备选登录：Refresh Token 登录（表单与上游一致）。
- 未提交任何密钥、Token、Cookie；上游公开的 Pixiv Android 客户端 `client_id/client_secret` 常量属于公开客户端凭据，与上游源码保持一致。

### 3.5 存储隔离

| 存储 | 文件 / 别名 | 内容 |
| --- | --- | --- |
| 主应用设置 | Preferences `pexiov_settings` | 内容过滤、列数、主题、下载设置、AI 设置（Key 除外）、下载队列状态 JSON |
| 主应用资料库 | Preferences `pexiov_library`（`AppState` 当前共用 `pexiov_settings` 连接，键前缀区分：`favorites.json`、`history.json`、`mute.json`、`novel_progress.json`、`search_history.json`） | 本地星标、历史、屏蔽规则、小说进度、搜索历史 |
| 安全凭据 | Asset Store Kit 三个别名 | access/refresh token、AI API Key |
| 隐藏媒体 | Preferences `pexiov_hidden_media_store`（`HiddenMediaStore` 独立连接） | 解锁/启用状态、媒体源、媒体库、收藏、历史、播放进度、播放器偏好、播放列表 |

隐藏媒体模块不读写任何 `pexiov_*` 主应用偏好键，也不参与 Pixiv 推荐/搜索/收藏逻辑。

### 3.6 隐藏媒体扩展设计（`harmony/features/hidden-media`，HAR）

- **入口隐藏**：设置页版本号连续点击 7 次弹出说明确认 → `HiddenMediaStore.unlock()` 只置 `unlocked=true`；需进入说明页手动「启用」(`setEnabled(true)`) 才会在「我的」出现入口，可随时关闭（保留数据）或关闭并重置。
- **可插拔媒体源**：`MediaSourceProvider` 接口（`parse` / `check`）+ `MediaSourceRegistry`；内置 `DirectLinkProvider`（直链，逐行 `标题|地址`）、`HlsLinkProvider`（m3u8）、`LocalFileProvider`（本地 `file://`）。播放器核心不出现任何站点逻辑；不提供抓取/盗播/绕过能力；未知类型可通过 `MediaSourceRegistry.register()` 扩展。
- **播放器**：`HiddenPlayerController` 封装 `@kit.MediaKit` AVPlayer：`createAVPlayer`、`surfaceId`（XComponent `SURFACE`）、`url`、`prepare/play/pause/reset/seek(SEEK_CLOSEST)/setSpeed/setVolume`、`on('stateChange'|'timeUpdate'|'durationUpdate'|'error')`；`attachSubtitle` 在运行期支持 `addSubtitleFromFd` 时挂载外部字幕（未验证）。播放历史、续播位置（`rememberPosition`）、倍速、音量由 `HiddenMediaStore` 独立保存；错误与重试在 `HiddenPlayerPage` 展示；横竖屏切换调用 `window.setPreferredOrientation`。
- **隔离**：所有数据在独立 Preferences 文件；HAR 单独模块、单独依赖，`entry` 仅通过 `hidden_media` 包名导入导出组件。

## 4. 上游同步设计

- `main` 分支保持上游纯净（本次新增工作全部在 `harmony` 分支）。
- 上游文件（`app/`、根构建文件）零改动；鸿蒙新增内容仅位于 `shared/`、`harmony/`、`docs/`（新增文件）与根交接文档。
- 同步步骤见 `docs/upstream-sync.md`。

## 5. 已确定、不得擅自更改的设计决策

1. 鸿蒙 UI 只用 ArkTS + ArkUI，不引入 Compose / Jetpack。
2. 共享层使用 CPF Kotlin `2.2.21-1.3.0` + akinterop `1.2.0`；`shared/` 为独立 Gradle 构建，不并入上游根构建。
3. 网络、存储、登录 WebView、AVPlayer、文件/相册由 ArkTS 实现；Kotlin 只做纯业务与协议逻辑。
4. FFI 边界只使用基本类型 + JSON 字符串；`PexiovCore` 为唯一门面类。
5. 隐藏媒体为独立 HAR、独立 Preferences 文件，与 Pixiv 数据零共享。
6. 不实现未授权抓取、盗播、付费/访问控制绕过、年龄验证绕过；不把成人内容写入普通推荐/搜索。
7. 不提交任何 Token / Cookie / API Key；敏感值只存 Asset Store。
