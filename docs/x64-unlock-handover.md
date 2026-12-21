# 第十四轮交接：x64 工具链解锁 + 折叠屏/横屏模拟器实测（2026-12-21 23:45）

> 主会话已完成第十三轮全部 UI 修复并提交 `46b7b00`（回滚点）。本文件是自包含交接：
> 接手会话无历史上下文，先读本文件 + `AGENT_HANDOFF.md` + `HARMONYOS_MIGRATION.md` 再动手。

## 0. 用户授权与目标

- 用户于 23:44 通过选择题明确批准：**升级解锁 x64**（Kotlin 2.2.21-1.3.0 → 2.4.21-0.2.0-05、
  akinterop 1.2.0 → 1.3.0-12，ohos-bridge 增 ohosX64 目标），目的是让 x86_64 模拟器能真装真测。
- 目标（用户原话要点）：启动 DevEco 折叠屏模拟器做 UI 测试（折叠展开正常则**平板免测**）；
  把软件装过去；真机重装最新包补**竖屏灰块消除证据**与**横屏实测**。
- 竖屏灰块消除证据主会话已补：`artifacts/screenshots/round13d_fav/rank/rec.jpeg`、`round13e_rec0/rec1.jpeg`
  （r13d/r13e 真机实测，灰块已消除、边角/间距已统一）。**横屏实测仍未做**，是本轮核心缺口。
- 看图页顶栏「1/1」附近红圈是用户手动标注，**不是 Bug，禁止改看图页顶栏**。

## 1. 取证结论（Maven 元数据，勿重复怀疑）

仓库：`https://maven.eazytec-cloud.com/nexus/repository/maven-public/`（shared/settings.gradle.kts 唯一 maven）。

- `org/cpf/kotlin/akinterop-annotation/1.2.0/*.module`：variants 仅 metadata / iosArm64 /
  iosSimulatorArm64 / iosX64 / jvm / **ohosArm64**。**无 ohos_x64** → 当前锁版本编不出 x64 libkn。
- `1.3.0-12` 与 `1.4.0-01` 的 `.module` 均含 `ohosX64ApiElements-published`
  （`org.jetbrains.kotlin.native.target = ohos_x64`），且 metadata variant 依赖
  `org.jetbrains.kotlin:kotlin-stdlib:2.4.21-0.2.0-05` → **必须同步升 Kotlin 到 2.4.21-0.2.0-05**。
  选 1.3.0-12（含 x64 的最早线），不要 1.4.0-01（跨度更大）。
- 版本列表见 `org/cpf/kotlin/akinterop-annotation/maven-metadata.xml`（latest 1.4.0-01）。
- 模拟器全 x86_64：`Emulator.exe -list -details` 的 `hw.cpu.arch`；Mate X7 = foldable，
  dpi 500，展开 2210×2416px（≈707×773vp），折叠 1080×2444px（≈346×782vp）。
  arm64 HAP 装 x64 模拟器报 **9568347**（第十一/十三轮已实测）。

## 2. 当前代码状态（回滚点 `46b7b00`，分支 harmony）

- 第十三轮 UI 全部完成并真机验证：dockScrim 防透字、gridColumns 官方断点（600/840vp + 高<500 规则）、
  封面 Stack `aspectRatio+maxHeight+borderRadius(Radius.medium)+clip`、`GRID_MARGIN/GRID_GAP=16`、
  `dockContentInset` 单源、折叠监听。详见 `docs/multi-form-dock-contrast.md`。
- 关键文件/行：
  - `shared/gradle/libs.versions.toml:3` `kotlin = "2.2.21-1.3.0"`；`:9` `akinterop = "1.2.0"`；
    `:5` coroutines `1.10.2-1.0.0`、`:6` serialization `1.9.1-1.0.0`（**CPF 风味后缀版本，随 Kotlin 线配套**，
    升 Kotlin 后必须去 nexus 查同线配套版本，如 `*-0.2.0-05` 后缀；klib 跨线不保证兼容）。
    `:19-21` 插件 alias 均 version.ref kotlin/akinterop（serialization 插件跟 kotlin ref 自动同步）。
  - `shared/ohos-bridge/build.gradle.kts`：仅 ohosArm64；`ffi { dtsOutput / debugSoOutputDir / releaseSoOutputDir }`
    指向 `../harmony/entry/libs/arm64-v8a` 与 `entry/src/main/cpp/types/libentry/ffi_export.d.ts`。
    **ffi 输出目录是全局单值**：x64 的 libkn.so 不要走 ffi 覆盖 arm64，改用
    `shared/ohos-bridge/build/bin/ohosX64/debugShared/libkn.so` 手动复制到 `harmony/entry/libs/x86_64/`。
  - `harmony/entry/build-profile.json5:13` `"abiFilters": ["arm64-v8a"]` → 加 `"x86_64"`。
  - `harmony/entry/src/main/cpp/napi_init.cpp:28` `dlsym(handle, "org_cpf_kotlin_akinterop_register")`：
    升级后**必须核对 1.3.0-12 生成代码的注册符号名是否仍为此串**（看 bridge 生成产物或插件文档/源码 jar）；
    若改名，同步改 napi_init.cpp，且 arm64/x64 共用同一符号。
- 签名：`harmony/.sign/sign-config.json5`（gitignored，含加密凭据）**禁止提交/外泄**；构建自动签名。
- 上游 `app/` 与根 Gradle 保持原样；禁止 merge/pull 上游覆盖现有 UI。

