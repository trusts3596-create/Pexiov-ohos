# Pexiov 移植依赖与代码审计（第一阶段交付）

- 审计对象：`https://github.com/Rinrroy/Pexiov`，分支 `main`，提交 `2f335c9`（v1.6.119 / versionCode 289）
- 审计日期：2026-12-21
- 审计方式：完整阅读仓库目录、Gradle 配置、全部 Kotlin 文件，并按 Android 依赖导入逐文件分类。
- 本文件只记录**已核实的事实**；未验证的能力明确标为「未验证」。

## 1. 上游工程概况

| 项目 | 值 |
| --- | --- |
| 工程名 | `NexioPixiv` |
| 包名 | `com.nexio.pixiv` |
| 语言 | Kotlin（158 个 `.kt` 文件，共 30,739 行） |
| UI | Jetpack Compose + NexioUI 0.1.13-pexiov1 + SoftGlass 0.1.11（液态玻璃） + Miuix PullToRefresh |
| AGP | 9.5.3 |
| Kotlin | 2.5.0（官方版） |
| compileSdk / minSdk / targetSdk | 37.2 / 33 / 37 |
| 构建入口 | 根 `settings.gradle.kts` 仅 `include(":app")`；根 `build.gradle.kts` 引用 `libs.plugins.*` |
| 依赖（`gradle/libs.versions.toml`） | AndroidX Core/Activity/Lifecycle、Compose BOM 2026.12.00、Material3、Material Icons、NexioUI、SoftGlass、OkHttp 4.12.0、Gson 2.15.0、Coil 2.7.0、Palette 1.0.0、kotlinx-datetime 0.8.0、Miuix 0.9.5-beta03、JUnit 4.13.2 |
| 特殊构建要求 | NexioUI 使用本地补丁版本 `0.1.13-pexiov1`，需先运行 `tools/build-nexioui-patch.sh` 发布到 mavenLocal，否则 Gradle 构建直接失败（`settings.gradle.kts` 显式约束） |

### 1.1 源码分包结构

- `com/nexio/pixiv/data/`：业务数据层与纯逻辑（模型、解析器、URL 构建、设置存取、下载队列、AI 翻译、认证、收藏接口等，约 70 个文件）
- `com/nexio/pixiv/ui/`：Compose 界面层（`screens/` 约 40 个页面文件，`components/`、`theme/`、`glass/`，依赖 Android Framework / Compose / NexioUI）
- `com/nexio/pixiv/notify/`、`MainActivity.kt`、`PexiovApplication.kt`、`WebViewActivity.kt`、`ProcessTextActivity.kt`：Android 入口与系统集成
- `res/`：Android 资源（图标、主题、`xml` 网络安全配置等）

## 2. 可复用代码分类（KMP 迁移候选）

判定规则：`import android.*` / `import androidx.*` 数量为 0 或极少，且不依赖 Compose 的文件优先迁移。

### 2.1 零 Android 依赖（可直接进入 KMP commonMain，需替换 Gson → kotlinx.serialization）

纯 Kotlin 且 `androidImports = 0` 的文件（共 45 个）主要包括：

