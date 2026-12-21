# 上游同步策略（Pexiov → HarmonyOS）

## 1. 分支模型

| 分支 | 用途 | 规则 |
| --- | --- | --- |
| `main` | 上游镜像基线 | 只用于跟踪 `origin/main`，不提交鸿蒙改动；需要时 `git pull --ff-only origin main` |
| `harmony` | 全部鸿蒙移植工作 | 从 `main` 切出；上游同步以 merge（或 rebase）方式合入；冲突时优先保留 `shared/`、`harmony/`、`docs/` 下新增文件 |

本次已创建 `harmony` 分支并在此分支提交全部改动。`origin` 保持指向 `https://github.com/Rinrroy/Pexiov`（本地仅浅克隆 `--depth 1`，同步时需 `git fetch --unshallow` 或重新浅克隆）。

## 2. 上游文件所有权（避免冲突）

- **不修改**：`app/**`、根 `build.gradle.kts`、根 `settings.gradle.kts`、`gradle/**`、`gradlew*`、`README*`、`LICENSE`、`tools/**`。
- **可新增/修改（鸿蒙侧）**：`shared/**`、`harmony/**`、`docs/dependency-audit.md`、`docs/architecture.md`、`docs/migration-status.md`、`docs/upstream-sync.md`、`docs/agent-history/**`、`HARMONYOS_MIGRATION.md`、`AGENT_HANDOFF.md`。
- 若上游在 `docs/` 新增文件与鸿蒙文档同名，重命名鸿蒙侧文档并在 `HARMONYOS_MIGRATION.md` 更新引用。

## 3. 同步步骤（每次上游更新）

1. 获取上游：
   ```powershell
   git fetch origin main
   git checkout main; git pull --ff-only origin main
   ```
2. 查看变更范围：
   ```powershell
   git log --oneline <last-synced>..main
   git diff --stat <last-synced>..main -- app/src/main/java/com/nexio/pixiv/data
   ```
   重点检查 `data/` 下纯逻辑文件（解析器、URL、规则、翻译、下载、认证、收藏接口）与 `gradle/libs.versions.toml`（版本升级、compileSdk）。
3. 合入 `harmony` 分支：
   ```powershell
   git checkout harmony; git merge main
   ```
   上游只改动 `app/` 与 Android 构建时通常无冲突；出现冲突不得删除鸿蒙文件。
4. 分析影响并同步共享层（逐项对照）：
   - `data/PixivParsers.kt` → `shared/pixiv-api/.../PixivParsers.kt`、`NovelParsers.kt`、`shared/repository/.../Responses.kt`
   - `data/PixivUrls.kt` → `shared/pixiv-api/.../PixivUrls.kt`、`shared/repository/.../Requests.kt`
   - `data/SearchQuery.kt` / `SearchRules.kt` / `ContentFilter.kt` / `MuteRules.kt` → 同名 KMP 文件
   - `data/AuthManager.kt` → `shared/pixiv-api/.../Auth.kt`（仅纯逻辑）与 `harmony/.../AuthService.ets`（存储/哈希/网络）
   - `data/DownloadStore.kt` → `shared/download/.../DownloadStore.kt`（保持 version=1 字段名兼容）
   - `data/TranslationEngine.kt` / `TranslationRules` → `shared/translation/.../TranslationEngine.kt`
   - `data/SaveFileName.kt` → `shared/models/.../SaveFileName.kt`
   - 新增权限/页面/流程 → 记录到 `docs/migration-status.md`（未实现项标 ⬜/🟡）。
   - `gradle/libs.versions.toml` 中 Android 依赖升级**不自动**套用到 `shared/gradle/libs.versions.toml`；KMP 工具链版本升级必须是 CPF-KMP-CMP 已发布的 OHOS 版本，并按 `docs/dependency-audit.md` 第 4 节重新验证编译链路。
5. 重新生成 bridge 并编译：
   ```powershell
   cd shared
   $env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot"
   .\gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64 --no-daemon --console=plain
   cd ..\harmony
   & "D:\ai\DevEco Studio\tools\ohpm\bin\ohpm.bat" install --all
   & "D:\ai\DevEco Studio\tools\hvigor\bin\hvigorw.bat" assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
   ```
   （需先设置 `DEVECO_SDK_HOME=D:\ai\DevEco Studio\sdk` 并将 DevEco 自带 node 加入 PATH。）
6. 若上游改动 FFI 表面（`PexiovCore` 方法签名）：同步更新 `harmony/entry/src/main/ets/common/Bridge.ets` 的 `CoreApi` 接口；`ffi_export.d.ts` 会在 Kotlin 编译后自动重新生成。
7. 回归：有设备/模拟器时安装签名包，按 `docs/migration-status.md` 第 1 节逐项核对；更新 `migration-status.md`（状态、已知问题）与 `AGENT_HANDOFF.md`（提交哈希、最近同步基线）。
8. 提交：`git add -A; git commit -m "sync: upstream <hash> -> shared/harmony"`；不要提交 `libkn.so`、`ffi_export.d.ts`、`local.properties`、`oh_modules`、`build/`。

## 4. 禁止事项

- 不把鸿蒙 UI 改成 Compose，不引入 Jetpack 依赖到 `shared/`
- 不为同步上游删除鸿蒙独立功能（含隐藏媒体 HAR）
- 不未经验证套用 Kotlin/AGP/Compose 版本
- 不修改上游 `app/` 或根构建文件来“方便”同步
- 不提交任何密钥、Token、Cookie、签名文件

## 5. 回滚

- 上游同步引入问题时，优先在 `harmony` 分支 `git revert <merge-commit>` 或重置该次同步提交；`shared/` 与 `harmony/` 互不依赖上游 Android 构建，回滚上游合并不影响鸿蒙代码可编译性（除非 FFI 契约同时变更）。
