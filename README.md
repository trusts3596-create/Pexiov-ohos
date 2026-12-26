# Pexiov · HarmonyOS NEXT 原生重构移植版（OHOS）

非官方 **HarmonyOS NEXT（API 26 / ArkTS / ArkUI）** pixiv 客户端，基于上游 [Rinrroy/Pexiov](https://github.com/Rinrroy/Pexiov) v1.6.119 的**原生重构移植版**：界面与平台能力在 ArkTS/ArkUI 中原生重构（非 Compose 搬运），业务逻辑复用上游 Kotlin KMP 共享模块（`shared/` → `libkn.so`）；Android 端 `app/` 与上游历史原样保留未改动，鸿蒙实现位于 `harmony/` + `shared/`。

- **维护者**：`trusts3596-create`（GitHub 账号邮箱提交）；上游 Android 实现版权归 **Rinrroy 与 Pexiov 贡献者** 所有（AGPL-3.0，见 [LICENSE](LICENSE) / [NOTICE](NOTICE)）。
- **AI 协作声明**：脚本、文档与鸿蒙 UI 迭代在 AI 辅助下完成——**DeepSeek 4.1 Flash**（实现指令与代码改动）、**Gemini**（指令审阅与优化建议）、**Qwen 4 Max**（小范围 UI 改进）。AI 工具无 GitHub 身份，故在此与 [NOTICE](NOTICE) 中署名，不体现在 Contributors 图。
- **与 Android 原版差异**：见 [DIFFERENCES.md](DIFFERENCES.md)（技术栈对照、架构、界面形态与功能对齐情况）。

> 本项目与 pixiv 官方无关。数据来自 pixiv 公开网页接口与 app-api，请遵守 pixiv 服务条款并控制请求频率。
> 上游 Android 版说明见 [README_UPSTREAM.md](README_UPSTREAM.md)（多语言 README_en / README_ja / README_zh-TW 同上游）。

## 下载安装包（HAP）

> **最新 Release（推荐）**：https://github.com/trusts3596-create/Pexiov-ohos/releases/tag/ohos-v1.6.119-debug-1222 —— 2026-12-22 · debug-1222（ArkUI 原生重构），下表直链即该 Release 资产。旧构建 `ohos-v1.6.119` 保留作归档。
> **在线主页（GitHub Pages）**：https://trusts3596-create.github.io/Pexiov-ohos/ —— 单页落地页：ArkUI 重构后截图、特性速览与 HAP 下载引导。

| 产物 | 大小 | SHA-256 |
| --- | --- | --- |
| [Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap](https://github.com/trusts3596-create/Pexiov-ohos/releases/download/ohos-v1.6.119-debug-1222/Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap) | 16,965,027 B | `cd6728e4e34bd3da938010fd03d62b4d657a583dfdb78bd68ea8b9e3cad36072` |
| [Pexiov-1.6.119-harmony-arm64-debug-signed.hap](https://github.com/trusts3596-create/Pexiov-ohos/releases/download/ohos-v1.6.119/Pexiov-1.6.119-harmony-arm64-debug-signed.hap)（旧归档） | 16,707,044 B | `a6fa7f7c3c60024f38da8ddca8a405575b30519ebaf969eb300f508b275e93ee` |
| [Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap](https://github.com/trusts3596-create/Pexiov-ohos/releases/download/ohos-v1.6.119/Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap)（旧归档） | — | 未签名调试包 |

- 平台：HarmonyOS NEXT API 26（HarmonyOS 6.x 真机），ABI `arm64-v8a`；当前为 **Debug 签名**包，可直接侧载调试，不可上架。
- 有线安装：
  ```bash
  hdc install -r artifacts/Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap
  ```
- 仓库内 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap` 与 debug-1222 包字节一致（同一 SHA-256），旧文件名保留兼容；历史版本归档见 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed-*.hap`。

## 截图

### ArkUI 原生重构后界面（1.6.119 · 2026-12-22）

「推荐 / 排行 / 搜索 / 我的」及其二级页（星标、下载队列、设置、浏览历史）已整体按官方 ArkUI 规范原生重构：`List` / `ListItemGroup` 分组卡片 + 标准 `divider`、`SymbolGlyph` + `$r('sys.symbol.*')` 图标、`$r('sys.color.*')` / `$r('sys.float.*')` 语义色与字号、`stateStyles` / `clickEffect` 轻量按压反馈；底部为悬浮胶囊 Dock（官方 `backgroundBlurStyle` 透底 + 0.5vp 发丝描边）。当前版本**仅支持竖屏**（`module.json5` 锁定 `portrait`），横屏/侧栏已移除。

| | | | |
| --- | --- | --- | --- |
| <img src="docs/assets/ohos/arkui_portrait_recommend.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_ranking.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_search.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_profile.jpg" width="180"> |
| 推荐（悬浮胶囊 Dock） | 排行（分类筛选条） | 搜索（分类 / 排序分段） | 我的（头像卡 + 分组列表） |
| <img src="docs/assets/ohos/arkui_portrait_search_focus.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_settings.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_history.jpg" width="180"> | |
| 搜索输入（历史标签） | 设置（分组卡片） | 浏览历史（List + divider） | |

历史截图 · 横屏 Side Rail（2026-12-22 版本，**当前版本已移除横竖屏切换**，仅作留档）：

| | |
| --- | --- |
| <img src="docs/assets/ohos/arkui_land_recommend.jpg" width="620"> | <img src="docs/assets/ohos/arkui_land_profile.jpg" width="620"> |
| 推荐（4 列 + 胶囊侧栏选中态） | 我的（分组入口） |

### 早期迭代 · 横屏（已移除，仅留档）

| | | |
| --- | --- | --- |
| <img src="docs/assets/ohos/land_recommend.jpeg" width="420"> | <img src="docs/assets/ohos/land_ranking.jpeg" width="420"> | <img src="docs/assets/ohos/land_search.jpeg" width="420"> |
| 推荐（4 列满铺圆角封面） | 排行（单行标题 + 横向分类条） | 搜索 |
| <img src="docs/assets/ohos/land_favorites.jpeg" width="420"> | <img src="docs/assets/ohos/land_profile.jpeg" width="420"> | <img src="docs/assets/ohos/land_viewer.jpeg" width="420"> |
| 星标 | 我的 | 看图（多页翻页栏） |
| <img src="docs/assets/ohos/land_detail.jpeg" width="420"> | <img src="docs/assets/ohos/land_detail_related.jpeg" width="420"> | |
| 作品详情（适配框居中圆角） | 详情底部相关推荐 | |

### 早期迭代 · 竖屏（底部居中悬浮 Dock：滑块居中 + 磨砂 + 防透字）

| | | | |
| --- | --- | --- | --- |
| <img src="docs/assets/ohos/portrait_recommend.jpeg" width="180"> | <img src="docs/assets/ohos/portrait_ranking.jpeg" width="180"> | <img src="docs/assets/ohos/portrait_search.jpeg" width="180"> | <img src="docs/assets/ohos/portrait_favorites.jpeg" width="180"> |
| 推荐 | 排行 | 搜索 | 星标 |
| <img src="docs/assets/ohos/portrait_profile.jpeg" width="180"> | <img src="docs/assets/ohos/portrait_settings.jpeg" width="180"> | <img src="docs/assets/ohos/portrait_downloads.jpeg" width="180"> | <img src="docs/assets/ohos/portrait_detail.jpeg" width="180"> |
| 我的 | 设置 | 下载队列 | 作品详情 |
| <img src="docs/assets/ohos/portrait_viewer_single.jpeg" width="180"> | | | |
| 看图（单页隐藏翻页键） | | | |

## 功能与特性

- **五板块**：推荐 / 排行 / 搜索 / 星标 / 我的；本地星标、浏览历史、下载队列、分类/收藏/屏蔽、AI 翻译配置等与上游对齐。
- **界面整体 ArkUI 原生重构（2026-12-22）**：「我的」页与星标 / 下载队列 / 设置 / 浏览历史 等二级页统一 `List` + `ListItemGroup` 分组卡片、`divider`、`SymbolGlyph` 语义图标、官方语义色/字号与 `stateStyles` / `clickEffect` 按压反馈，且全部保持单次点击直达。
- **形态（仅竖屏）**：底部悬浮胶囊 Dock（高 56–60vp、宽 360/384vp，4 槽等分居中，官方 `backgroundBlurStyle` 透底 + 0.5vp 发丝描边）；应用锁定竖屏，横竖屏切换与左侧 Side Rail 已移除。网格按容器宽度自适应（竖屏默认 2 列，可在设置中调整），页边距/间距 16/24/32vp 档位。
- **多语言**：界面文案跟随系统语言（简体中文 / English），词条见 `resources/{base,zh_CN,en_US}/element/string.json`，由 `common/I18n.ets` 统一解析，缺失时回退中文原文。
- **智感握持高亮（可选）**：支持设备上启用 `holdingHandChanged` 时，握持状态仅用于推荐页顶栏的辅助高亮；不支持/无权限时自动降级为默认态，不影响点击。
- **本地预填**：搜索页的占位与候选词条经 `common/Prefill.ets` 做白名单/长度/占位符一致性校验后预填，已有内容与用户编辑不被覆盖。
- **共享元素一镜到底**：`hero_<tab>_<id>` 锚点，卡片封面 → 详情封面 → 看图主图 `geometryTransition` 联动；源卡片被回收/不在视口时原地淡出+微缩放兜底；详情/设置转场不走默认侧滑。
- **看图页**：双指缩放、多图翻页、下滑退场、系统分享（JPEG 文件，回退作品链接）、下载入队、页码持久化恢复、单页隐藏翻页键。
- **原生语义资源**：`SymbolGlyph + $r('sys.symbol.*')`、`$r('sys.color.*')`、`$r('sys.float.*')` 圆角官方 Token；`COLOR_MODE_NOT_SET` 跟随系统 + 应用内 深色/浅色/跟随系统 切换；浅色状态栏沉浸（根容器与窗口底色取官方背景实际值）。
- **动效**：统一 `common/Motion.ets` 时长档位，首帧复用 `ImageLoader` 缓存封面并在高清就绪时淡入替换，转场期隐藏角标/暗角。
- **触感**：官方 `ohos.vibrator.preset.impact` 轻震（星标、刷新、下载、移除）。

## 工程结构

```
app/                 上游 Android 工程（AGPL，原样保留，不参与鸿蒙构建）
harmony/             DevEco Studio 工程（ArkTS/ArkUI + NAPI + hidden_media HAR）
shared/              KMP 共享层（core/models/pixiv-api/repository/translation/download/ohos-bridge → libkn.so）
artifacts/           版本化签名 HAP、构建日志、设备截图
docs/                各轮设计与验收文档、截图资产
AGENT_HANDOFF.md     交接文档（架构、锁版本、待办）
CHANGELOG_AGENT.md   每轮改动记录
```

## 构建

```bash
# 1. 共享层（libkn.so，arm64）
cd shared && ./gradlew :ohos-bridge:linkDebugSharedOhosArm64
# 2. 鸿蒙 HAP（Clean + Debug，0 error / 0 warning）
cd ../harmony
export DEVECO_SDK_HOME="<DevEco SDK 路径>"
hvigorw.bat clean --no-daemon
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
# 3. 安装
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
```
签名配置 `harmony/.sign/sign-config.json5` 为本机生成且 gitignored，不在仓库内。

## 已知问题（用户反馈）

1. 动画衔接、稳定性不高，但不影响使用（这个不一定优化，作者自嘲：太难了/(ㄒoㄒ)/~~）。
2. 进入「看图」的二级页面，概率打不开或需要多次点击才能打开图片。

## 已知限制（如实说明）

- 仅产出 **arm64-v8a Debug 签名** HAP；DevEco 模拟器均为 x86_64，当前工具链（akinterop 1.2.0）不含 `ohos_x64` 变体，无法装入模拟器（安装报 9568347）。解锁配方（Kotlin 2.4.21-0.2.0-05 + akinterop 1.3.0-12）曾验证编出双架构 libkn 但已回滚，见提交 `6fa7be6`／`docs/x64-unlock-handover.md`。
- 浅色模式三项修复、共享元素转场、下滑退场、图片分享面板的**最终肉眼验收**仍需在真机逐项确认（横屏/侧栏功能已移除，不再适用）。
- 详情/看图统计数字以接口返回为准，弱网下先显示列表缓存数据。

## 文档

- [DIFFERENCES.md](DIFFERENCES.md) — 与 Android 原版差异（技术栈 / 架构 / 界面 / 功能对齐）
- [NOTICE](NOTICE) — 版权归属、AGPL-3.0 声明、AI 协作与第三方致谢
- [docs/multi-form-dock-contrast.md](docs/multi-form-dock-contrast.md) — Dock 材质、卡片对比度、多形态断点与卡片网格
- [docs/dock-dynamic-blur.md](docs/dock-dynamic-blur.md) — Dock 动态模糊
- [docs/x64-unlock-handover.md](docs/x64-unlock-handover.md) — x64 工具链解锁交接与回滚说明
- [CHANGELOG_AGENT.md](CHANGELOG_AGENT.md) / [AGENT_HANDOFF.md](AGENT_HANDOFF.md) — 逐轮改动与交接

## 许可

沿用上游 **GNU AGPL-3.0**（见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)）。本项目为社区非官方移植，原 Android 实现版权归 [Rinrroy/Pexiov](https://github.com/Rinrroy/Pexiov) 作者及贡献者所有；再分发或修改时请保留上游归属、许可证与 NOTICE。对应源码发布于 https://github.com/trusts3596-create/Pexiov-ohos 。
