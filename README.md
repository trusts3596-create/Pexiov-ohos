# Pexiov · HarmonyOS NEXT 原生移植版（OHOS）

非官方 **HarmonyOS NEXT（API 26 / ArkTS / ArkUI）** pixiv 客户端，基于上游 [Rinrroy/Pexiov](https://github.com/Rinrroy/Pexiov) v1.6.119 移植：界面与平台能力使用 ArkTS/ArkUI 原生实现，不搬运 Compose 布局层级。

- **维护者**：`trusts3596-create`；上游 Android 实现版权归 **Rinrroy 与 Pexiov 贡献者** 所有（AGPL-3.0，见 [LICENSE](LICENSE) / [NOTICE](NOTICE)）。
- **双参考分工**：壳层/窗口/安全区/转场借鉴 [dev4harmony/PiliNara](https://github.com/dev4harmony/PiliNara) 的 `ohos` 分支思路；业务与全媒体契约对齐 [Rinrroy/Pexiov](https://github.com/Rinrroy/Pexiov) Android 上游（只读契约，不改上游工程）。
- **当前状态与遗留项**：见 [docs/harmony-ohos-closeout.md](docs/harmony-ohos-closeout.md)；与 Android 原版差异见 [DIFFERENCES.md](DIFFERENCES.md)。
- 本项目与 pixiv 官方无关。数据来自 pixiv 公开网页接口与 app-api，请遵守 pixiv 服务条款并控制请求频率。

## 下载与构建

- **最新安装包（Debug 签名，`arm64-v8a`）**：[Pexiov-1.6.119-closeout-1227-harmony-arm64-debug-signed.hap](https://github.com/trusts3596-create/Pexiov-ohos/releases/download/ohos-v1.6.119-closeout-1227/Pexiov-1.6.119-closeout-1227-harmony-arm64-debug-signed.hap)（16,885,219 字节，SHA-256 `79f38297e828d65eb4e74bb21ede2b954415931c762e58ce1fb171c51808725b`）
- **全部版本**：https://github.com/trusts3596-create/Pexiov-ohos/releases
- 平台：HarmonyOS NEXT API 26 / HarmonyOS 6.x 真机；仅 `arm64-v8a` Debug 签名包，可侧载调试，不可上架。
- 安装命令：`hdc install -r Pexiov-1.6.119-closeout-1227-harmony-arm64-debug-signed.hap`
- 本地构建：

```bash
# 共享层（可选：仓库不提交生成的 libkn.so）
cd shared && ./gradlew :ohos-bridge:linkDebugSharedOhosArm64

# 鸿蒙 HAP
cd ../harmony
export DEVECO_SDK_HOME="<DevEco SDK 路径>"
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
# 产物：harmony/entry/build/default/outputs/default/entry-default-signed.hap
```

签名配置在 `harmony/.sign/` 本地生成且不入库。

## 界面截图

| 推荐 | 排行 | 搜索 | 我的 |
| --- | --- | --- | --- |
| <img src="docs/assets/ohos/arkui_portrait_recommend.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_ranking.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_search.jpg" width="180"> | <img src="docs/assets/ohos/arkui_portrait_profile.jpg" width="180"> |

## 功能

- **主界面**：推荐（For you）、排行（Ranking）、搜索（Search）、我的（Profile）；底部悬浮 Dock；**仅竖屏单轨**，单一 `Stack` 根容器。
- **推荐 / 排行 / 搜索**：统一刷新契约（`QuerySpec` 全字段进入 `cacheKey`，按完整键隔离 in-flight，独立取消令牌，`latestSeq` 校验，显式 `loading / success / empty / error` 与重试）；Ranking 支持周期切换、R18 门控与刷新。
- **搜索**：作品 / 画师 / 小说；历史、建议、热门标签；作品与画师/小说结果均通过统一 `ImageLoader -> MediaNetClient` 加载（Referer、内存/磁盘缓存、并发限制与重试）。
- **作品详情 / 看图**：主图、多页、相关推荐、收藏与标签编辑、下载队列、浏览历史；看图支持缩放、翻页、下滑退场、系统分享。
- **主题**：默认跟随系统（`COLOR_MODE_NOT_SET`）；三态开关（跟随系统 / 浅色 / 深色）仅在「我的」右上角，设置页无 Theme 入口。
- **其它**：简体中文 / English 界面；本地星标、搜索预填、AI 翻译配置、智感握持高亮（可选）。
- **已移除**：横屏与 Side Rail、Hidden media 与播放器、`geometryTransition` 共享元素动画；二级页统一使用原生 `NavDestination` 转场。

## 工程结构

```
app/        上游 Android 工程（原样保留，不参与鸿蒙构建）
harmony/    DevEco Studio 工程（ArkTS / ArkUI + NAPI）
shared/     KMP 共享层（core / models / pixiv-api / repository / translation / download / ohos-bridge → libkn.so）
docs/       设计与收口文档
```

## 已知限制与遗留项

- 仅提供 `arm64-v8a` Debug 签名 HAP；当前工具链不含 `ohos_x64` 变体，无法直接安装到 x86_64 模拟器。
- **状态栏真透明沉浸式形态暂缓**：当前已移除窗口底色同色硬盖，系统栏透明且页面/顶栏背景延伸至状态栏后方，顶栏内容槽位按 `topInsetVp` 契约避让；更完整的沉浸式/内容穿状态栏体验留待后续沉浸式/看图页迭代。
- 搜索页全媒体与暗色完整截图、最终版转场逐帧录屏待补齐（截图不入 Git）。
- 动画衔接与看图页打开稳定性仍有优化空间；弱网下优先展示缓存/占位，详情统计以接口返回为准。

## 开发边界

- 不修改 `shared/` Kotlin FFI 与 `akinterop` KSP（除非任务明确要求）；`libkn.so` 不提交。
- 不提交截图、录屏与临时构建产物；不用模糊/遮罩/硬编码主题色掩盖问题；保持竖屏单轨、单一 `Stack` 根与 `COLOR_MODE_NOT_SET`。

## 文档与许可

- [docs/harmony-ohos-closeout.md](docs/harmony-ohos-closeout.md) — 当前收口说明、验证结论与遗留项
- [DIFFERENCES.md](DIFFERENCES.md) — 与 Android 原版差异
- [NOTICE](NOTICE) — 版权归属、AGPL-3.0 声明与第三方致谢

沿用上游 **GNU AGPL-3.0**（见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)）。原 Android 实现版权归 [Rinrroy/Pexiov](https://github.com/Rinrroy/Pexiov) 作者及贡献者所有。
