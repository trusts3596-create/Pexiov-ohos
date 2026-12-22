# 交接文档（2026-12-22 轮次）

> 目的：把本轮交接内容落盘成单一可读文档，供 GLM / Kimi / DS 等直接读取，不依赖任何一方的聊天记忆。
> 仓库：`D:\12.21\Pexiov`（分支 `harmony`；独立发布仓库 `https://github.com/trusts3596-create/Pexiov-ohos`，fork `trusts3596-create/Pexiov`）。

## 1. 总方向

- **UI 几乎重绘、接入原生 API**：鸿蒙端界面/导航/抽屉/材质/共享元素转场均为 ArkTS/ArkUI 原生实现，不搬 Compose 代码；持续用官方 `$r('sys.color.*')`、`$r('sys.float.*')`、`SymbolGlyph + $r('sys.symbol.*')`，保留 `COLOR_MODE_NOT_SET` 跟随系统与浅色沉浸/卡片底板。
- **核心功能 / Cookie / 账户登录跟随上游 KMP**：pixiv 接口口径、URL/解析、搜索/内容过滤、下载命名与状态机、翻译请求分类、OAuth 规则统一放在 `shared/` Kotlin 模块（经 `libkn.so` + akinterop NAPI 调用），不自行发明协议；`shared/` 内禁止 import 平台 kit（Android/OHOS 平台 API 只能在 bridge 层外或 ArkTS 处理）。
- **不全部重构，只修底层 bug 与残留**：不推翻已有网格骨架、Dock 居中/滑块/防透字、横屏 Side Rail（≥600vp）、浅色修复成果；用户明确认为动画不影响日常体验，不启动转场大重构，只修会外溢为功能问题的底层 bug。

## 2. 待修 Bug 清单（现象 + 疑似根因）

| # | 现象 | 疑似根因 / 排查方向 |
| --- | --- | --- |
| B1 | **横屏转竖屏异常**：截图错位 + 二次刷新（横屏切竖屏后「推荐」页会刷新/丢状态） | Tab 内容随根容器尺寸变化被重建/重新拉取；`windowWidthVp/HeightVp` 触发布局重算时页面 `ForEach` key 或 `if` 分支重建；旋转后 `avoidArea`/`topInset` 与旧布局帧交叠；可考虑 Tab 保活/状态缓存 + 防重复 reload |
| B2 | **看图卡顿 / 异常重复加载** | `ViewerPage.loadPage` 每次翻页清空 `pixel` + `ImageLoader` 缓存命中/并发 inflight 命中不稳定；`applyPixel` 淡入替换与 `geometryTransition` 重建 Image 节点叠加；`open()` 260ms 连点锁 + hero 拦截可能导致点击被吞（概率点不开） |
| B3 | **Dock 自绘材质失效 / 拖拽滑块残留** | Dock 动态模糊层（`backdropBlur(dockBlur)`）与底座 `backgroundBlurStyle(COMPONENT_ULTRA_THICK)` 分层依赖；`onDockMotion` 归零动画/`sliderScale`/`sliderX` 在 `onAreaChange`（横竖切换）后未重算，拖拽中旋转或快速切换 Tab 时滑块位置残留 |
| B4 | **动画 / 一镜到底不稳定** | 三层动画共存：`NavDestination.systemTransition`、页面内 `animateTo`、跨页 `geometryTransition`；全局 `AppStorage` 标志（`heroExitDim`/`heroActive`/`openLockUntil`/`fallbackTimer`）互相影响；已知，非本轮重构范围，但若出现点击失效/空飞需按功能 bug 修 |
| B5 | **Dock 光感未接等级自适应** | 未按环境光/屏幕亮度/系统材质等级调整 Dock 透明度/模糊强度；需先核对 SDK 是否有公开光感或材质等级 API（无则不得硬写） |
| B6 | **A 清单历史项待回归** | Cookie 域隔离、看图返回飞空坐标、连续旋转 5 次、主题保持等 —— 之前修过但缺少真机逐项回归证据，需按验收清单补测 |

## 3. 分工

- **DS**：读本地 SDK `*.d.ts` / 代码调用点 / 窄日志取证 → 产出 `docs/round-readout.md`（只读定位，不直接改业务代码）。
- **GLM 5.3F**：按 `WORK_DISPATCH.md` 的 G1→G5 分段写代码 + 增量构建（每段后可编译、可回滚；不跨段大改）。
- **Kimi**：真机验收 + 窄 `hilog`/截图 + 文档 + review（对照验收产物与红线逐项核验）。

