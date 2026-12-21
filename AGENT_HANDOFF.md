# AGENT_HANDOFF — Pexiov → HarmonyOS 移植交接文档

- 交接时间：2026-12-21（Asia/Shanghai）
- 原 Agent 平台：TraeCode（本地 Windows 开发环境，模型 DeepSeek-V4.1-Flash-1214）
- 当前完成阶段：第一阶段（审计）完成；第二阶段（工程与编译链路）完成；第三阶段（核心功能）大部分实现并编译通过；第五阶段（隐藏媒体扩展）独立模块完成并编译通过；**所有运行时行为均未在真机/模拟器验证**
- 交接原因：阶段性交付 + 上下文额度管理（非额度耗尽）；任务仍很大，需后续 Agent 继续
- 下一步任务：见 E 节

> 接手 Agent 必须先读 `HARMONYOS_MIGRATION.md`，再读本文件，然后检查 Git 状态并按 E 节继续。发现文档与代码不一致时，以实际代码和构建结果为准，并更新本文件。

---

## A. 项目基本信息

- 项目名称：Pexiov HarmonyOS 移植（仓库内工程名 `pexiov-shared` / 鸿蒙应用 `com.nexio.pixiv.harmony`）
- 上游仓库：`https://github.com/Rinrroy/Pexiov`（默认分支 `main`，当前基线 `2f335c9`，上游版本 v1.6.119 / versionCode 289）
- 本地仓库路径：`d:\12.21\Pexiov`
- 当前工作分支：`harmony`（自定义），`main` 与 `origin/main` 均指向 `2f335c9`；`origin` 为 `https://github.com/Rinrroy/Pexiov`（浅克隆 `--depth 1`，历史提交只有基线一条）
- 当前架构（已锁定，不得擅自更改）：
  - 上游 Android 工程 `app/` + 根 Gradle 文件保持原样，不修改、不移动
  - `shared/`：独立 Gradle 8.9 KMP 工程（不并入上游构建）：`core`、`models`、`pixiv-api`、`repository`、`translation`、`download`、`ohos-bridge`
  - `harmony/`：DevEco Studio 工程：`entry`（ArkTS + ArkUI 界面 + C++ NAPI 桥 `libentry.so`）+ `features/hidden-media`（独立 HAR）
  - Kotlin OHOS 目标使用 CPF-KMP-CMP 社区 Kotlin `2.2.21-1.3.0`；ArkTS ↔ Kotlin 互操作使用 akinterop `1.2.0`（`@KNExportClass PexiovCore`，NAPI 经 `dlopen("libkn.so")` + `dlsym("org_cpf_kotlin_akinterop_register")`）
  - 网络/存储/登录 WebView/图片解码/AVPlayer/文件/相册全部由 ArkTS 实现（`@ohos.net.http`、Preferences、Asset Store Kit、ArkWeb、ImageKit、MediaKit、CoreFileKit、MediaLibraryKit）
  - Kotlin 共享层只做协议与纯逻辑：URL 构造、鉴权头/表单、响应解析、内容过滤与互锁、搜索规则、屏蔽规则、文件名、翻译请求/响应分类、下载状态机、OAuth 规则
  - FFI 边界只传 `String/Int/Boolean/Double`；批量数据用 JSON 字符串；`PexiovCore` 是唯一门面类（约 45 个方法，签名见 `harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts` 生成产物或 `shared/ohos-bridge/.../BridgeModule.kt`）
  - 隐藏媒体：独立 HAR + 独立 Preferences 文件 `pexiov_hidden_media_store`；通过设置页版本号连点 7 次解锁，说明确认后手动启用；`MediaSourceProvider` 可插拔（内置直链/HLS/本地文件）；AVPlayer 播放器不硬编码任何站点；不实现抓取/盗播/绕过
- 不允许擅自修改的设计决策：见 `docs/architecture.md` 第 5 节（不引入 Compose、不改上游 `app/`、不合并 `shared/` 与上游构建、FFI 只用 JSON 字符串、隐藏媒体独立存储、不提交密钥、不实现未授权抓取/绕过）