## 3. 执行步骤

1. 预检 nexus：`org/jetbrains/kotlin/kotlin-stdlib/2.4.21-0.2.0-05/` 存在？
   `kotlinx-coroutines-core` / `kotlinx-serialization-json` / `atomicfu` 的配套版本（maven-metadata.xml）。
   不存在则停下汇报，不要猜版本。
2. 改 libs.versions.toml（kotlin / akinterop / coroutines / serialization / atomicfu 配套）。
3. ohos-bridge 增 `ohosX64 { binaries { sharedLib { baseName = "kn" } } }` + `ohosX64Main` source set
   （dependencies 与 ohosArm64Main 相同：coroutines core）；optIn 已由 compilations.forEach 覆盖全目标。
4. `cd shared && ./gradlew :ohos-bridge:linkDebugSharedOhosArm64 :ohos-bridge:linkDebugSharedOhosX64`
   （Git Bash；JAVA_HOME 见 §4）。失败读报错修；klib 兼容问题优先换配套库版本。
5. 复制 x64 so 到 `harmony/entry/libs/x86_64/libkn.so`；arm64 仍由 ffi 输出刷新。
6. entry build-profile abiFilters 加 x86_64；核对 dlsym 符号（§2）。
7. `hvigorw.bat clean` + `assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug`
   要求 **0 error / 0 warning**；产物应含 both abis（解包 hap 看 libs/）。
8. 折叠屏模拟器：Mate X7 主会话已发起冷启动（可能仍在 boot 或已退出，**自己查状态**：
   `Emulator.exe -list -details` 看 isRunning/hw.hdc.port；port=notset 就等或重启
   `-start "Mate X7" -noWindow`，**放后台跑**，前台命令 120s 会杀进程）。
   hdc 连上后（`hdc list targets` 出现 127.0.0.1:port）安装新 HAP。
   - 展开态：推荐/排行/星标/搜索/我的 逐页截图（3 列、Dock 居中 maxWidth560、无透字、无裁切、单层避让）。
   - 折叠态：`Emulator.exe -instance "Mate X7" -foldedState ...`（先 `-h` 看参数拼写）→ 2 列截图。
   - 横屏：`-instance "Mate X7" -rotation left` → 横屏截图（断点应 3 列：宽≥840 且高<500）。
   - **网络风险**：pixiv 需代理；真机靠 FlClash，模拟器未必有网到 pixiv。若 feed 拉不到：
     先试模拟器 Wi-Fi 代理指向宿主可用代理；不可行则用本地页（我的/设置/星标空态）+ 搜索空态验证布局，
     并**明确标注哪些页因网络未验证**，不得伪造数据截图。真机横屏备选：请用户物理旋转真机后截图
     （先问/等用户操作，遵守共享设备纪律）。
9. 真机 arm64 回归（目标 `7FE0226305002039`，**用户日常手机**）：操作前 `uitest dumpLayout` 或截图确认前台
   是否本应用；用户在用他应用即停手留言待补。安装新双 abi HAP → 竖屏五页 + Dock 拖拽/吸附截图，
   确认 FFI 正常（feed 能加载 = 注册符号/JSON 契约没坏）。
10. 失败回滚：若 FFI 契约损坏且 2 轮内修不好，`git restore` shared/ 与 entry 相关改动回到 `46b7b00` 状态，
    汇报阻塞，**不得交付坏 arm64 包**。
11. 收尾：更新 `AGENT_HANDOFF.md` 架构锁描述（新版本号+双 abi）、`docs/dependency-audit.md`、
    `CHANGELOG_AGENT.md` 第十四轮条目、本文件状态节；HAP 版本化归档（旧标准名加时间戳）、
    截图 `round14_*`、Downloads 副本刷新；git commit（禁提交 .sign/、.clang-tidy、.clangd、日志可不入仓）。

## 4. 环境命令（Git Bash）

```bash
export PATH="/d/ai/DevEco Studio/tools/node:/d/ai/DevEco Studio/tools/hvigor/bin:$PATH"
export DEVECO_SDK_HOME="D:/ai/DevEco Studio/sdk"
export JAVA_HOME="C:/Program Files/Eclipse Adoptium/jdk-21.0.11.10-hotspot"
export OHOS_HDC_SERVER_PORT=8711; export MSYS_NO_PATHCONV=1
HDC="/d/ai/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"
# hdc shell/recv 绝对路径必须 MSYS_NO_PATHCONV=1；git 命令不要带该变量
# uitest uiInput swipe x1 y1 x2 y2 V：V 是 px/s 速度（200 慢拖抓中间态），不是毫秒
```

## 5. 验收清单

- [ ] 双 abi HAP（libs/arm64-v8a + libs/x86_64 各含 libkn.so/libentry.so），Clean 0/0
- [ ] Mate X7 展开态安装成功 + 逐页截图（或明确网络受限清单）
- [ ] Mate X7 折叠态 + 横屏截图（横屏 3 列、Dock 居中、无重影/裁切、单层避让）
- [ ] 真机 arm64 回归通过（feed 加载 + 竖屏截图），或共享设备纪律下的待补说明
- [ ] 文档/CHANGELOG/HANDOFF/产物/commit 齐全；平板免测（用户指定折叠正常即免）