## 4. 真机与红线

- **真机**：有线设备 `7FE0226305002039`（arm64 用户日常手机；`hdc` 需 `OHOS_HDC_SERVER_PORT=8711`、`MSYS_NO_PATHCONV=1`；自动化前确认前台，用户在用即停手）。
- **未实测不写通过**：区分「已实现 / 已编译 / 模拟器实测 / 真机实测 / 待补」，没有真机/日志/截图证据的条目标待补。
- **缺 SDK 符号不硬写**：任何 `$r('sys.*')`、ArkUI 属性/接口先 grep 本地 SDK `openharmony/ets/component|api|build-tools/ets-loader/sysResource.js` 存在再写；API 26 符号需运行时探测（`canIUse` / try-catch）兜底。
- **旧 Dock 与开关保留到真机对比通过**：改材质/形态时保留旧实现与可切换开关，真机对比通过后才移除旧路径。
- **shared 规则**：`shared/` Kotlin 模块不 import 平台 kit；Kotlin `String?` 判空一律 `isNullOrBlank()`（或 `isNullOrEmpty`），避免空串误判；新增跨语言接口只传 JSON 字符串，不改 FFI 注册符号（`org_cpf_kotlin_akinterop_register`）。
- 其他：`harmony/.sign/sign-config.json5` 含签名凭据、gitignored 禁止提交；上游 `app/` 不可改；看图页顶栏红圈是用户标注非 Bug 禁止改；`COLOR_MODE_NOT_SET`、浅色沉浸与卡片底板、竖屏 Dock 居中/防透字、横屏 Side Rail（≥600vp）为不变量。

## 5. 交接物与验收产物

| 产物 | 说明 |
| --- | --- |
| `docs/round-readout.md` | DS 产出：SDK/调用点/窄日志取证与定位结论 |
| `WORK_DISPATCH.md` | G1→G5 任务派发表（给 GLM 5.3F 按序执行） |
| `docs/material-probe.md` | Dock 光感/材质等级相关 SDK 能力探测结果（含 API 26 运行时探测） |
| `artifacts/screenshots/round<NN>_<feature>_<step>.jpeg` | 真机验收截图，命名固定 |
| 窄 hilog | 只保留相关 tag/关键字日志，不 dump 全量 |
| `CHANGELOG_AGENT.md` | 每轮改动记录（追加） |
| `AGENT_HANDOFF.md` | 阶段头 + 待办更新 |
| `NATIVE_CAPABILITY_AUDIT.md` | 原生能力/系统资源使用审计（sys.color/sys.float/sys.symbol 计数与硬编码清单） |
| 新 HAP | 放进 `artifacts/`，记录字节数 + `sha256`，旧包按时间戳归档，刷新 `C:\Users\muzi\Downloads\` 副本 |

## 6. 开工前状态（写文档时实测，2026-12-22）

核对命令结果：

- `git log --oneline -5`（分支 `harmony`）：
  ```
  bc36367 docs: reword README as native HarmonyOS NEXT reconstruction port
  0d0abe8 docs: add NOTICE, DIFFERENCES and maintainer/AI credits
  721ab84 docs: add user-reported known issues to README
  9f7dfea docs: point README HAP links to GitHub Release ohos-v1.6.119
  ed5a70b docs: rewrite README for HarmonyOS port with HAP download and device screenshots
  ```
- `git status`：已跟踪文件**无改动**（干净）；未跟踪项仅为构建日志 `artifacts/build_r13c/r13d/r13e/r15..r26*.log`、`artifacts/emu_list_r13e.json`、`artifacts/gradle_arm64_verify.log` 与 `artifacts/screenshots/round16_install_home.jpeg`。
- 交接产物核对：`docs/round-readout.md`、`WORK_DISPATCH.md`、`docs/material-probe.md` **均尚不存在**（本轮为首次落盘，GLM/DS 从零开始即可，无重复劳动）。
- 其余已知基线：`shared/` 为锁定工具链（Kotlin 2.2.21-1.3.0 + akinterop 1.2.0，arm64-only）；x64 解锁配方留在 `6fa7be6`（已回滚，候选库 `artifacts/x64_candidate/libkn_ohosx64.so`）；最新发布 HAP 为 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,707,044 B，sha256 `a6fa7f7c3c60024f38da8ddca8a405575b30519ebaf969eb300f508b275e93ee`），GitHub Release `ohos-v1.6.119`。
