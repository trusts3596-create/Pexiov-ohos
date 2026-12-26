# 交接文档 · Pexiov-ohos（2026-12-27 · 第六十一轮未收尾）

> 给下一个 AI / 模型的快速交接。仓库：`D:\12.21\Pexiov`（分支 `harmony`，remote `ohos` = Pexiov-ohos main）。
> 最新已推送提交：`18cdb37`（第六十轮）。**第六十一轮改动已做但尚未 commit/push**（working tree 有 28 文件改动）。

---

## 一、本轮（第 61 轮）已完成的改动（工作区未提交）

### 1) 彻底清理 Hidden media / 媒体扩展（已做完，待提交）
- 删除整目录 `harmony/features/hidden-media/`（HAR：HiddenMediaHome / HiddenSourcesPage / HiddenMediaStore / MediaSourceRegistry / HdIcon / HdUi / Models）。
- `harmony/build-profile.json5`：移除 `hidden_media` 模块。
- `harmony/entry/oh-package.json5` + `oh-package-lock.json5`：移除 `hidden_media` 依赖。
- `Router.ets`：删 `ROUTE_HIDDEN`。
- `Index.ets`：删 `hidden_media` import、`HiddenMediaStore.init`、`hiddenBackHandler`、`ROUTE_HIDDEN` 的 title/back/destination 分支、相关注释。
- `ProfilePage.ets`：删 Hidden media 入口（`hiddenUnlocked/hiddenEnabled` state、`HiddenMediaStore`、`ICON_HIDE`、`ROUTE_HIDDEN` 分支）。
- `SettingsPage.ets`：删 Hidden media 区块（启用开关/进入/关闭按钮/解锁提示）、`hiddenUnlocked/hiddenEnabled/versionTaps` state、`onVersionTap`/`promptUnlockHidden`/`setHiddenEnabled`、版本行 7 连击解锁 onClick、`VERSION_TAPS_TO_UNLOCK`。
- i18n（base/zh_CN/en_US 各删 19 key，现各 **335** key）：`route_hidden`、`profile_entry_hidden*`、`settings_section_hidden`、`settings_hidden_*` 全部移除；三语 key 集合一致、en_US 无 CJK 混排（0 条）。
- AppState/NavManager/Prefs 里提到 hidden_media 的过期注释已清。

### 2) 状态栏 / 安全区 / 系统栏与浅色·暗色统一（已做完，待提交）
- **根因**：`Index.windowBgColor()` 读的是 `sys.color.ohos_id_color_background`（旧 bgPrimary），而页面底色 / 根 Stack 已是 `Theme.bgPage`（`background_secondary`）→ 透明状态栏下面露出的窗口底色与页面底不同，形成"状态栏与软件本体不重合"的色带。
- 修复：
  - `Index.windowBgColor()` 改读 `sys.color.background_secondary`（兜底 `#F1F3F5` / `#0D0D0F`）→ 状态栏区 = 页面底。
  - `Index` 注册 `ThemeModeController.setApplier(new IndexSystemBarApplier(...))`（新增 `IndexSystemBarApplier implements ThemeApplier` 类），三态切换 / 冷启动恢复 / `avoidAreaChange`(经 themeTick) 同帧重刷系统栏：`setWindowSystemBarProperties`（statusBarColor/navigationBarColor 全透明 + 内容色）+ `setWindowBackgroundColor(windowBgColor())`。
  - `Glass.ets`：`headerScrim` / `headerFade` 改取页面底色同 RGB（浅色 `#A6F2F3F5` / `#00F2F3F5`，深色 `#A6000000` / `#00000000`）→ 顶栏色带 = 页面底。
  - `GlassHeader`：浅色时 `backgroundBlurStyle(BlurStyle.NONE)`（COMPONENT_REGULAR 在浅色自带白色调，会在灰白页底上出"白条带"）；深色保留 `COMPONENT_REGULAR` 实时模糊。
- 实测（模拟器 LMR-AL00）像素采样：
  - 暗色 For you/Ranking/Profile/详情：状态栏区与顶栏带均 `RGB(0,0,0)`（修复前顶栏带 `13,13,13` 有割裂）。
  - 浅色 Profile/For you/Ranking：跨状态栏边界全为 `RGB(242,243,245)` 一致（修复前 For you 顶栏带 `255,255,255` 白带）。
- 说明：二级页（NavDestination）仍用 `Theme.bgPrimary`（浅色纯白）与其原生标题栏，属既有设计未动。

### 3) 其他核对
- `Profile` 的 Settings 副标题：`Content filter, display, downloads, AI translation` / 中文「内容过滤、显示、下载、AI 翻译」——Display 段现含作品列数 / Dock 模糊度 / Dock 光感 / 星标入口，**不含 Theme**，与右上角三态开关无冲突、无残留中文混排。
- 三态主题开关、竖屏单轨 Dock、`MediaNetClient` 接线（ImageLoader → `MediaNetClient.loadWithKey`）未受影响，本轮未改。