| 类别 | 上游文件 | 用途 | 已移植到 |
| --- | --- | --- | --- |
| 模型 | `Illust.kt`、`Novel.kt`、`PixivUser.kt`、`MyProfile.kt`、`PixivisionItem.kt`、`TagInfo.kt`、`AccountInfo.kt`、`HomeTab.kt`、`SearchPeriod.kt` | 数据模型 | `shared/models`、`shared/pixiv-api` |
| 解析器 | `PixivParsers.kt`、`MangaTags.kt`、`MangaLettering.kt`、`MangaInk.kt` | JSON 解析、漫画排版/墨迹算法 | `PixivParsers.kt`、`NovelParsers.kt` 已移植；漫画排版算法未移植（见迁移记录） |
| URL/规则 | `PixivUrls.kt`、`SearchQuery.kt`、`SearchRules.kt`、`ContentFilter.kt`、`MuteRules.kt`、`PixivLink.kt`、`PixivOriginal.kt`、`SaveFileName.kt`、`Ugoira.kt`、`UgoiraArchive.kt`、`BioLinks.kt`、`TranslationRules.kt` | 纯函数规则 | 大部分已移植；`PixivLink`（需 URI 解析）与 `Ugoira` 动图帧逻辑未移植 |
| 翻译 | `TranslationEngine.kt`、`TranslationProgress.kt`、`AiTranslationCache.kt`、`TagAbstractTranslation.kt`、`AiTranslator.kt`（仅 1 处 android import） | AI 翻译请求/响应/错误分类 | `TranslationEngine.kt` 已移植；`AiTranslator.kt` 的批量调度、缓存、漫画逐页翻译未移植 |
| 认证 | `AuthManager.kt`（298 行，含 SharedPreferences/OkHttp/SecureRandom/MessageDigest） | OAuth PKCE 流程 | 纯逻辑拆分移植为 `shared/pixiv-api/Auth.kt`（URL、表单、请求头、响应解析）；存储与网络由 ArkTS 实现 |
| 收藏 | `BookmarkApi.kt`（241 行，0 Android import，OkHttp/Gson） | 收藏分页/详情/写入校验 | 请求构造与解析已移植到 `shared/repository`；分页游标校验逻辑简化（见迁移记录） |
| 其它数据 | `SeriesApi.kt`、`CollectionApi.kt`、`PixivisionApi.kt`、`ArticleHtml.kt`、`FollowFeed.kt`、`FollowingPage.kt`、`DownloadStore.kt`、`CacheStore.kt`、`HistoryStore.kt`、`SeriesStore.kt`、`PrefsKeys.kt`、`AppSettings.kt` 等 | 系列/珍藏册/pixivision/缓存/历史 | `DownloadStore` 的页面模型与编解码已移植；其余待迁移（见 `migration-status.md`） |

### 2.2 少量 Android 依赖（需抽取纯逻辑或改平台实现）

| 上游文件 | Android 依赖 | 处理方式 |
| --- | --- | --- |
| `AuthManager.kt` | SharedPreferences、Base64、MessageDigest、OkHttp、Compose state | 令牌存储 → HarmonyOS Asset Store Kit；PKCE SHA-256/Base64URL → ArkTS `cryptoFramework`；MD5 时间戳哈希 → ArkTS `cryptoFramework`；网络 → `@ohos.net.http`；逻辑 → `shared/pixiv-api/Auth.kt` |
| `AppSettings.kt`、`JsonPrefs.kt`、`SecurePrefs.kt`、`SearchHistory.kt`、`MuteStore.kt`、`FavoritesStore.kt`、`HistoryStore.kt`、`SystemSettings.kt`、`LangSettings.kt`、`NotifySettings.kt`、`AiSettings.kt`、`TagFavorites.kt` | SharedPreferences / EncryptedSharedPreferences | 映射为 HarmonyOS Preferences（主应用 `pexiov_settings` / `pexiov_library`；敏感值走 Asset Store） |
| `PixivRepository.kt`（721 行） | OkHttp Dispatchers.IO | URL 构造、鉴权头规则、响应解析迁移到 `shared/repository` + `shared/pixiv-api`；HTTP 执行改为 ArkTS `@ohos.net.http` |
| `PixivLink.kt` | `android.net.Uri` | 暂未移植（站内链接接管为后续阶段） |
| `UserAgents.kt`、`AppHttp.kt`、`EchTransport.kt`、`EchCheck.kt`、`EchRecord.kt` | OkHttp / 网络 | ECH 直连属于 Android OkHttp 特定实现；HarmonyOS 使用系统网络栈（不支持 ECH 开关，记录为不兼容项） |
| `DownloadQueue.kt`、`DownloadNotify.kt`、`ImageSaver.kt`、`NovelSaver.kt`、`UgoiraLoader.kt`、`ExternalOpen.kt`、`SecurePrefs.kt` | MediaStore、通知、File URI、Bitmap | 下载状态机与命名迁移到 `shared/download`；文件写入/相册导出由 ArkTS 实现（`DownloadManager.ets`） |