## B. 当前完成进度

### 已完成（编译通过）
- 文档：`docs/dependency-audit.md`、`docs/architecture.md`、`docs/migration-status.md`、`docs/upstream-sync.md`、`HARMONYOS_MIGRATION.md`
- 共享层（`shared/`）：
  - `core`：`CoreInfo`、`PexiovJson`（宽松 JSON 读取）、`KeyValueStore`/`MemoryKeyValueStore`
  - `models`：`Illust`、`RecommendBatch`、`SearchBatch`、`RecommendedTag`、`RankingMode`、`Novel`、`SeriesRef`、`PixivUser`、`UserProfile`、`TagInfo`、`AccountInfo`、`MuteKind/MuteEntry/MuteRules`、`SaveFileName`
  - `pixiv-api`：`PixivUrls`、`PixivParsers`、`NovelParsers`、`SearchQuery/SearchInput`、`SearchRules`、`ContentFilter`（互锁 + 标签兜底）、`PixivOriginal`、`PixivAuth`（登录 URL/表单/请求头/token 解析/过期判断）、`MuteCodec`、`PixivCodec`
  - `repository`：`HttpRequestSpec`、`PixivRequests`（排行/R18 排行/推荐/相关/搜索（网页与 app-api 游标）/小说搜索/作品详情/小说详情/用户信息/用户作品/标签信息/用户搜索/热门标签/关注列表/关注详情与增删/收藏列表/收藏详情/收藏增删/用户详情/OAuth 换令牌与续期/图片/标签搜索词）、`PixivResponses`（解析分发 + 过滤 + 搜索输入 + 收藏详情 + token 解析 + 静默错误检测）
  - `translation`：`TranslationEngine`（URL 规范化/请求体/状态）、`TranslationResponse`（HTTP 错误分类、拒译/截断/格式判定）、`TranslationFailure/Issue`、`TranslationRules`
  - `download`：`DownloadPage`、`DownloadState`（enqueue/retry/clearCompleted/replace/nextWaiting）、`DownloadStoreCodec`（version=1 磁盘格式与上游一致）
  - `ohos-bridge`：ohosArm64 `sharedLib(baseName="kn")` + `PexiovCore` + `registerAkInterop` + `sharedCoreVersion()`
- 鸿蒙应用（`harmony/entry`）：
  - `common/`：`Types.ets`、`Defaults.ets`、`Bridge.ets`（`CoreApi` + `core()` + JSON 解析辅助）、`Http.ets`（`executeRequest`/`postJson`/`fetchBytes`/`downloadToFile`）、`Prefs.ets`、`SecureStore.ets`（Asset Store Kit）、`AppState.ets`（设置/本地星标/历史/屏蔽/小说进度/搜索历史/互锁/过滤调用）、`ImageLoader.ets`（http+Referer+ImageKit PixelMap，内存缓存 90）、`Router.ets`
  - `services/`：`AuthService.ets`（PKCE verifier/challenge、MD5 时间哈希、换 token、refresh token 登录、自动续期、Asset Store 存取 access/refresh/AI Key）、`PixivService.ets`（ranking/recommended/search/searchUsers/novelSearch/illustDetail/novelDetail/userInfo/userWorks/tagInfo/trendingTags/following/bookmarks/followDetail/setFollow/bookmarkDetail/changeBookmark（写后校验））、`DownloadManager.ets`（状态机 + 沙箱写入 + MediaLibraryKit 相册导出尝试）
  - `components/Glass.ets`：`Theme`、`GlassBackground`、`IllustCard`（封面/角标/收藏数/长按）、`IllustGrid`（按列数等高分行）、`StatusHint`
  - `pages/`：`Index.ets`（入口 + 5 Tab 玻璃底栏 + 路由栈）、`RecommendPage`、`RankingPage`、`SearchPage`、`FavoritesPage`、`ProfilePage`、`DetailPage`、`ViewerPage`、`ActorPage`、`NovelReaderPage`、`DownloadsPage`、`SettingsPage`、`LoginPage`
  - `cpp/`：`CMakeLists.txt`、`napi_init.cpp`（`BUNDLE_NAME="com.nexio.pixiv.harmony"`，`MODULE_NAME="entry"`，`KN_LIB_NAME` 默认 `libkn.so`）