---

## 二、未完成 / 待办（下一个 AI 接手）

### A. 本轮改动还没 commit + push（最高优先）
- `git status` 应见 28 个改动（`harmony/features/hidden-media` 全删 + 上面 14 个源码/配置 + 3 个 string.json）。
- 需要：`git add` 上述（**不要**把 `artifacts/*.log`、`harmony/r51_rank2.jpeg`、`harmony/r58b.jpeg` 这些未跟踪调试物带进去），在 `CHANGELOG_AGENT.md` 顶部补第六十一轮条目、`AGENT_HANDOFF.md` 补一行，然后 `git commit` + `git push ohos HEAD:main`。
- 构建已验证通过（`hvigorw assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon` → BUILD SUCCESSFUL，日志 `artifacts/build_r61*.log`）。
- 注意：`harmony` 目录内写文件需要 `sandbox_permissions: require_escalated`（沙箱写受限）；修改文件用 `apply_patch`（codex.exe `--codex-run-as-apply-patch` + UTF-8 无 BOM 的 patch 文件）。

### B. 模拟器当前状态
- 模拟器 `7FE0226305002039` 在线（`OHOS_HDC_SERVER_PORT=8711`），已装最新 debug 包（`harmony/entry/build/default/outputs/default/entry-default-signed.hap`）。
- **主题当前被切到了 light**（我在验证浅色时切的），未切回默认 `system`；交接前如需恢复请在「我的」右上角三态开关点两次切回 half-circle(system) 图标。也可能是用户自己在用模拟器。

### C. 未做/可选
- 看图页 `img-original` 档（`ImageLoader.tierOf = 'original'`）未单独实测；弱网（飞行模式）下 MediaNetClient 缓存兜底/熔断未做设备实测（代码路径已接）。
- 二级页（详情/设置等 NavDestination）浅色下底色仍是 `bgPrimary`（白）而状态栏区是 `bgPage`（242 灰），差 13 级，肉眼几乎不可见；如需绝对统一可把 `Index` navDestination 的 `backgroundColor(Theme.bgPrimary)` → `bgPage`（本轮未动，避免影响二级页卡片观感）。
- Kotlin `Prefill`/`TranslationBatch` 的 FFI 暴露 + `akinterop 1.2.0` KSP 源集修复：**用户明确要求暂缓**（`libkn.so` 保持 12-22 现状，单开任务）。问题记录见 `CHANGELOG_AGENT.md` 第五十八轮。
- `harmony/entry/oh_modules/hidden_media` 是 gitignored 的生成残留（不影响构建，可留可删）。

---

## 三、关键约束（红线，务必保持）
- 竖屏单轨：`module.json5` `orientation: portrait`；无横屏 / Side Rail；单一固定 Stack 根容器。
- 无播放器；Hidden media 路由/入口/词条已全删。
- 「设置」页无 Theme 入口；主题唯一入口 = 「我的」右上角三态开关（`ThemeModeController`，默认 `COLOR_MODE_NOT_SET` 跟随系统，持久化 key `infra.theme.mode`）。
- 本地约束不绕过：`PrefillConstraintEngine` / `Prefill.ets` / shared `Prefill.kt` 白名单·占位符·长度 200·锁定字段·不覆盖用户内容。
- 不推 `origin`（上游）和 `fork`；只推 `ohos` 的 `main`。

## 四、常用命令
```powershell
# 构建（需提权）
cd D:\12.21\Pexiov\harmony
$env:PATH = "D:\ai\DevEco Studio\tools\node;D:\ai\DevEco Studio\tools\hvigor\bin;" + $env:PATH
$env:DEVECO_SDK_HOME = "D:\ai\DevEco Studio\sdk"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot"
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon

# 模拟器（提权）
$hdc='D:\ai\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'; $env:OHOS_HDC_SERVER_PORT='8711'
& $hdc -t 7FE0226305002039 install -r "D:\12.21\Pexiov\harmony\entry\build\default\outputs\default\entry-default-signed.hap"
& $hdc -t 7FE0226305002039 shell "aa start -a EntryAbility -b com.nexio.pixiv.harmony"
& $hdc -t 7FE0226305002039 shell "uitest uiInput click <x> <y>"     # 底栏 4 槽 x≈250/528/760/1012, y≈2620
& $hdc -t 7FE0226305002039 shell "snapshot_display -f /data/local/tmp/x.jpeg"
& $hdc -t 7FE0226305002039 file recv "/data/local/tmp/x.jpeg" "D:\12.21\.shots\x.jpeg"
```
- 截图/证据在 `D:\12.21\.shots\`（`r61_*.jpeg` 为本轮）；临时 patch 文件也在 `.shots\patch_*.txt`。
- 社区 skills 已克隆在 `D:\12.21\.codex\skills\community\`；本地规则 `D:\12.21\.codex\skills\harmonyos-agent-skills\00-rules\rules.md`。