### 2.3 Android 专属 UI 与系统集成（不迁移，ArkUI 重写）

- `ui/screens/*`（约 40 个 Compose 页面）、`ui/components/*`、`ui/theme/Theme.kt`、`ui/glass/`、`ui/NexioPixivApp.kt`：全部不进入 KMP，由 ArkUI 原生页面重写。
- `MainActivity.kt`、`PexiovApplication.kt`、`WebViewActivity.kt`、`ProcessTextActivity.kt`、`notify/FollowCheckReceiver.kt`：由 HarmonyOS `EntryAbility`、ArkWeb、页面路由重写或暂不实现。

## 3. 依赖兼容性逐项评估（Android → HarmonyOS）

| 上游依赖 | 用途 | HarmonyOS 兼容性结论 | 替代方案 / 实际采用 |
| --- | --- | --- | --- |
| Jetpack Compose / Material3 | 全部 UI | 不兼容（要求 ArkTS + ArkUI） | ArkUI 原生组件重写（`harmony/entry` 页面 + 自研玻璃样式组件 `Glass.ets`） |
| NexioUI 0.1.13-pexiov1 | 液态玻璃组件库 | 不兼容（Android View/Compose AAR，且需 JitPack + mavenLocal 补丁构建） | ArkUI 自绘半透明卡片、渐变背景、`backdropBlur`、圆角与底部玻璃导航；不追求逐像素复刻 |
| SoftGlass 0.1.11 | 玻璃模糊引擎 | 不兼容 | ArkUI `backdropBlur` / 半透明叠层 |
| Miuix PullToRefresh | 下拉刷新 | 不兼容 | 列表顶部「刷新」按钮 + 上拉加载更多（未实现系统级下拉动画） |
| Coil 2.7.0 | 图片加载与缓存 | 不兼容 | ArkTS `@ohos.net.http` 取字节（带 Referer）+ `@kit.ImageKit` PixelMap 解码 + 内存 LRU（`ImageLoader.ets`，上限 90 张） |
| androidx.palette | 壁纸取色 | 不兼容 | 未实现（后续可用 PixelMap 取色算法或暂不做） |
| OkHttp 4.12.0 | HTTP | 不兼容（JVM/Android） | `@ohos.net.http`（`Http.ets`）；请求构造/解析在 KMP 共享层 |
| Gson 2.15.0 | JSON | 不可用于 KMP native | `kotlinx.serialization-json` 1.9.1-1.0.0（CPF 鸿蒙适配版），解析语义保持宽松兼容 |
| kotlinx-datetime 0.8.0 | 日期 | 可替换 | 纯字符串截取即可处理上游 `createDateLabel`；未引入 datetime 依赖 |
| AndroidX Lifecycle / ViewModel | 状态管理 | 不兼容 | ArkUI `@State` + 单例状态类（`AppState.ets`、`AuthService.ets`） |
| WebView（android.webkit） | 登录授权 | 不兼容 | `@kit.ArkWeb` `Web` 组件 + `onPageBegin` 截获 `pixiv://` 回调 |
| SharedPreferences / EncryptedSharedPreferences | 设置与密钥 | 不兼容 | `@kit.ArkData` Preferences（普通设置）；`@kit.AssetStoreKit`（令牌与 AI Key） |
| Toast / 通知 / MediaStore | 系统集成 | 不兼容 | `promptAction.showToast`、`@kit.MediaLibraryKit` 相册导出（需权限）、后台下载未实现 |
| JUnit 4 | 单测 | 仅 JVM | 共享层测试写为 `commonTest`；本机无鸿蒙设备，测试仅编译未执行（见第 5 节） |
| ECH（OkHttp 自定义传输） | 免代理直连 | 不兼容 | 不实现；HarmonyOS 走系统网络栈与系统代理/VPN 设置，记录为不兼容项 |