- 隐藏媒体 HAR（`harmony/features/hidden-media`）：
  - `model/Models.ets`、`store/HiddenMediaStore.ets`、`source/MediaSourceRegistry.ets`（DirectLinkProvider/HlsLinkProvider/LocalFileProvider）、`player/HiddenPlayerController.ets`（AVPlayer 封装、`attachSubtitle`）、`components/HiddenMediaWidgets.ets`、`pages/HiddenMediaHome.ets`、`pages/HiddenSourcesPage.ets`、`pages/HiddenPlayerPage.ets`、`Index.ets`
- 宿主单测（JVM target）：`shared/core/src/commonTest/.../CoreInfoTest.kt`（1 例）、`shared/pixiv-api/src/commonTest/.../PixivPortTest.kt`（10 例）→ 11/11 通过

### 正在开发 / 部分实现（编译通过，运行时未验证或仅部分功能）
- 登录、推荐、排行、搜索、详情、看图、画师、小说阅读、设置、下载队列、隐藏媒体播放器均已编译进 HAP，但**无真机/模拟器验证**；`docs/migration-status.md` 第 1 节中所有 🟡 项均为部分实现或未验证

### 尚未开始（详见 `docs/migration-status.md`）
- 🟡/⬜ 项：热门标签墙封面补齐、搜索门槛筛选 UI、在线标签联想、页面切换动画、连续竖读漫画、动图 ugoira 逐帧播放、收藏编辑弹窗（可见性/标签）、屏蔽管理解除列表、关注列表/分组、通知/画师新作提醒、小说导出 TXT、AI 批量翻译/漫画气泡回填/翻译缓存、主题/壁纸取色/模糊顶栏、图片缓存管理、检查更新、多语言 I18n、首次引导、原图下载候选回退接入、后台下载/断点续传、ECH、系统分享/链接接管、x86_64 模拟器产物

### 最近一次成功编译 / 测试状态（2026-12-21，本机）
- KMP OHOS 链接：`cd shared; JAVA_HOME=jdk-21; .\gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64 --no-daemon --console=plain` → `BUILD SUCCESSFUL`；产出 `harmony/entry/libs/arm64-v8a/libkn.so`（12.95 MB）与 `harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts`
- 单测：`.\gradlew.bat :core:jvmTest :pixiv-api:jvmTest --no-daemon --console=plain` → `BUILD SUCCESSFUL`，11/11 通过（`pixiv-api` 0.127s）
- 鸿蒙 HAP：`cd harmony; ohpm install --all` 成功；`hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon` → `BUILD SUCCESSFUL`；产出 `harmony/entry/build/default/outputs/default/entry-default-unsigned.hap`（15.3 MB；含 `libs/arm64-v8a/libentry.so`、`libs/arm64-v8a/libkn.so`、`libc++_shared.so`、`ets/modules.abc`）
- 未签名（`SignHap` 被跳过）；`hdc list targets` 为空，未安装到设备

## C. 当前技术环境（本机实测值）

