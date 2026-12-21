# 与 Android 原版（Rinrroy/Pexiov）的差异

本文件说明 `Pexiov-ohos`（HarmonyOS NEXT 移植版）与上游 Android 版的对应关系与差异；上游 Android 工程 `app/` 在本仓库中**原样保留未改动**，鸿蒙实现位于 `harmony/` 与 `shared/`。

## 目标平台

| Android 原版 | HarmonyOS 移植版 |
| --- | --- |
| Android 13+，Kotlin + Jetpack Compose | HarmonyOS NEXT（API 26 / HarmonyOS 6.x），ArkTS + ArkUI 声明式 UI |
| APK（`Pexiov-1.6.119.apk`） | HAP（`Pexiov-1.6.119-harmony-arm64-debug-signed.hap`，Debug 签名，arm64-v8a） |
| NexioUI / SoftGlass 液态玻璃组件 | 官方 `backgroundBlurStyle` / `backdropBlur` 毛玻璃 + 半透明中性防透字底 + 动态模糊叠加层 |
| Material / 自定义 SVG 图标 | 官方 `SymbolGlyph` + `$r('sys.symbol.*')`（20 个语义图标） |
| 自定义圆角数值 | 官方 `$r('sys.float.corner_radius_level*)` Token（24/20/16/12/8vp） |
| 自定义色板 | 官方 `$r('sys.color.ohos_id_color_*)` 语义色 + `COLOR_MODE_NOT_SET` 跟随系统 |

## 架构

| Android 原版 | HarmonyOS 移植版 |
| --- | --- |
| 单一 `app` 模块（全部 Kotlin） | `harmony/entry`（ArkTS/ArkUI + C++ NAPI 桥 `libentry.so`）+ `harmony/features/hidden-media`（独立 HAR）+ `shared/`（KMP 共享层） |
| 协议/解析逻辑直接写在 Kotlin 服务中 | 共享层 `shared/`（core / models / pixiv-api / repository / translation / download / ohos-bridge）编译为 `libkn.so`；ArkTS 经 `dlopen` + `dlsym("org_cpf_kotlin_akinterop_register")`（akinterop 1.2.0）调用，跨语言传 JSON 字符串 |
| OkHttp | `@ohos.net.http`（ArkTS 实现，请求头/表单规则由共享层给出） |
| Jetpack Navigation | `Navigation` + `NavPathStack` + `NavDestination`（自定义 `systemTransition` 与共享元素转场） |
| Room / SharedPreferences | HarmonyOS Preferences + 独立 JSON 存储（隐藏媒体使用独立存储空间） |
| Android Keystore / WebView 登录 | Asset Store Kit / ArkWeb + OAuth PKCE（登录逻辑与上游一致，令牌仅存本机） |
| Coil | 自研 `ImageLoader`（内存缓存 + `@kit.ImageKit` 解码，Referer 头由共享层给出） |
| MediaStore 存相册 | `@kit.MediaLibraryKit` / CoreFileKit（受限权限降级写入应用沙箱 Downloads） |
| 系统下载通知 | 应用内「下载队列」页面管理 |
| 分享（Android Intent） | `@kit.ShareKit` `systemShare`（看图页分享当前页 JPEG 文件，失败回退作品链接） |

## 界面与交互差异

- **导航形态**：竖屏底部悬浮 Dock（94% 宽、最大 560vp，滑块居中，单层底部避让 `dockContentInset`）；窗口宽 ≥600vp（横屏 / 折叠展开 / 平板）隐藏 Dock，切换左侧 72vp 透明 Side Rail（避让左挖孔安全区，选中项强调色胶囊）。
- **网格**：断点自适应 3–6 列（`gridColumns` 按可用宽度与目标卡宽 195vp 计算），页边距/间距 16/24/32vp 三档，超宽内容限宽 1280vp 居中；卡片封面 `ImageFit.Cover` 满铺 + 外层单次 `Radius.medium(16vp) + clip(true)`，底部轻量暗角提升角标对比；无瀑布流（上游为 Compose 网格）。
- **共享元素一镜到底**：卡片封面 → 作品详情封面 → 看图主图使用 `hero_<tab>_<id>` 锚点 + `geometryTransition`；hero 路由 `systemTransition(NONE)` 禁用默认侧滑；源卡片被回收/不在视口时原地淡出 + 缩放 0.92 兜底。
- **看图页**：支持双指缩放、多图翻页、下滑退场（共享元素回退）、分享（JPEG/链接）、下载入队、页码持久化恢复；单页时隐藏上一页/下一页仅保留缩放按钮；顶栏沿用手动标注的 1/1 与下载本页布局。
- **简洁度**：iOS/Android 上游的首次引导、Pixivision 轮播、漫画 AI 嵌字、关注/动态、小说阅读器高级特性在本移植中未全部实现或仅部分接入（以仓库内 `Pages` 与 `CHANGELOG_AGENT.md` 为准）。
- **已知问题**：动画衔接稳定性一般；看图二级页偶发需多次点击才能打开；横屏切竖屏会触发推荐页刷新。详见 README「已知问题」。

## 功能对齐情况

- 已对齐：推荐/排行/搜索（作品·画师·小说、`#标签` 语法、筛选）/星标（本地 + 账号收藏）/我的、作品详情（多图、标签、相关推荐、收藏/下载/屏蔽画师）、看图、下载队列、AI 翻译配置（OpenAI 兼容 / Ollama）、深色/浅色/跟随系统、隐藏媒体（独立 HAR）。
- 参考上游实现：pixiv 接口口径、URL 规则、解析与搜索规则、内容过滤互锁（R-18 / R-18G / AI）、下载文件名与目录规则、翻译请求/响应分类、OAuth 规则（全部在 `shared/` Kotlin 模块中）。

## 版本与构建

- 上游基线：v1.6.119（`2f335c9`）；本移植不修改 `app/` 与根 Gradle 文件。
- 工具链：DevEco Studio（API 26）+ CPF-KMP-CMP Kotlin `2.2.21-1.3.0` + akinterop `1.2.0`（锁定）。
- 当前只产出 arm64-v8a Debug 签名 HAP；DevEco 模拟器为 x86_64，无法安装（akinterop 1.2.0 无 `ohos_x64` 变体；解锁配方见 `docs/x64-unlock-handover.md` 与提交 `6fa7be6`）。
