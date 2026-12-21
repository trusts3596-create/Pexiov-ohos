# AGENT_HANDOFF — Pexiov → HarmonyOS 移植交接文档

- 交接时间：2026-12-21（Asia/Shanghai）
- 原 Agent 平台：TraeCode（本地 Windows 开发环境，模型 DeepSeek-V4.1-Flash-1214）
- 当前完成阶段（2026-12-21 20:55 更新）：**已签名 HAP 已产出；已在本机 Pura 90 模拟器安装成功、启动成功、首页（推荐 Tab）正常渲染**；FFI 调用/接口数据/登录/详情等业务运行时尚未验证
- 交接原因：阶段性交付 + 用户切换 Agent；任务仍很大，需后续 Agent 继续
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
- **2026-12-21 20:54（第三轮，最新）**：
  - 签名构建：`hvigorw assembleHap ...` → `BUILD SUCCESSFUL`，`SignHap` 正常执行，产出 `harmony/entry/build/default/outputs/default/entry-default-signed.hap`（16,234,523 字节 / 15.48 MB，sha256 `0F73139BDC575F038EEBD98BA6DDFBE4353D0466FA84F408829EA8DA8B8599AC`），已复制到 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`；`artifacts/Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap` 同步更新（16,038,719 字节）。
  - 签名的来源：DevEco 26 Project Structure → 签名配置 中「自动生成签名文件」（团队：余航，包名 `com.nexio.pixiv.harmony`），DevEco 生成签名材料并写入 **`harmony/.sign/sign-config.json5`**（含加密后的 keyPassword/storePassword，**已被 `harmony/.gitignore` 忽略，禁止提交/外泄**）；`build-profile.json5` 的 `signingConfigs` 保持 `[]`，hvigor 会自动读取 `.sign/sign-config.json5` 完成签名（本轮已实测）。
  - 模拟器：`Pura 90`（HarmonyOS 6.1.1 `phone_all_x86`，API 26，序列号 `7FE0226305002039`，机型 LMR-AL00）在线运行中；`hdc install -r entry-default-signed.hap` → `install bundle successfully.`；`aa start -a EntryAbility -b com.nexio.pixiv.harmony` → `start ability successfully.`；进程存在（`pidof com.nexio.pixiv.harmony` 有值），`snapshot_display` 截图确认首页渲染正常（深色主题「推荐」页 + 未登录提示卡「登录后可查看个性化推荐…去登录」+ 底部 5 Tab：推荐/排行/搜索/星标/我的）。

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
| 已配置 HAP 签名 | 是：DevEco 自动签名，材料 `C:\Users\muzi\.ohos\config\default_harmony_tgv-6hGy3gcQIexTr7S0LWQDQ0fOwRGaFN-TADB1YvQ=.p12/.cer/.p7b`，工作配置 `harmony/.sign/sign-config.json5`（不入库） |
| 模拟器 | `Pura 90`（HarmonyOS 6.1.1 phone_all_x86）已装镜像并运行；配置 `C:\Users\muzi\AppData\Local\Huawei\Emulator\deployed\Pura 90\config.ini` 的 `sdkPath` 已改为 `C:/Users/muzi/AppData/Local/Huawei/Sdk`（`lists.json` 的 `harmonyos.sdk.path` 同步修改），镜像实际位于 `C:\Users\muzi\AppData\Local\Huawei\Sdk\system-image\HarmonyOS-6.1.1\phone_all_x86` |
| hdc | **必须设 `OHOS_HDC_SERVER_PORT=8711`**（已写入用户环境变量）：本机 FlClashCore 占用默认 8710，导致 hdc server 无法启动、IDE 报 `Hdc server port 8710 has been used`。hdc 路径 `D:\ai\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe`；当前设备 `7FE0226305002039` |
| DevEco 华为账号 | 已登录（2026-12-21 20:37 授权成功，团队「余航」）；IDE 已打开工程 `D:\12.21\Pexiov\harmony` |

已验证兼容性：Kotlin OHOS arm64 编译链接、akinterop KSP 生成与拷贝、ArkTS 编译（API 26 d.ts）、CMake/NAPI 编译、ohpm 本地模块解析（`hidden_media` file 依赖、`libentry.so` 类型声明）、HAP 打包。
未验证：真机/模拟器运行、签名、ohosX64 目标、Asset Store/ArkWeb/AVPlayer/ImageKit/MediaLibraryKit 运行时、Ktor OHOS 引擎（未引入）。

## D. 当前问题

0. **（2026-12-21 20:55，第三轮，最新状态）签名 / 模拟器 / 上机验证已打通**：
   - **签名方式**：DevEco 自动签名材料在 `C:\Users\muzi\.ohos\config\default_harmony_tgv-6hGy3gcQIexTr7S0LWQDQ0fOwRGaFN-TADB1YvQ=.p12/.cer/.p7b`，DevEco 已写入 `harmony/.sign/sign-config.json5`（该文件含加密凭据，**已 gitignore，严禁提交**；`build-profile.json5` 的 `signingConfigs: []` 保持不变即可，hvigor 会自动读取 `.sign/sign-config.json5`）。若 `.sign/` 丢失：DevEco 打开 `harmony` → Ctrl+Shift+Alt+S（项目结构）→ 签名配置 → 确认勾选「自动生成签名文件」→ 点「应用」再「确定」（先在 DevEco 重新登录华为账号）。
   - **模拟器**：Pura 90 运行中，hdc 序列号 `7FE0226305002039`；镜像已装入 `%LOCALAPPDATA%\Huawei\Sdk\system-image\HarmonyOS-6.1.1\phone_all_x86`，`Pura 90/config.ini` 的 `sdkPath` 与 `deployed/lists.json` 的 `harmonyos.sdk.path` 已指向 `C:/Users/muzi/AppData/Local/Huawei/Sdk`（否则启动报找不到镜像；这是本机特殊改动，勿被 DevEco 重写覆盖）。
   - **hdc 端口**：`FlClashCore` 占用 8710 → 所有 hdc 命令前先 `$env:OHOS_HDC_SERVER_PORT='8711'`；用户环境变量已永久设置 `OHOS_HDC_SERVER_PORT=8711`，但已运行的 DevEco/Emulator 不一定继承，必要时重启 IDE/模拟器。
   - **已完成验证**：CLI 签名构建成功（`SignHap` 执行，`entry-default-signed.hap` 16,234,523 B）；`hdc install -r` 成功；`aa start` 成功；应用进程存活；首页「推荐」Tab 正常渲染（截图在仓库外 `d:\12.21\.shots\emu1.jpeg`，复现命令：`hdc shell snapshot_display -f /data/local/tmp/px.jpeg` + `hdc file recv`）。
   - **未验证**：点击各 Tab、FFI（`PexiovCore` 构造 / `sharedCoreVersion()` / 接口调用）、图片加载、登录（ArkWeb + PKCE）、排行/搜索/详情/小说/设置/下载/隐藏媒体播放器、hilog 中的 native 错误。下一步见 E 节。

1. **上机验证仅完成到首页**：应用已安装启动并在前台渲染，但业务逻辑（FFI 注册、网络、登录、图片、媒体播放）尚未逐项验证；发现运行期错误时用 `hdc shell hilog -x` 结合 `d:\12.21\.shots\` 截图定位。
2. **`.sign/sign-config.json5` 是签名关键**：不能删除、不能提交；若误删需按上文在 DevEco 重新生成。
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

- 当前正在处理：无进行中的半成品代码；工作区在本轮提交后干净。
- 已完成到哪一步：Phase 1/2、Phase 3/5 全部编译通过；**签名 HAP 已产出，模拟器安装/启动/首页渲染已通过**（2026-12-21 20:54）。
- 下一步应该做什么（按优先级）：
  1. **冒烟验证 FFI**：`hdc shell hilog -x` 看 `libkn.so`/dlopen/akinterop 日志；点开各 Tab / 拍快照（`snapshot_display` + `file recv`）确认是否有 native 崩溃；必要时临时在 `Bridge.ets`/`Index.ets` 页面展示 `sharedCoreVersion()` 结果。构建/安装命令见 F 节命令块。
  2. 按 `docs/migration-status.md` 逐项核对：排行/搜索（公开接口，无需登录即可验证）→ 详情 → 看图（Referer 图片加载）→ 登录（ArkWeb + PKCE + Asset Store）→ 收藏/画师/小说/设置/下载/隐藏媒体（版本号 7 连击解锁 + AVPlayer）。
  3. 修复运行期问题并更新 `docs/migration-status.md` 状态与已知问题（发现即记录）。
  4. 补齐高价值缺口：原图下载候选回退接入 `DownloadManager`、收藏编辑弹窗、屏蔽管理解除列表、ugoira 帧播放、AI 批量翻译与漫画气泡回填、`hidden_media` HAR 的 `applyToProducts` 告警清理确认。
  5. 每次修改后重新执行：KMP link + `:core:jvmTest :pixiv-api:jvmTest` + `hvigorw assembleHap`；把 signed HAP 复制到 `artifacts/`；提交并更新本文件。

### 常用命令（2026-12-21 实测可用）
```powershell
# 1) 构建（会读取 harmony/.sign/sign-config.json5 自动签名）
cd d:\12.21\Pexiov\harmony
$env:PATH = "D:\ai\DevEco Studio\tools\node;D:\ai\DevEco Studio\tools\hvigor\bin;" + $env:PATH
$env:DEVECO_SDK_HOME = "D:\ai\DevEco Studio\sdk"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot"
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon

# 2) 安装 + 启动（模拟器）
$hdc = "D:\ai\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
$env:OHOS_HDC_SERVER_PORT = "8711"
& $hdc list targets
& $hdc -t 7FE0226305002039 install -r "d:\12.21\Pexiov\harmony\entry\build\default\outputs\default\entry-default-signed.hap"
& $hdc -t 7FE0226305002039 shell "aa start -a EntryAbility -b com.nexio.pixiv.harmony"
& $hdc -t 7FE0226305002039 shell "snapshot_display -f /data/local/tmp/px.jpeg"
& $hdc -t 7FE0226305002039 file recv "/data/local/tmp/px.jpeg" "d:\12.21\.shots\emu.jpeg"
```
- 模拟器不在线时：查看 `C:\Users\muzi\AppData\Local\Huawei\Emulator\deployed\Pura 90\Log\Emulator.log`；启动命令参考 idea.log：`"D:/ai/DevEco Studio/tools/emulator/Emulator.exe" -hvd "Pura 90" -path C:\Users\muzi\AppData\Local\Huawei\Emulator\deployed -imageRoot C:\Users\muzi\AppData\Local\Huawei\Sdk`（需带 `OHOS_HDC_SERVER_PORT=8711`），或直接在 DevEco 右上角设备下拉选 Pura 90 点运行。
- 桌面 GUI 辅助脚本（截图/点按/激活窗口）在仓库外 `d:\12.21\.shots\helper.ps1`（`ActivateDeveco`/`ActivateAny`/`ClickAt`/`Shot`/`Keys`）。注意：TRAE/QQ 会在每个 shell 调用间抢前台，**必须在同一次 shell 调用内先激活目标窗口（`ActivateAny`/`ActivateDeveco`）再键鼠操作并立即截图**；DevEco 的「项目结构」是 JCEF 对话框（窗口标题 `项目结构`，class `SunAwtDialog`，尺寸约 1960x1222 @ (421,214)）；签名配置 Tab≈物理坐标 (1119,330)、应用≈(2048,1354)、确定≈(2230,1354)（按 s55 截图换算，操作前先 `Shot` 校准）。
- 可能存在未提交修改：无（本文件提交后工作区应干净；若后续 Agent 看到未提交修改，先核实再提交，不得丢弃他人改动）。
- 是否存在未验证代码：**是，大量** —— 全部 ArkTS 运行时行为、隐藏媒体播放器、登录、下载相册导出等均未在设备上执行；JVM 单测只覆盖 `core`/`pixiv-api` 纯逻辑。

## F. Git 状态

- 当前分支：`harmony`
- 上游/基线：`main` = `origin/main` = `2f335c9`
- 本次提交：
  - `3f6451d` feat(harmony): audit docs, KMP shared layer, ArkUI client and hidden-media HAR
  - `1bfc225` test(shared): add JVM host tests for ported parsers/rules and update docs
  - `065d887` docs: add AGENT_HANDOFF and handoff history record (2026-12-21-01)
- 第三轮提交（本文件随该提交更新）：`handoff: signed HAP built and installed on emulator; record signing/hdc/emulator setup`（含 `build-profile.json5` SDK 版本修正、`.gitignore`、本轮 signed/unsigned HAP、本文件；**不含 `harmony/.sign/` 等签名凭据**）
- 未提交修改：无（提交本文件后）
- 未跟踪文件：仓库外临时目录 `d:\12.21\.shots`（截图 + `helper.ps1`）、`d:\12.21\hvigor-*.log`、`d:\12.21\.research`、`d:\12.21\.upstream-audit`、`d:\12.21\pexiv-src.zip`（非仓库内容，可删）；仓库内 `harmony/.sign/sign-config.json5`、`harmony/.clang-tidy`、`harmony/.clangd` 为 DevEco 本机生成/签名相关，已 ignore，**不要提交**
- 是否存在未完成合并：否
- 是否需要先保存或提交现有工作：不需要；新 Agent 开始前请 `git status` 确认干净，然后从 E 节第 1 步继续
- 远程推送：未推送到任何远端（`origin` 是上游仓库，无推送权限/意图）；如需协作请新建远端仓库并 `git remote add`，不要强推上游