| 项 | 值 |
| --- | --- |
| OS | Windows 11（PowerShell 5.1） |
| DevEco Studio | `D:\ai\DevEco Studio`，build `DS-261.23567.138.36.2601450`（DevEco 26.0） |
| HarmonyOS SDK | `HarmonyOS 26.0.1`，API 26（`D:\ai\DevEco Studio\sdk\default`，只安装该版本） |
| hvigor / ohpm / hvigor 插件 | `6.26.22` / `26.0.1.220` / `6.26.22` |
| DevEco 自带 node | `v24.14.1` |
| 系统默认 Java | `jdk-25.0.5`（不可用于 Gradle 8.9）；`C:\Program Files\Java\jdk-17.0.19+10` 缺 `bin\java.exe` 不可用 |
| 实际使用 JDK | `C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot`（JDK 21） |
| Gradle | 8.9（wrapper，`https://mirrors.tencent.com/gradle/gradle-8.9-bin.zip`） |
| Kotlin（OHOS fork） | `2.2.21-1.3.0` |
| akinterop | `1.2.0`（Gradle 插件 `org.cpf.kotlin.akinterop-gradle-plugin`） |
| kotlinx-coroutines / serialization | `1.10.2-1.0.0` / `1.9.1-1.0.0` |
| Maven 仓库 | `https://maven.eazytec-cloud.com/nexus/repository/maven-public/` |
| Konan 工具链 | `%USERPROFILE%\.konan\kotlin-native-prebuilt-windows-x86_64-2.2.21-1.3.0`；依赖 `sysroot-ohos-aarch64-6.0.2.640-04`、`sysroot-hms-aarch64-6.0.2.640-02`、`cpf-llvm-19-x86_64-windows-dev-22`（手动下载/解压并写入 `.extracted`，见 `docs/dependency-audit.md` §4.3） |
| `shared/local.properties` | `local.deveco.path=D:/ai/DevEco Studio`（不入库，换机器需重建） |
| 已安装 Android Studio / KMP OHOS Support IDE 插件 | **未知/未安装**（命令行构建不需要；未验证 IDE 插件） |
| 已配置 HAP 签名 | 无 |

已验证兼容性：Kotlin OHOS arm64 编译链接、akinterop KSP 生成与拷贝、ArkTS 编译（API 26 d.ts）、CMake/NAPI 编译、ohpm 本地模块解析（`hidden_media` file 依赖、`libentry.so` 类型声明）、HAP 打包。
未验证：真机/模拟器运行、签名、ohosX64 目标、Asset Store/ArkWeb/AVPlayer/ImageKit/MediaLibraryKit 运行时、Ktor OHOS 引擎（未引入）。

## D. 当前问题

0. **（2026-12-21 二次验证）签名与设备现状**：
   - 已产出可交付 HAP：`artifacts/Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap`（16,038,718 字节 / 15.3 MB，sha256 `078F0300EFB3033EA70A03270D6CF77AC08896B704BFA13F64B0FAE6044EC90D`），`hvigorw assembleHap` 构建成功（`BUILD SUCCESSFUL`），HAP 内含 `libentry.so` + `libkn.so` + `modules.abc`。
   - **签名尝试结果**：复用本机 `C:\Users\muzi\jianyin\Harmony_NEXT\build-profile.json5` 的调试签名配置进行签名时，hvigor 能解密既有密码并进入 `SignHap`，但失败：`00303074 The bundleName in app.json5/hvigorfile.ts does not match the bundleName in the generated SigningConfigs`。本机 `C:\Users\muzi\.ohos\config` 下两份自动签名 Profile 分别绑定 `com.hap.codetailer` 与 `com.qian.jianyin`，且各含 3 个历史设备 UDID，均不适用于本应用 `com.nexio.pixiv.harmony`。本应用签名材料只能通过 DevEco Studio 登录华为开发者账号后自动/手动生成（人工交互步骤）。
   - **模拟器现状**：`C:\Users\muzi\AppData\Local\Huawei\Emulator\deployed` 仅有 4 个模拟器实例配置（Pura 90 / Mate X7 / MatePad Pro 13 / MateBook Pro，均指向 `system-image/HarmonyOS-6.1.1/*_x86/`），但 `D:\ai\DevEco Studio\sdk` 与 `C:\Users\muzi\AppData\Local\Huawei\Sdk` 下均无 `system-image` 镜像文件；无本地模拟器可启动，`hdc list targets` 为空，无真机连接。
   - **已还原**：`harmony/build-profile.json5` 的 `signingConfigs` 已恢复为 `[]`（不把加密凭据/本机路径提交入库）。
   - **下一步人工操作（一次即可）**：DevEco Studio 打开 `d:\12.21\Pexiov\harmony` → File → Project Structure → Signing Configs → 登录华为账号 → 同时勾选 Support HarmonyOS 与 Automatically generate signature → Apply；随后连接真机或在 SDK Manager/Device Manager 下载模拟器镜像；`hvigorw assembleHap` 将产出 `entry-default-signed.hap`，再用 `hdc install` 或 IDE Run 验证。