## 4. KMP 鸿蒙工具链验证

### 4.1 调研结论（来源：CPF-KMP-CMP 官方文档仓 `atomgit.com/CPF-KMP-CMP/docs`、`akinterop` v1.2.0 源码、`kmp-cmp-example` 示例）

- Kotlin 上游无官方 `ohosArm64()/ohosX64()` 目标；需使用 CPF-KMP-CMP 社区发布版 Kotlin：
  - `org.jetbrains.kotlin:kotlin-gradle-plugin:2.2.21-1.3.0`
  - 对应 Konan 预构建包 `kotlin-native-prebuilt-2.2.21-1.3.0-windows-x86_64.zip`
  - 仓库：`https://maven.eazytec-cloud.com/nexus/repository/maven-public/`
- ArkTS ↔ Kotlin 互操作使用 `akinterop` v1.2.0：
  - Gradle 插件 `org.cpf.kotlin.akinterop-gradle-plugin:1.2.0`（自动应用 KSP、注入 runtime/annotation/ksp 依赖、拷贝 `libkn.so` 与 `ffi_export.d.ts`）
  - Android Studio 插件 `KMP OHOS Support`（IDE 辅助：模板、设备、调试；**命令行构建不需要安装**，本次未安装 Android Studio 也未使用该 IDE 插件）
  - 互操作走 NAPI：ArkTS `import nativeModule from 'libentry.so'` → C++ 桥 `dlopen("libkn.so")` → `dlsym("org_cpf_kotlin_akinterop_register")` → Kotlin `registerKNExports`。
- 鸿蒙适配三方库（已核实存在）：`kotlinx-coroutines-core 1.10.2-1.0.0`、`kotlinx-serialization-json 1.9.1-1.0.0`、`ktor 3.3.3-1.2.0`、`okio 3.16.4-1.0.0`、`kotlinx-datetime 0.7.1-1.0.0` 等。本次只引入 coroutines 与 serialization；Ktor 未引入（见架构决策）。

### 4.2 本机实测环境

| 组件 | 实际值 |
| --- | --- |
| DevEco Studio | `D:\ai\DevEco Studio`，build `DS-261.23567.138.36.2601450` |
| HarmonyOS SDK | `HarmonyOS 26.0.1`，API 26，`D:\ai\DevEco Studio\sdk\default`（只安装了 API 26） |
| hvigor / ohpm | `6.26.22` / `26.0.1.220` |
| 自带 Node | `v24.14.1`（`D:\ai\DevEco Studio\tools\node`） |
| 系统 Java | 默认 `jdk-25.0.5`（Gradle 8.9 不支持）；`C:\Program Files\Java\jdk-17.0.19+10` 缺少 `bin/java.exe` 不可用；改用 `C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot`（JDK 21）构建成功 |
| Gradle | 8.9（wrapper，`https://mirrors.tencent.com/gradle/gradle-8.9-bin.zip`） |
| Kotlin (OHOS) | `2.2.21-1.3.0` |
| akinterop | `1.2.0` |
| coroutines / serialization | `1.10.2-1.0.0` / `1.9.1-1.0.0` |

### 4.3 实测过程与踩坑记录

1. **GitHub 克隆不稳定**：`git clone` 首次 `curl 56 Recv failure`，重试加 `-c http.version=HTTP/1.1` 后成功（浅克隆 `--depth 1`）。
2. **Konan LLVM 工具链下载卡住**：Kotlin/Native 首次编译需下载 `cpf-llvm-19-x86_64-windows-dev-22.zip`（825,940,926 字节，解压后约 2GB+）以及两个 OHOS/HMS sysroot。官方下载器从 `cache-redirector.jetbrains.com` 回退到 `maven.eazytec-cloud.com` 时长时间停在 0 字节。
   - 解决：用 `curl` 分段并行（12 段 Range）从 `https://maven.eazytec-cloud.com/nexus/repository/file-storage/llvm/cpf-llvm-19-x86_64-windows-dev-22.zip` 下载；校验总字节数一致后解压到 `%USERPROFILE%\.konan\dependencies\cpf-llvm-19-x86_64-windows-dev-22`，并在 `%USERPROFILE%\.konan\dependencies\.extracted` 追加同名记录。随后 Gradle 正常识别并继续。
   - 该工具链不能替换为 DevEco SDK 自带的 LLVM：`konan.properties` 使用 CPF 补丁参数（`-mllvm -enable-kotlin-stub-generator=true`、`-mllvm -aarch64-mark-kotlin-function=true` 等），官方 LLVM 不支持。
