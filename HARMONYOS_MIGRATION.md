# Pexiov HarmonyOS 移植总览（HARMONYOS_MIGRATION）

> 本文件是 HarmonyOS 移植工作的入口文档；新接手的 Agent / 开发者请先读本文件，再读根目录 `AGENT_HANDOFF.md`，并按其中「下一步」继续。

## 1. 项目一句话

将 Android 客户端 `Rinrroy/Pexiov`（v1.6.119，pixiv 排行/搜索/收藏/小说/AI 翻译）移植到 HarmonyOS：
ArkTS + ArkUI 原生界面 + Kotlin Multiplatform 共享业务层（CPF-KMP-CMP 工具链，akinterop 互操作）+ 独立的隐藏媒体扩展 HAR 模块。

## 2. 关键事实（已实测）

- 工程：`Pexiov/`（git 仓库），当前工作分支 `harmony`；上游 `main` 与 `app/` 未修改。
- 共享层：`shared/`（独立 Gradle 8.9 工程，Kotlin `2.2.21-1.3.0` OHOS fork，akinterop `1.2.0`，kotlinx-coroutines `1.10.2-1.0.0`，kotlinx-serialization-json `1.9.1-1.0.0`）。
- 鸿蒙工程：`harmony/`（DevEco Studio / hvigor 6.26.22，HarmonyOS 26.0.1 SDK API 26，bundleName `com.nexio.pixiv.harmony`，entry + hidden_media HAR）。
- 实测构建结果（2026-12-21）：
  - `shared`：`gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64 --no-daemon` → `BUILD SUCCESSFUL`，产出 `libkn.so`（12.95 MB）与 `ffi_export.d.ts`。
  - `harmony`：`ohpm install --all` 成功；`hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon` → `BUILD SUCCESSFUL`，产出 `harmony/entry/build/default/outputs/default/entry-default-unsigned.hap`（15.3 MB，含 `libs/arm64-v8a/libentry.so`、`libkn.so`、`ets/modules.abc`）。
- 宿主单测（2026-12-21）：`gradlew.bat :core:jvmTest :pixiv-api:jvmTest --no-daemon --console=plain` → `BUILD SUCCESSFUL`，11/11 通过（库模块额外声明了 `jvm()` 目标）。
- **未验证**：无真机/模拟器连接、未签名、未安装运行；运行时行为（FFI 注册、登录、接口、图片、播放器等）未实测。详见 `docs/migration-status.md` 第 4 节。

## 3. 本机工具链与必要的环境准备

| 工具 | 位置 / 版本 | 说明 |
| --- | --- | --- |
| DevEco Studio | `D:\ai\DevEco Studio`（DS-261.23567.138.36.2601450） | 含 SDK（`D:\ai\DevEco Studio\sdk\default`，API 26）、hvigor、ohpm、node、toolchains/hdc |
| HarmonyOS SDK | HarmonyOS 26.0.1 / API 26 | 仅安装该版本 |
| JDK（Gradle 用） | `C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot` | Gradle 8.9 不支持系统默认 JDK 25；`C:\Program Files\Java\jdk-17.0.19+10` 缺 `bin/java.exe` 不可用 |
| Gradle / Kotlin / akinterop | 8.9 / 2.2.21-1.3.0 / 1.2.0 | Maven：`https://maven.eazytec-cloud.com/nexus/repository/maven-public/` |
| Konan 工具链 | `%USERPROFILE%\.konan\kotlin-native-prebuilt-windows-x86_64-2.2.21-1.3.0` + `%USERPROFILE%\.konan\dependencies\{sysroot-ohos-aarch64-6.0.2.640-04, sysroot-hms-aarch64-6.0.2.640-02, cpf-llvm-19-x86_64-windows-dev-22}` | LLVM 包需手动从 eazytec 下载（825,940,926 字节）并解压，详见 `docs/dependency-audit.md` §4.3 |
| `shared/local.properties` | `local.deveco.path=D:/ai/DevEco Studio` | 不入库，每台机器需自行创建 |

构建命令：

```powershell
# 1) 共享层（KMP → libkn.so + ffi_export.d.ts）
cd d:\12.21\Pexiov\shared
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot"
.\gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64 --no-daemon --console=plain

# 2) HarmonyOS 应用（未签名 HAP）
cd d:\12.21\Pexiov\harmony
$env:PATH = "D:\ai\DevEco Studio\tools\node;D:\ai\DevEco Studio\tools\hvigor\bin;" + $env:PATH
$env:DEVECO_SDK_HOME = "D:\ai\DevEco Studio\sdk"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot"
& "D:\ai\DevEco Studio\tools\ohpm\bin\ohpm.bat" install --all
& "D:\ai\DevEco Studio\tools\hvigor\bin\hvigorw.bat" assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

安装到设备前需在 DevEco Studio 中打开 `harmony/` 目录配置调试签名（自动签名需登录华为账号，并勾选 Support HarmonyOS + Automatically generate signature）。

## 4. 文档索引

| 文档 | 内容 |
| --- | --- |
| `docs/dependency-audit.md` | 第一阶段交付：上游审计、依赖逐项兼容性评估、可复用代码清单、KMP 工具链调研与实测踩坑记录 |
| `docs/architecture.md` | 目标架构、分层与数据流、FFI 契约、认证/安全、存储隔离、隐藏媒体设计、已锁定设计决策 |
| `docs/migration-status.md` | 功能迁移状态逐项表（✅/🟡/⬜/🚫）、修改文件清单、各阶段报告、已知问题与未验证清单 |
| `docs/upstream-sync.md` | 分支模型、上游同步步骤、文件所有权、禁止事项、回滚 |
| `AGENT_HANDOFF.md` | 当前交接文档（A–F 全部章节） |
| `docs/agent-history/handoff-2026-12-21-01.md` | 本次交接历史记录 |

## 5. 架构速览

- `shared/ohos-bridge` 的 `PexiovCore`（akinterop `@KNExportClass`）是唯一 FFI 门面：约 45 个方法，只收发 `String/Int/Boolean/Double`，批量数据用 JSON。
  - 请求构造：返回 `HttpRequestSpec` JSON。
  - 响应解析：`parseResponse(op, body, argsJson)` 返回模型 JSON。
  - 纯逻辑：内容过滤与互锁、搜索解析/规则、屏蔽规则编码、文件名规则、原图候选、翻译请求/响应分类、下载队列状态机、OAuth 表单/头/解析。
- ArkTS 负责：`@ohos.net.http` 执行请求、`Preferences`/`Asset Store` 存储、ArkWeb 登录、ImageKit 图片解码与内存缓存、AVPlayer、文件/相册写入、全部 ArkUI 页面。
- 隐藏媒体：`harmony/features/hidden-media` 独立 HAR + 独立 Preferences 文件 `pexiov_hidden_media_store`；设置页版本号连点 7 次解锁，说明确认后手动启用；`MediaSourceProvider` 可插拔（内置直链/HLS/本地文件），AVPlayer 播放器不硬编码任何站点。

## 6. 接手第一步

1. 阅读本文件 → `AGENT_HANDOFF.md` → `docs/migration-status.md` → `docs/architecture.md`。
2. `git status` / `git log --oneline -5` 核实分支与提交。
3. 按 `AGENT_HANDOFF.md` 的「下一步」执行；优先在有设备环境完成签名、安装与真机验证。