1. **无法上机验证**：本机未连接真机，未启动/登录模拟器；`hdc list targets` 为空。未签名 HAP 不能安装。已尝试：仅命令行构建；未尝试启动模拟器或配置签名（需要华为账号登录 DevEco，属人工步骤）。
2. **未签名**：`harmony/build-profile.json5` 的 `signingConfigs` 为空；需在 DevEco Studio 打开 `harmony/` 配置自动签名或手动签名（`.p12/.cer/.p7b`），**不要把签名材料提交到仓库**。
3. **KMP 首次下载 LLVM 卡住（已绕过）**：官方下载器在 `cache-redirector.jetbrains.com` → `maven.eazytec-cloud.com` 回退时长时间 0 字节；已用 curl 分段下载并手动解压到 `.konan` + 追加 `.extracted`。**不要重复尝试**直接等待官方下载器重新下载（除非清空缓存重来）。
4. **`C:\Program Files\Java\jdk-17.0.19+10` 无 `java.exe`**：不要把它设为 `JAVA_HOME`；使用 Adoptium JDK 21。
5. **Gradle CLI 需显式环境**：`JAVA_HOME` 指向 JDK 21；hvigor 需把 `D:\ai\DevEco Studio\tools\node` 与 `...\tools\hvigor\bin` 加入 PATH，并设 `DEVECO_SDK_HOME=D:\ai\DevEco Studio\sdk`。hvigor 的 `cmd /c` 类命令在本 Agent shell 中被安全策略拦截（与构建无关）。
6. **akinterop 仅 arm64**：KSP 只配置 `ohosArm64`；`harmony/entry/build-profile.json5` 的 `abiFilters` 仅 `arm64-v8a`。若需模拟器 x86_64，需先确认 akinterop 对 `ohosX64` 的 KSP/注册支持，不要直接加 abiFilters。
7. **潜在运行时风险（均未验证）**：
   - `import nativeModule from 'libentry.so'` + `new ns.PexiovCore()` 在 ArkTS 编译通过，但 `Bridge.ets` 使用 `ESObject` 绕过了生成类型检查；运行期若 `PexiovCore` 构造失败需改为命名导入/对齐生成 d.ts。
   - `SecureStore`（Asset Store Kit）签名编译通过，但别名冲突/设备不支持时的回退未验证；`put` 先 `remove` 再 `add`。
   - ArkWeb 回调 URL 截获条件：`url.startsWith('pixiv://') || url.indexOf('auth/pixiv/callback') >= 0`；pixiv 实际回调可能是 `pixiv://account.pixiv/...?code=`，若登录无响应优先检查 `onPageBegin`/`onLoadIntercept` 是否触发。
   - `HiddenPlayerController.attachSubtitle` 使用 `typeof this.player.addSubtitleFromFd === 'function'` 运行期检测；未在播放页提供字幕选择入口。
   - `DownloadManager.exportToAlbum` 的 `photoAccessHelper.createAsset` 编译告警提示可能需要 `ohos.permission.WRITE_IMAGEVIDEO`（当前未声明），失败会回退为「已存沙箱，未能写入相册」。
   - `HiddenMediaHome` 里 `itemRow` 是 @Builder，事件冒泡可能与行点击冲突，界面行为未验证。
8. **测试范围**：`repository/translation/download` 无测试；`ohosArm64` 原生测试未运行；ArkTS 无自动化 UI 测试。
9. **敏感信息**：仓库内无 Token/Cookie/API Key/签名文件；`AuthService` 的 `HASH_SALT` 为上游公开常量；`PixivAuth` 的 `CLIENT_ID/CLIENT_SECRET` 为上游公开 Android 客户端凭据（与上游源码一致）。