3. **Gradle 插件解析**：无需 Android Studio，Gradle CLI 可直接从 eazytec 仓库解析 CPF 插件与 akinterop 插件。
4. **KSP/akinterop 限制**：KSP 只对 `ohosArm64` 生效（`kspOhosArm64` 配置），本次只产出 `arm64-v8a` 的 `libkn.so`；`ohosX64` 目标已写入库模块构建脚本但未用于桥接产物，模拟器(x86_64)产物未验证。
5. **首次编译结果**：`.\gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64 --no-daemon --console=plain` → `BUILD SUCCESSFUL in 1m 15s`，产出：
   - `harmony/entry/libs/arm64-v8a/libkn.so`（12.95 MB）
   - `harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts`（akinterop 自动生成的 ArkTS 类型声明）
   - 编译过程中仅出现 C++ 初始化顺序告警（`-Wreorder` 等，来自 akinterop 生成的胶水代码），无错误。
6. **hvigor 构建（API 26 SDK）**：`hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon` → `BUILD SUCCESSFUL`，产出 `harmony/entry/build/default/outputs/default/entry-default-unsigned.hap`（15.3 MB），包内含 `libs/arm64-v8a/libentry.so`（NAPI 桥）、`libs/arm64-v8a/libkn.so`、`ets/modules.abc`。未配置签名，`SignHap` 被跳过。
7. **未验证项**：无 HarmonyOS 真机/模拟器连接（`hdc list targets` 为空），未安装运行；未做签名；`@ohos` API 行为、AVPlayer、WebView 登录、Asset Store 等在运行时表现均未实测。
8. **宿主侧单元测试**：为在不依赖设备的情况下验证移植逻辑，`core/models/pixiv-api/repository/translation/download` 额外声明了 `jvm()` 目标（`ohos-bridge` 仅 `ohosArm64`）。`.\gradlew.bat :core:jvmTest :pixiv-api:jvmTest --no-daemon --console=plain` → `BUILD SUCCESSFUL`：`pixiv-api` 10 个用例（网页排行解析、app-api 批量+游标、网页详情含 null 系列与标签译文、URL 构建、搜索输入/规则、内容过滤互锁+屏蔽、文件名、OAuth 表单/请求头/token 解析、原图候选、非法 JSON 容错）与 `core` 1 个用例全部通过，0 失败；首轮运行发现 3 处测试期望值与上游实际语义不符（网页排行不带 xRestrict、非法字符替换为下划线、120 秒过期窗口），已修正测试期望，移植代码行为与上游一致。

## 5. 结论

- 工具链可行性：**已证实**（Kotlin/Native OHOS 目标可编译出 `libkn.so`，ArkTS 侧可编译进 HAP，且 `libkn.so` 已打包进 HAP；纯逻辑 JVM 单测 11/11 通过）。
- 迁移策略：Kotlin 共享层保留全部纯业务规则（URL、解析、过滤、搜索规则、翻译请求/响应、下载状态机、OAuth 规则），ArkTS 负责 UI 与平台能力（HTTP、存储、WebView、AVPlayer、文件、相册）。该划分与上游 `data/` 纯函数可单测的设计一致，避免为 KMP 强行保留 OkHttp/Gson/Android API。
- 未完成与不兼容项统一记录在 `docs/migration-status.md`，交接信息见根目录 `AGENT_HANDOFF.md`。