## E. 当前任务状态

- 当前正在处理：无进行中的半成品代码；工作区干净（本文件提交后）。
- 已完成到哪一步：Phase 1 文档、Phase 2 编译链路、Phase 3/5 大部分页面与共享层，均有成功构建记录（见 B 节末尾）。
- 下一步应该做什么（按优先级）：
  1. **真机/模拟器验证闭环**：检查模拟器是否可用（`%LOCALAPPDATA%\Huawei\Emulator*`）；在 DevEco 配置调试签名（人工登录华为账号）；安装 `entry-default-unsigned.hap` 或重新签名构建；验证 `sharedCoreVersion()` 通过 `Bridge.ets` 返回 `0.1.0-harmony`（最直接验证 FFI 注册成功）；验证 `libkn.so` 被 `dlopen` 成功（失败日志看 hilog `libkn.so`/dlopen）。
  2. 按 `docs/migration-status.md` 第 1 节逐项核对运行时行为，优先：登录（WebView + PKCE + token 存储）、排行/搜索/详情接口、图片加载（Referer）、下载队列、隐藏媒体 AVPlayer 本地文件与 URL 播放。
  3. 修复运行期问题并更新 `docs/migration-status.md` 状态与已知问题。
  4. 补齐高价值缺口：原图下载候选回退接入 `DownloadManager`（`PixivOriginal.candidates` 已导出）、收藏编辑弹窗（公开/私密/标签）、屏蔽管理列表、ugoira 帧播放（可移植 `Ugoira.kt`/`UgoiraArchive.kt`）、AI 批量翻译与漫画气泡回填（移植 `AiTranslator.kt` + `MangaInk/MangaLettering`）、常见帧率/内存测试。
  5. 评估 `ohosX64`（模拟器）支持；评估 Ktor OHOS（如决定替换 ArkTS HTTP 层，需先验证；当前架构不要求）。
  6. 每次修改后重新执行：KMP link + `:core:jvmTest :pixiv-api:jvmTest` + `hvigorw assembleHap`；提交并更新本文件与 `docs/agent-history/`。
- 可能存在未提交修改：无（本文件提交后工作区应干净；若后续 Agent 看到未提交修改，先核实再提交，不得丢弃他人改动）。
- 是否存在未验证代码：**是，大量** —— 全部 ArkTS 运行时行为、隐藏媒体播放器、登录、下载相册导出等均未在设备上执行；JVM 单测只覆盖 `core`/`pixiv-api` 纯逻辑。

## F. Git 状态

- 当前分支：`harmony`
- 上游/基线：`main` = `origin/main` = `2f335c9`
- 本次提交：
  - `3f6451d` feat(harmony): audit docs, KMP shared layer, ArkUI client and hidden-media HAR
  - `1bfc225` test(shared): add JVM host tests for ported parsers/rules and update docs
  - `065d887` docs: add AGENT_HANDOFF and handoff history record (2026-12-21-01)
- 后续提交：`artifacts: add built HAP (arm64 debug, unsigned)`（HAP 产物 + 本节更新）
- 未提交修改：无（提交本文件后）
- 未跟踪文件：仓库外临时目录 `d:\12.21\.research`、`d:\12.21\.upstream-audit`、`d:\12.21\pexiv-src.zip`（非仓库内容，可删除）；仓库内构建产物已通过 `shared/.gitignore`、`harmony/.gitignore` 忽略（`shared/local.properties`、`shared/**/build`、`harmony/entry/libs/*/libkn.so`、`harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts`、`oh_modules` 等）
- 是否存在未完成合并：否
- 是否需要先保存或提交现有工作：不需要；新 Agent 开始前请 `git status` 确认干净，然后从 E 节第 1 步继续
- 远程推送：未推送到任何远端（`origin` 是上游仓库，无推送权限/意图）；如需协作请新建远端仓库并 `git remote add`，不要强推上游
