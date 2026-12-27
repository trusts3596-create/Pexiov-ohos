# CHANGELOG_AGENT — Agent 修改记录（HarmonyOS 移植）

> 按任务书执行纪律记录每一轮改动；详细说明见各轮文档与 `AGENT_HANDOFF.md`。

## 2026-12-27（第六十三轮）— 双参考分工收口：壳层/状态栏/转场 + 刷新契约 + Search/详情全媒体修复

- **口径**：壳层/窗口/安全区/转场借鉴 `dev4harmony/PiliNara`（ohos 分支）；业务/全媒体契约对齐 `Rinrroy/Pexiov` Android 上游（只读契约，不搬 View/Compose 层级）。详见 `docs/harmony-ohos-closeout.md`。
- **壳层/状态栏/转场**：`WindowSafeArea` 统一 `topInsetVp` 契约（兜底 48vp）并在 `loadContent` 前发布；全屏沉浸 + 透明系统栏 + 主题前景反色；移除 `setWindowBackgroundColor` 同色硬盖；页面/顶栏容器延伸至状态栏后方、顶栏内容槽位按契约避让（`GlassHeader.insetTop`、Search/Profile 标题 padding、`NavDestination` padding）；转场隐藏一级壳层 + `onShown/onHidden` 校正 `routes` 镜像消除旧页/Dock 侧边残影与回退空白。
- **刷新契约**：新增 `services/FeedQuery.ets`（`QuerySpec` 全字段入 `cacheKey`、按完整键隔离 in-flight、独立取消令牌、`latestSeq` 校验、四态与重试、`FEED_QUERY` 日志）；Ranking 刷新槽位对齐 For you 并绑定统一入口；`IllustGrid.items` 改 `@Prop`；Ranking 切周期/刷新清旧列表进 loading，翻页成功才提交页码。
- **搜索/详情媒体**：ArkTS 原始响应补齐画师 `profile_image_urls.medium`（旧解析按 `px_170x170` 为空）与小说 `body.novel.data[].url`；`ImageLoader.trim(protectKey)` 防误释放未 pin 的新 PixelMap；`UserRow/NovelRow/TagTile` 补 peek + pin/unpin + active；详情主图恢复渲染（IMG_LOAD success bytes 662783）。
- **真机复测**：浅/暗双态一级页顶栏边界均在状态栏下方零重叠，状态栏边缘浅 `(242,243,245)` / 暗 `(0,0,0)` 无白边；For you 滚动后标题 `y=192` 稳定；设备主题恢复 `system`。
- **已知遗留（不编造 PASS）**：状态栏“真透明”沉浸式形态（内容穿状态栏滚动）暂缓至后续沉浸式/看图页迭代，本轮不再回改壳层；搜索页全媒体/暗色完整截图与最终版转场逐帧录屏待补齐（截图不入 Git）。
- **红线复核**：未改 `shared/` Kotlin FFI 与 `akinterop` KSP；`libkn.so` 保持 `13,581,360 B`；未提交截图/录屏/临时产物；无新增模糊/遮罩/硬编码主题色；保持竖屏单轨、单一 `Stack` 根与 `COLOR_MODE_NOT_SET`。
- **文档**：删除 5 份临时 handoff/probe/readout 草稿，合并口径到 `docs/harmony-ohos-closeout.md`。

## 2026-12-26（第五十九轮）— 收口：底部 infra 四库 + Profile 右上角主题三态 + Settings 去 Theme + 词条治理

- **前置**：读本地 `.codex/skills/harmonyos-agent-skills`（`00-rules/rules.md`：ArkTS 严格类型 / 状态代际 / 路由 / 组件属性约束）+ 克隆并读三个社区 skills 仓库（GitCode harmonyos-agent-skills、GitHub linhay/harmony-next.skills、CoreyLyn/harmonyos-skills）；检索仓库既有约束（`common/Prefill.ets` 的 MAX_VALUE_LEN=200、白名单、占位符、锁定字段、不覆盖用户内容；`I18n.ets` 回退口径；`AppState` 的 COLOR_MODE_NOT_SET 语义）；上游 `Rinrroy/Pexiov` 只读对齐。
- **底层库 `harmony/entry/src/main/ets/infra/`（新增，含 FILL 占位）**：
  - `extensions/GripCapabilityGuard.ets`：运行时能力探测、120ms 防抖、辅助高亮（`shouldHighlight(scope)`）、永不吞点击、失败一律回落到 holdingHand=0；已接管 `Index` 的 start/stop（不再与光感材质开关耦合）。
  - `extensions/PrefillConstraintEngine.ets`：`PrefillProvider` + 本地约束校验器（白名单 / 占位符 / 长度 200 / 控制字符 / 裸 key / 锁定字段保护 / 失败回退基准值）+ `PrefillSourceRegistry`。
  - `theme/ThemeModeController.ets`：三态 `system | light | dark`、持久化键 `infra.theme.mode`、旧 `ui.theme` 一次性迁移（仅 light 迁移，默认保持 `system`/COLOR_MODE_NOT_SET）、`onSystemChange` 同步、异常回退 system。
  - `i18n/I18nRegistry.ets`：统一解析、占位符一致性、缺失/孤儿 key 审计、长词截断（MAX 200 + …）、受控预填补全（走 PrefillConstraintEngine）、主题三态词条与已移除 settings_theme* 孤儿清单。
  - `media-net/MediaNetClient.ets`：URL 规范化（thumb/detail/original）、内存 LRU + 磁盘 + in-flight 合并、API/CDN 通道隔离（CDN_CHANNEL_ID）、滑动暂停预取、并发上限 6、单卡重试 1、熔断（3 连失败/30s）、缓存兜底、宽高比锁占位 `aspectPlaceholderHeight`。
  - `FeatureSlots.ets`：`FEATURE_SLOT` 模板 + 已登记扩展位（i18nNamespace / prefillProviderId / gripEnabled / themeModeSupport / mediaTier / allowFallbackCache）。
- **「我的 / Profile」**：右上角新增紧凑三态主题开关（`circle_lefthalf_inset_filled` / `sun_max` / `moon`，SDK 真实符号并已注册 `Icon.ets` 映射；无文字，40vp 圆角按钮，避让状态栏/挖孔），点按走 `AppState.setTheme → ThemeModeController`，带 toast 与无障碍文案。设置卡片副标题「外观」→「显示」。
- **「设置 / Settings」**：移除 Theme 行、`cycleTheme` 方法与 `theme` state；段名「外观」→「显示」（新 key `settings_section_display`）；`AppState.updateAppearance` 不再写旧 `ui.theme`。
- **词条治理（base/zh_CN/en_US 各 354 条）**：删 6 个孤儿 `settings_theme*` + `settings_section_appearance`；新增 `theme_mode_light/dark/system/a11y/toast` 与 `settings_section_display`；`profile_entry_settings_sub` 改为「内容过滤、显示、下载、AI 翻译」/「Content filter, display, downloads, AI translation」；保持原单行 JSON 格式（diff 最小）。
- **播放器残留**：隐藏媒体来源页占位文案「播放列表地址」→「HLS 地址」；词条已是「独立媒体库 / 媒体源管理」，无「播放器」字样。
- **默认主题**：`AppState.theme` 字段默认 `'dark'` → `'system'`；`applyTheme` 发布 `themeMode` 到 AppStorage 供 Profile 开关同步。
- **验证**：`hvigorw assembleHap`（debug）BUILD SUCCESSFUL；装模拟器 LMR-AL00 实测：Profile 右上角 sun→moon→half 循环切换（浅/深/system 三态，整页即时换色）、设置页无 Theme 行且段名为 Display、推荐页无文字刷新图标与 4 槽 Dock 正常。截图 `D:\12.21\.shots\r59_profile.jpeg`、`r59_theme_next.jpeg`、`r59_theme_system.jpeg`、`r59_settings.jpeg`。
- **未触及**：`shared/` FFI（libkn.so 保持 12-22 版）；搜索分段/Dock 收敛为既有实现（双分段已 `clip(true)`+`flexShrink(1)`，编辑态已 `layoutWeight(1)` + Cancel `flexShrink(0)` + 省略号）。

## 2026-12-26（第五十八轮）— 审查 + 本地化填充/翻译预留下沉共享层 + 横屏弃用标记

- **横屏适配：完全放弃并标记**。代码审查确认活动代码已无横屏分支（`module.json5` 锁定 `orientation: portrait`，无 `landscape`/`sideRail`/600vp 切换）；仅剩 3 处注释仍提 Side Rail，已统一改为「已弃用（不维护、不复测）」（`DockSwitch.ets`、`DockHdsNative.ets`、`Glass.ets`）。`windowWidthVp` 保留作竖屏容器宽度/网格列数用途。
- **底层（shared/ Kotlin，KMP）新增 `translation/Prefill.kt`**：
  - `PrefillGuard`：占位符提取（%s/%d/%f，%% 忽略）与候选校验（key 白名单 / 语言匹配 / 空值 / 200 字上限 / 控制字符 / 裸 key / 占位符一致）。
  - `Prefill.apply(...)`：优先级合并 + 只填补缺失/未锁定字段 + 允许 key 兜底回退基准值，返回 `{scene, values, applied, skipped}` JSON（与 ArkTS `common/Prefill.ets` 同口径）。
  - `TranslationBatch.plan(...)`：**翻译批处理底层预留接口**（去重/trim/超长/空值/批大小 24 上限规划，不发起网络请求）。
  - 单测 `shared/translation/src/commonTest/.../PrefillTest.kt` 4 例，`:translation:jvmTest` 通过（4/4）。
- **未完成（如实）**：把 `prefillApply/prefillPlaceholders/translationBatchPlan` 暴露到 `PexiovCore` FFI 时，akinterop 1.2.0 的 KSP 生成目录（`build/generated/ksp/ohosArm64/ohosArm64Main/kotlin/`）在本机未能进入 `compileKotlinOhosArm64`（清了 bridge build 目录后连未改动的原桥接模块也复现 `Unresolved reference 'registerKNExports'`；`libkn.so` 与 `ffi_export.d.ts` 保持 12-22 原样未变）。该新增导出未编译进 `libkn.so`，ArkTS 仍用 `common/Prefill.ets`。修复方向：在 bridge 的 Gradle 配置里把 KSP 生成源根正确注册进 ohosArm64 编译源集（不要同时镜像 java/kotlin 两份，会 conflicting overloads）。
- 鸿蒙 `assembleHap`（debug）在改动后 `BUILD SUCCESSFUL`。

## 2026-12-26（第五十七轮）— 竖屏单形态 + 去除隐藏媒体播放器 + 本地化 / 预填 / 智感握持

- **工作区既有未提交改动汇总提交**（`387f2ce`）：`harmony/` 39 个文件，+2584 / −1591。
- **仅竖屏**：`module.json5` 的 `orientation` 由 `auto_rotation` 改为 `portrait`；移除横竖屏切换与 Side Rail 分支，保留 4 槽底部悬浮胶囊 Dock。
- **移除播放器**：删除 `HiddenPlayerPage.ets`、`HiddenPlayerController.ets`（AVPlayer 封装）；`hidden_media` HAR 仅保留本地资源库、媒体源管理与隔离存储；索引导出同步清理。
- **本地化**：新增 `common/I18n.ets`（跟随系统语言，缺失回退中文原文）+ `resources/{base,zh_CN,en_US}/element/string.json` 各 355 条；全部页面/组件/服务文案接入 `I18n.t/tf`，启动与系统语言变化时刷新。
- **本地预填**：新增 `common/Prefill.ets`（白名单、长度、占位符一致性、语言匹配、锁定字段不覆盖），搜索页接入占位/候选预填。
- **智感握持**：新增 `common/AdaptiveHand.ets`（`MultimodalAwarenessKit` holdingHandChanged 探测，不支持自动降级）；`Index` 启停、`RecommendPage` 顶栏辅助高亮；`module.json5` 增 `ohos.permission.DETECT_GESTURE`。
- **验证（如实）**：Debug 构建 `BUILD SUCCESSFUL`（`hvigorw assembleHap`）；新包 `entry-default-signed.hap` 16,998,341 B 已装模拟器 LMR-AL00，启动/推荐页/Dock/设置页英文本地化截图核对正常。因应用已锁竖屏，横屏项不再复测。
- 文档：README 移除横屏/侧栏为当前特性表述（截图标注留档）、已知问题去掉横屏刷新项、特性补多语言/预填/智感握持/仅竖屏。

## 2026-12-26（第五十六轮）— README 下载入口切到 debug-1222

- `README.md` 下载段：主推荐改为最新 Release `ohos-v1.6.119-debug-1222`（2026-12-22 · ArkUI 原生重构），主下载行改为 `Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap`（16,965,027 B / `cd6728e4…`，直链指向该 Release 资产）；旧 Release `ohos-v1.6.119` 的签名/未签名两行标注「旧归档」保留；`hdc install -r` 命令改用 debug-1222 文件名，并注明仓库内原名包与 debug-1222 字节一致。仅文档，无代码 / HAP 改动。

## 2026-12-22（第五十五轮）— Release 说明规范化

- 重写 Release `ohos-v1.6.119-debug-1222` 说明为标准结构：安装包与 SHA-256 校验表、更新内容（界面 ArkUI 对齐 / 悬浮胶囊 Dock 与 Side Rail / 搜索与设置细节）、已知问题、校验与文档链接；标题补注「ArkUI 原生重构」。资产与 tag 不变。

## 2026-12-22（第五十四轮）— GitHub Pages 落地页（docs/index.html）

- 新增 `docs/index.html`（单文件自包含；玻璃拟态 + 底部悬浮胶囊 Dock 导航，呼应应用 UI）：Hero（版本 / 体积 / 架构 / API 26）、6 张特性卡、7 竖屏 + 2 横屏真机截图、下载卡（HAP 文件名 / 大小 / sha256 / 复制 `hdc install` 命令 / 安装步骤）、页脚（AGPL-3.0、上游与两仓库链接）。
- 新增 `docs/.nojekyll`、`docs/assets/site/icon-512.png`（由 AppScope `foreground.png` 的 P 字形合成 512px 圆角渐变图标）。
- GitHub Pages 源设为 `main` 的 `/docs`，站点 https://trusts3596-create.github.io/Pexiov-ohos/ ；仓库 Homepage 指向该地址；`README.md` 下载段补一行在线主页入口。
- 新建 Release `ohos-v1.6.119-debug-1222` 并上传 `Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap`（16,965,027 B / `cd6728e4…`），站点下载按钮直链该资产。
- 仅文档 / 站点资源，无 ArkTS 代码与 HAP 改动。

## 2026-12-22（第五十三轮）— README 截图更新：ArkUI 原生重构后界面

- `docs/assets/ohos/arkui_*.jpg` 新增 9 张真机截图（竖屏 推荐 / 排行 / 搜索 / 搜索输入 / 我的 / 设置 / 浏览历史；横屏 推荐 / 我的 胶囊 Side Rail），取自 debug-1222 包（`CD6728E4…`）。
- `README.md` 截图章节新增「ArkUI 原生重构后界面」小节，旧截图标注为「早期迭代」；特性列表补记整体 UI 已按官方 ArkUI 重构（`List`/`ListItemGroup`、`SymbolGlyph`、语义色/字号、`stateStyles`/`clickEffect`、悬浮胶囊 Dock / Side Rail）。无代码与 HAP 改动。

## 2026-12-22（第五十二轮）— 小收尾：竖屏悬浮胶囊收窄外边距 + 横屏纵向悬浮胶囊侧栏 + 设置页副标题防挤压/对比度

- **竖屏悬浮 Dock（<600vp，`components/DockHdsNative.ets`）**：`barFloatingStyle.barWidth` 竖屏档 `smallWidth 296→360`、`mediumWidth 360→384`（426vp 竖屏左右外边距 ~65→~33vp，4 槽位 ≈90vp 等分、居中；`barHeight(58)` 保持 56–60vp，IMMERSIVE 材质/语义色/官方光效不变；未加 `.barWidth()` 属性，避免再触第 51 轮「覆写竖屏胶囊宽度」坑）。
- **横屏悬浮 Side Rail（>=600vp，同文件）**：
  - 实测否定直接方案：HdsTabs 官方 `barFloatingStyle` 纵向不生成胶囊背板——`r70a_land`（纵向 floating + `barBackgroundBlurStyle(NONE)`）只剩透明悬浮图标列，`r71a_land`（纵向 floating + 官方 blur）退回整条矩形灰带（已验证两版均已废弃）。
  - 最终：`build()` 外包 `Stack`，首子节点新增 `@Builder sideCapsuleBackdrop()`——68×216vp 全圆角（34vp）胶囊居中于 HdsTabs 纵向栏 96vp 槽内，上下各留 ~104vp 安全边距；`backgroundBlurStyle(dockBlurStyle(mode), scale)` 沿用 off/balanced/frosted 官方材质档位 + 语义底 `sys.color.ohos_id_color_component_normal` + 0.5vp 发丝 `sys.color.ohos_id_color_list_separator`（无渐变/手绘光圈/贴边实色带）。
  - 图标/标签/选中态仍由 HdsTabs 原生纵向栏（`vertical` + `BarPosition.Start`，`icon_emphasize`/`font_primary`/填充符号）渲染 → 原生选中态与对比度不丢；`barBackgroundBlurStyle(NONE)` + `.barOverlap(!isLandscape())` 保持 → 内容区仍按 96vp 侧栏避让（r70a 实测内容左缘 118vp、推荐/排行/搜索/我的 零裁切），底部无 Dock 组件（横竖互斥不变）；竖屏背板 opacity 0 + hitTest None，节点常驻避免旋转重建页面。
  - **最底缘浅色残条 = 系统手势指示条**（非 Dock 占位）：`entryability/EntryAbility.ets` 新增 `trackLandscapeIndicator()`，官方 `window.setSpecificSystemBarEnabled('navigationIndicator', !landscape)` 横屏隐藏、竖屏恢复（`windowSizeChange` 驱动，try/catch + promise catch 兜底）。
- **设置页副标题（`pages/SettingsPage.ets`）**：`switchRow` 改 `Row({ space: 10 })`（防副标题顶到 Toggle）；副标题 `Theme.textMuted→Theme.textSecondary`（`text_tertiary`→`text_secondary`，提升深浅色对比度）+ `maxLines(2)` + `TextOverflow.Ellipsis`（防挤压）；`linkRow` 副标题同步 textSecondary；「显示「星标」入口」副标题精简为「在「我的」页显示星标入口与角标；关闭后隐藏该入口（本地数据保留）」（`showMineFavorites` 显隐逻辑零改动）。
- **红线守卫**：`COLOR_MODE_NOT_SET` 与 API 26 语义资源、`DockHdsNative/DockGlassCustom` 双轨隔离与横竖屏互斥、搜索页动画/转场（未触碰）、看图红圈、`showMineFavorites`、四入口单点直达、`NavPathStack` 与业务请求均未改；「我的」及星标/下载队列/设置/浏览历史 的 `List`/`ListItemGroup`/`divider`/`SymbolGlyph`(Icon)/`stateStyles` 第 50–51 轮已就位，本轮复核无缺。
- **构建/产物**：clean + assembleHap 0 error / 14 warn（全部为既有 `DockGlassCustom` API26-vs-compat23 提示；`artifacts/build_r73_clean.log`、`build_r73.log`、`build_r74.log`）。最终 HAP 16,965,027 B（`artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`，旧 r67 包回存 `…-20261222-1845-r51.hap`）已 `hdc install -r` 装机。对外分发另存 debug 时间后缀包 `artifacts/Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap`（同一 sha256 `CD6728E4…`；README 引用的原文件名保留不动），对应 tag `ohos-v1.6.119-debug-1222`。
- **真机验收（如实）**：r70a/r71a 实验版已实测（纵向栏透明、图标中心 47.3vp = 96vp 槽中心、内容避让 96vp 零裁切）；之后 19:05 设备进入锁屏（开发者模式下 `aa start` → 10106102 screen locked，`power-shell wakeup` / `uitest` 上滑无法解锁），**最终 r74 包的横屏胶囊背板目视、手势条隐藏、竖屏 360 档宽度未能在真机截屏复验**，待用户解锁后按复测步骤人工确认。

## 2026-12-22（第五十一轮）— 「我的」页 + 全部二级界面对齐官方 ArkUI（官方字号体系 / 分组卡片 / 按压反馈）+ 横屏 >=600vp 侧栏遮挡根因修复

- **背景**：按用户下发的「我的 + 二级界面全面对齐官方 ArkUI」专项任务做最小增量；随后按用户 4 张横屏实拍追加侧栏遮挡根因修复。
- **官方字号体系**（`$r('sys.float.ohos_id_text_size_*')` 替换硬编码数字字号；取值核对 SDK previewer `resources.txt`：headline6 30vp / headline7 24vp / headline8 20vp / headline9 18vp / sub_title3 14fp / body1 16fp / body2 14fp / body3 12fp / caption 10vp / caption1 10fp / button2 14fp / button3 12fp）：
  - `pages/ProfilePage.ets`：页标题 headline6、昵称 headline9、UID body3、退出/登录按钮 button2、统计栏「标签 body3 + 数值 sub_title3」、行标题 body1 + 副标题 body3 + 角标 caption；结构（List / ListItemGroup / divider / stateStyles / 单点直达）沿用第 50 轮。
  - `pages/SettingsPage.ets`：sectionTitle body3、switchRow/linkRow 标题 body1 + 副标题 body3、作品列数 ± headline8、Dock 模糊度 chips body3 且未选中底 `Theme.glass`→`Theme.bgElevated`（原来与卡片同色不可见）、屏蔽行/隐藏媒体/关于各行字号统一、按钮 button2/button3；`linkRow` 与「版本」行新增 `stateStyles` 按压反馈（pressed→`Theme.bgElevated`）。
  - `pages/HistoryPage.ets`：行标题 body1 Medium、用户名 body3、行尾新增 `ICON_FORWARD` 箭头、`stateStyles` 按压反馈；空态改分组卡片（标题 + 说明）。
  - `pages/DownloadsPage.ets`：逐条 `Theme.glass + glassBorder` 胶囊 → 官方 `List + ListItemGroup` 分组卡片（bgCard + Radius.group + clip + 0.5vp divider startMargin 16）；汇总行并到「暂停/继续」同行左对齐；两枚按钮统一 `Theme.bgElevated`；空态改分组卡片；`setPaused/retryAll/clearCompleted/retry/1.2s 刷新` 逻辑零改动。
  - `pages/FavoritesPage.ets`：`asRoute`（实际唯一入口）不再叠 `GlassHeader`（原先与原生 NavDestination 标题栏重复/割裂）→ 原生文档流注记行（左「共 N 条 · 长按卡片可移除」+ 右「同步公开收藏」）；非 route 分支保持原 GlassHeader；网格 / 长按移除确认 / 公开收藏同步逻辑零改动。
- **横屏 `>=600vp` 侧栏遮挡根因（`components/DockHdsNative.ets`）**：`HdsTabs` 的 `.barOverlap(true)` 之前横竖屏无条件开启 → 横屏官方侧栏叠在 TabContent 上、内容仍按整屏宽排版，推荐/排行/搜索/我的 4 页左缘被侧栏吃掉。改 `.barOverlap(!this.isLandscape())`（竖屏悬浮胶囊才叠内容；横屏交回 Tabs 布局把侧栏宽计入内容区）。⚠ 同轮曾加 `.barWidth(isLandscape ? 88 : '100%')`，真机发现竖屏悬浮胶囊宽度被覆盖成半屏，已回退（横屏用 HdsTabs 侧栏默认宽）。
- **真机验收（18:20–18:45，LMR-AL00）**：Clean 0 error / 13 warn（全为 DockGlassCustom API26-vs-compat23 既有提示；`build_r65*/r66*/r67*`）。r51 包 16,952,893 B `63694d76…`（旧 r50 包回存 `…-1820-r50.hap`）；r66 包（含已回退的 barWidth）作废；最终 r67 包 16,952,852 B `33dbdbb3…`（r51 包回存 `…-1820-r51.hap`）。
  - 竖屏（最终包）：`r68a_portrait`（悬浮胶囊正常）、`r65e_mine_portrait`（我的页新字号）、`r65f_favorites`（星标，原生导航栏无重复标题）、`r67a_downloads`（下载队列空态分组卡）、`r67b_settings`（设置，chips 可见、字号统一）、`r67c_history`（历史，标题 Medium + 用户名 + 箭头）。
  - 横屏（`barOverlap` 修复后的 r66 包，另带 88vp barWidth）：`r66c_land`（排行）、`r66d_land_rec`（推荐）、`r66e_land_search`（搜索）、`r66f_land_mine`（我的）——4 页左缘零裁切；`r66g_land_to_portrait` 横→竖 Dock 恢复。撤 barWidth 后的 r67 包横屏待人工复测（侧栏为 HdsTabs 默认宽，与 88vp 同级）。
  - 底部「浅色条」= 系统手势指示条（横屏居中约 27% 屏宽，非 Dock 占位）；横屏 `barPosition(Start)+vertical`，底部无 Dock 组件。
- **红线守卫**：`COLOR_MODE_NOT_SET`、语义资源、`DockHdsNative/DockGlassCustom` 双轨隔离（只改 HdsTabs 轨 barOverlap 一个属性，未删轨）、看图红圈、`showMineFavorites`、星标/下载队列/设置/浏览历史单点直达、`NavPathStack` 与业务请求、本地计数逻辑均未触碰。

## 2026-12-22（第五十轮）— 专项微调：HDS 悬浮 Dock 瘦身 + 搜索二级返回过渡统一 + 「我的」页对齐官方 ArkUI 列表

- **背景**：按用户下发的专项微调任务（reference：`sample_in_harmonyos`）做三项最小改动，不扩 scope。
- **1. 悬浮 Dock 瘦身（`components/DockHdsNative.ets`，仍走 HdsTabs IMMERSIVE 官方材质）**：
  - `.barHeight(56 + 手势条)` → `.barHeight(58)`（实测胶囊由 ~89vp 压到 ~59vp，落在 56–60vp 区间）；底部避让仍由 `barFloatingStyle.barBottomMargin = bottomIndicatorHeight` 负责；
  - `barFloatingStyle.barWidth: HdsBarWidthRangeOptions`（`smallWidth 296 / mediumWidth 360 / largeWidth 420`，API 6.1.0(23) 官方字段）→ 426vp 竖屏胶囊实测 ~289vp 宽（原默认 ~322vp），左右各 ~65vp 留白，居中悬浮；横屏 `.vertical+barPosition(Start)` 侧栏不传 floatingStyle，互斥不变；
  - 4 槽位 `BottomTabBarStyle.labelStyle(font: 10vp Medium)` + `padding(0)` + `verticalAlign(Center)`，紧凑态垂直居中、槽位等分热区不变；未改材质/语义色/双轨开关。
- **2. 搜索二级返回过渡（`pages/SearchPage.ets`）**：
  - 新增 `SEARCH_TRANSITION_MS = 200`（官方 180–220ms easeOut），`idleArea / editingArea / results / 标题行 / 取消 / 焦点环 / 顶栏 padding` 的 7 处时长（原 150/160/180/200/220 各写各的）统一取该常量；
  - 结果区入场去掉 `OPACITY`（改纯 `translate({y:8})`，与第 49 轮 idle/editing 一致，杜绝返回瞬间半透叠影）；出场一律 `TransitionEffect.IDENTITY` 不变（第 43 轮约束）；
  - 新增 `Scroller contentScroller` + `resetContentScroll()`：`setEditing` / 退出结果态 / `doSearch(reset)` 时把滚动位置复位到顶部（返回上级不再停在半截内容上二次重排）。
- **3. 「我的」页对齐官方 ArkUI 列表（`pages/ProfilePage.ets`，数据绑定与入口逻辑零改动）**：
  - 顶部资料卡：头像 48→56vp、昵称 19vp、`space 16/14`、padding 18/16；统计栏拆「标签（secondary 12）+ 数值（primary 13 Medium）」并加 18vp 间距，层级与呼吸感更清楚；
  - 列表行：图标 22vp、标题 16vp Medium、副标题 12vp muted、行 padding 14/16/12；角标改 `minWidth 22 + lineHeight 18 + fontSize 11 + Medium + textAlign Center`，与箭头 `VerticalAlign.Center` 对齐；`ListItemGroup.divider` 由 `startMargin 16` 改 `50`（与标题文字起点对齐，官方列表分割线规范）；
  - 新增官方 `stateStyles` 按压反馈（normal 透明 / pressed `Theme.bgElevated`），`hitTestBehavior(Block)` + `onClick` 单点直达保持原样。
  - 红线保持：`showMineFavorites` 条件入口、星标/浏览历史/设置/下载队列单次点击直达、`favoriteCount`/`historyCount` 数据绑定与「隐藏媒体」解锁入口均未动。
- **真机验收（17:46–17:52，竖屏，LMR-AL00）**：Clean + `assembleHap` 0 error / 14 warn（全部既有 `DockGlassCustom` API26-vs-compat23 提示，`artifacts/build_r62_clean.log` + `artifacts/build_r62.log`）；新 HAP 16,940,518 B / sha256 `b9aac1c6…`（旧包回存 `…-1727-r49.hap`），已 `install -r` 并冷启。证据：`r50a_dock.jpeg`（瘦身后 59vp 悬浮胶囊 + 真实玻璃折射，左右 ~65vp）、`r50b_mine.jpeg`（新资料卡/角标/分割线）、`r50c_search_idle.jpeg`、`r50d_search_edit.jpeg`（编辑态 Dock 隐藏）、`r50e_back_t1.jpeg`（返回无叠影 + Dock 恢复）、`r50g_results.jpeg`/`r50m_results_back_t1.jpeg`（历史→结果→返回主页面，输入词保留、无残影）、`r50o_settings.jpeg`/`r50p_favorites.jpeg`（我的→设置 / 我的→星标 单点直达）。横竖屏旋转仍无 hdc 指令，待人工复测。
- **红线守卫**：`COLOR_MODE_NOT_SET`、语义资源、双轨隔离（`DockSwitch`/`DockGlassCustom` 未动）、`>=600vp` 侧栏互斥、看图红圈、`NavPathStack` 路由、排行光标拖拽、搜索三板块与业务请求均未触碰。

## 2026-12-22（第四十九轮）— 算力档位排查 + 官方 HdsTabs IMMERSIVE 悬浮轨切为默认 + 搜索编辑态/返回过渡优化

- **光感反馈排查（真机 probe：`EntryAbility.logMaterialProbe()` → hilog）**：
  `materialProbe immersive=false level=2 state=0 type=2 hdsTypes=[101] osApi=260001`
  → `uiMaterial.isImmersiveMaterialSupported()=false`、`getGlobalMaterialLevel()=SMOOTH(2，低算力档)`：按 API 26 文档 `lightEffect` 仅高/中算力设备生效，本机 `uiMaterial` 光感为官方 no-op（第 48 轮自绘轨「无光感反馈」根因）；同时 `hdsMaterial.getSystemMaterialTypes()=[IMMERSIVE]`——HDS 官方材质仍可用，原生悬浮/光影走 HdsTabs 轨。
- **Dock 切官方轨（`common/DockSwitch.ets` `USE_HDS_DOCK: false → true`）**：
  - `DockHdsNative.ets` 照抄官方样例 `sample_in_harmonyos`（`features/abilitycommon/.../HomeView.ets`、`componentdetailview/tabview/component/TabBuilder.ets`）：`HdsTabs` + `BottomTabBarStyle.of({normal, selected}, label).labelStyle({unselectedColor: $r('sys.color.font_primary')}).padding({bottom:0})`，`SymbolGlyphModifier` 单色渲染（`SymbolRenderingStrategy.SINGLE` + `sys.color.icon_primary / icon_emphasize`）；`.barOverlap(true)`、`.barFloatingStyle({ adaptToHandedness: true, barBottomMargin: indicator>0?indicator:$r('sys.float.padding_level8'), systemMaterialEffect: { materialType: IMMERSIVE (off→NONE), materialLevel: ADAPTIVE (frosted→EXQUISITE) } })`、`.barHeight(56+手势条 / 横屏 '100%')`、`.divider(FOLLOW_SCROLL / 横屏 NONE)`；竖屏底部悬浮胶囊，`>=600vp` `.vertical(true)+.barPosition(Start)` 官方侧栏（横竖屏均由官方组件装配，互斥）。
  - `Index.ets`：`DockGlassCustom` 条件补 `!USE_HDS_DOCK &&`（防双 Dock 叠加）；备用 `DockGlassCustom.ets` 保留未删（双轨隔离红线）。
  - `EntryAbility.ets`：新增 `logMaterialProbe()`（启动打印沉浸材质能力/全局算力档/应用材质配置/HDS 支持类型/系统 API 版本）。
- **搜索编辑态与返回过渡优化（`SearchPage.ets`）**：
  - 去掉 `idleArea / editingArea / 标题行 / 取消` 入场过渡中的 `OPACITY` 淡入（用户截图整页「发白」为退出编辑态时整页淡入 / 被打断的半透状态）→ 改为纯 `translate` 位移入场，出场仍 `IDENTITY`（保持第 43 轮无残影约束）；
  - 搜索行 `padding.top` 0↔14 加 `.animation({ 200ms, EaseOut })` 平滑过渡；
  - 编辑态「搜索建议」改为官方分组列表观感：单卡片容器 + `Divider` 发丝分割线。
- **真机验收（17:20–17:27，竖屏）**：HDS 悬浮胶囊真实折射（`r62a_hds.png`/`r62b_launch.png`）；原生选中切换 推荐→排行→搜索→我的（`r62c_rank.png`/`r62d_search_idle.png`/`r63h_mine.png`）；滚动收起/恢复（`r63c_scroll_hide.png`/`r63d_scroll_show.png`）；点搜索框编辑态正常（`r62e_search_edit.png`）、返回无发白（`r62f_back_t1.png`/`r62g_back_t2.png`）；历史→结果→返回（`r63a_results.png`/`r63b_results_back.png`）；卡片→详情→返回（`r63e_detail.png`/`r63f_pop_mid.png`/`r63g_pop_end.png`）；设置单点即进/返回（`r64a_settings.png`/`r64b_settings_back.png`）；干净包复验（`r64c_clean.png`）。横屏（>=600vp）官方 vertical 侧栏无 hdc 旋转指令，待人工旋转复测。
- **构建/产物**：Clean + `assembleHap` 0 error / 14 warn（全部为既有「API 26 符号 vs compatibleSdkVersion 6.1.0(23)」官方兼容性提示，`artifacts/build_r61_clean.log`）；签名 HAP 16,936,390 B / sha256 `09166e6e7d66f1903977e2d8990c2550153b878cc1af2265999eb9f2b017a798`，旧包 `…-1726-r48.hap`（git 导出），Downloads 已刷新，已装真机。
- **红线守卫**：`COLOR_MODE_NOT_SET`、看图红圈、「我的」页单点契约、`NavPathStack` 路由、双轨隔离、排行光标拖拽均未触碰（注：切 HdsTabs 轨后 `DockGlassCustom` 与旧 `sideRail` 仅作备用轨保留）。

## 2026-12-22（第四十八轮）— Dock 换 API 26 官方系统沉浸材质 + 真胶囊圆角 + 官方光感反射

- **背景**：用户反馈「底部 dock 栏的原生悬浮效果呢、我不要这种绘制的 😭」——第 45/46 轮的 `backgroundBlurStyle + scrim + 发丝描边 + shadow` 虽全为官方属性，但属手动组装；本轮改为 **API 26 官方 `@ohos.arkui.uiMaterial` 系统沉浸材质单点接管**（用户随后续提：调整圆角与玻璃反射光）。
- **官方 API 实查（本地 SDK）**：`@ohos.arkui.uiMaterial.d.ts`（26.0.0）：`ImmersiveMaterial` + `ImmersiveOptions{style: ULTRA_THIN/THIN/REGULAR/THICK/ULTRA_THICK 五档, materialColor, applyShadow, interactive, lightEffect}`；通用属性 `CommonMethod.systemMaterial()`（common.d.ts:24787）生效时由系统接管背景/描边/阴影（低算力档经 backgroundColor/border/shadow 链实现，高算力档经 materialFilter）；`isImmersiveMaterialSupported()` 真机 LMR-AL00 返回 true（固件已升 API 26）；`lightEffect` 为触摸光感反射（官方默认白色高光，SDK 注明仅高/中算力生效）、`interactive` 为交互形变（全算力档生效）。
- **改动（`DockGlassCustom.ets` + `Radius.ets` 注释）**：
  1. 新增 `systemMaterialOn()` 能力守卫 + `dockSystemMaterial()`：模糊三档映射官方厚度（off→ULTRA_THIN / frosted→THICK / balanced→REGULAR）+ `materialColor: dockScrim()` + `applyShadow` + `interactive: true` + `lightEffect{color: White}`；
  2. 材质生效时基础链互斥降参：`backgroundBlurStyle(NONE)`、border/shadow 置零、`backgroundColor(dockScrim())` 保留——真机三轮实证：裸材质近不可见 → 仅 materialColor 仍过透 → **materialColor + scrim 同色双写才有可读玻璃底**；不支持设备自动回退第 45/46 轮 blur+scrim 旧链路（互斥不叠加）；
  3. 圆角真胶囊化（用户续要求）：壳体/动态模糊层/发丝层 `Radius.large`(24vp)→`Radius.capsule`（60vp 高钳半圆 30vp），滑块 `Radius.group`→`Radius.capsule`（52vp 钳 26vp），全部几何语义 token、零硬编码。
- **真机验收（16:40–16:42，竖屏）**：真胶囊悬浮 + 插画在玻璃内折射透出（`r59a_dock.png`）；拖拽 200→700px 滑块跟手吸附「搜索」页（`r59b_drag.png`/`r59c_landed.png`）；滚动收纳第 58 包已验（`r58e_dock.png`）。`lightEffect` 触摸光变为动态效果无法静态截图取证：LMR-AL00 若属低算力档该参数为官方 no-op（`interactive` 形变全档生效），如实记录、无手绘替代。
- **构建/产物**：Clean + `assembleHap` exit 0 / **0 error / 14 warn**（`artifacts/build_r59_clean.log`；警告全部为同类「API 26.0.0 符号 vs compatibleSdkVersion 6.1.0(23)」官方兼容性提示，r58 引入 uiMaterial 起即存在，运行时 `isImmersiveMaterialSupported()` 守卫兜底，未动工程 SDK 配置）；签名 HAP 16,927,684 B / sha256 `837e13ad3582dfb098480c62669557295ec9daabe0fbd91ed0a2d5d51c79a0df`，旧包 `…-1640-r47.hap`（git 导出），Downloads 已刷新，已装真机。
- **红线守卫**：双轨隔离（`DockSwitch`/`DockHdsNative` 未动，翻开关可切官方 HdsTabs 轨）、`COLOR_MODE_NOT_SET`、看图红圈、「我的」页契约、`NavPathStack` 路由、搜索三板块与 IDENTITY 出场、排行光标拖拽均未触碰。

## 2026-12-22（第四十七轮）— 搜索分类/排序胶囊换官方 SegmentButton（参考代码工坊示例）

- **示例来源**（用户指定 GitCode `HarmonyOS_Samples/sample_in_harmonyos`，即「HarmonyOS 代码工坊」三层模块化工程 products→features→common）：挑选 `features/componentlibrary/src/main/ets/component/SegmentButtonComponent.ets`——官方 `@kit.ArkUI` 的 `SegmentButton + SegmentButtonOptions.capsule`（`$selectIndex` 双向 + `@Watch` 回调 + `$r('sys.color.*')/sys.float.*` 语义资源 + `WithTheme`），以及 `viewmodel/ComponentListState.ets`（状态类与 ViewModel 分层）。本仓库该示例是**搜索分类/排序胶囊组的官方等价控件**。
- **本地 SDK 核对**：`@ohos.arkui.advanced.SegmentButton.d.ets` 存在（另有 SegmentButtonV2）；`SegmentButtonOptions` 为 `@Observed` 类、`static capsule()` 工厂（API 11+）；组件成员 `@ObjectLink options` + `@Link selectedIndexes` + `onItemClicked?: Callback<number>`（**必须走构造参数，不能链式调用**，编译实错两次后确认）；默认选中底色即 `$r('sys.color.ohos_id_color_emphasize')`、选中文字 `ohos_id_color_foreground_contrary`——与既有 accent 视觉一致，**全部用官方默认色，零自定义颜色**；API 26 新增 `backgroundSystemMaterial` 官方系统材质字段（本轮未启用，留作后续）；官方示例显式设宽（`.width('60%')`）——SegmentButton 默认铺满容器，无约束会塌缩（真机实证排序板初始未渲染）。
- **改动（仅 `SearchPage.ets`）**：分类组与排序组（独立玻璃板块容器不变：blur 档位 + headerScrim + cardBorder 发丝）内部自绘 Text 胶囊替换为官方 `SegmentButton`；`@State categoryOptions/sortOptions`（capsule 三项文本）+ `@State categoryIndex/sortIndex`（`@Link` 双向）；`onItemClicked` → `selectMode(CATEGORIES[index])` / `sort=index + doSearch`（业务逻辑零改动）；`selectMode` 同步 `categoryIndex`；宽度规则：分类板 `layoutWeight(1)` + SegmentButton `width('100%')`、排序板固定 216vp；删除自绘 `SortChip/SORTS` 与 `SEGMENT_*` 导入。
- **真机验收（16:18–16:22，竖屏全过）**：两组官方分段控件并排渲染（作品+热门选中，`r57b_seg.png`）；点「画师」→ 官方选中胶囊动画迁移 + 排序组按模式隐藏（`r57_final2_seg.png`）；切回作品 → 排序组出现 → 点「最新」→ sort 联动（`r57b2_seg.png`）；搜索框聚焦/取消、悬浮 Dock、返回推荐页均正常。
- 红线守卫：搜索提交/联想/历史逻辑、路由、`COLOR_MODE_NOT_SET`、看图红圈、双轨隔离、「我的」页契约均未触碰；排行页光标拖拽（第 42 轮）与 IDENTITY 出场（第 43 轮）未动。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r57.log`，中间编译错为 `onItemClicked` 须走构造参数）；签名 HAP 16,921,669 B，旧包 `…-20261222-1615-r46.hap`（git 导出），Downloads 已刷新，已装真机。

## 2026-12-22（第四十六轮）— Kimi 接手收口：删除 Dock 手绘高光渐变层 + 全项真机验收

- **第一步只读盘点结论**（未改文件）：双轨隔离完整（`USE_HDS_DOCK=false` 悬浮轨默认、HdsTabs 轨备用）；4 个问题点中②横竖屏互斥（横屏 Dock 条件不挂载=彻底卸载）、③搜索 IDENTITY 出场（43 轮）、④排行光标拖拽（42 轮）代码均已达标，仅①悬浮 Dock 有 1 处手绘残留；SDK 官方能力核对沿用既有实查（`backgroundBlurStyle/BlurStyleActivePolicy` 直用；HdsTabs 悬浮材质在 LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` 运行时降级被用户否决；`barPosition/vertical` 备用轨已透传；无 lux→材质/滑块拖拽官方 API）。
- **唯一代码改动**（`DockGlassCustom.ets:309-319`）：删除折射手绘高光渐变层 `linearGradient`（3 个硬编码 hex `#1FFFFFFF/#0AFFFFFF/#00000000`），外层装饰保留纯 `dockBorder` 发丝描边层；Dock 材质链收敛为官方 `backgroundBlurStyle`（模糊档位）+ `dockScrimFor` 同色系半透（动态 alpha 无法用 `$r` 表达，token 降级）+ `dockBorder` 发丝 + 官方 shadow + 语义滑块（`Theme.bgElevated`/accent）+ 官方 `backdropBlur` 动态模糊层；`DockGlassCustom.ets`/`DockHdsNative.ets` 全文 0 处硬编码 hex。
- **真机验收（LMR-AL00，16:04–16:06，竖屏全过）**：
  1. 悬浮胶囊 Dock：大圆角 + 左右/底部间距 + 下方插画在毛玻璃内透出、发丝描边、语义滑块，无贴底白条、无手绘高光层仍通透（`r56_dock.png`）；
  2. 搜索页聚焦（`focused=true`）→ 点「取消」退出：无搜索历史半透残影、无「清空/取消」节点残留、右侧仅完整「搜索」无半截「消」、三独立胶囊板块清晰（`r56_search_top.png` + 布局 dump）；
  3. 排行页光标拖拽（日排行→月排行松手吸附选中）、连点 4 次追帧无裁切（`r56_drag_chips.png`/`r56_taps_chips.png`）；
  4. Dock 快拖（排行→我的，3000px/s）速度吸附命中「我的」页不丢目标。
  横竖屏互切 3 次：真机无 hdc 旋转指令，互斥逻辑为代码级确认（横屏 Dock 条件不挂载、侧栏条件挂载），待人工复测。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r56.log`）；签名 HAP 16,923,945 B / sha256 `30487c86206d0596d7435f3cd89d010fa5906b991293aac0026c8562ae3eed6e`，旧包 `…-20261222-1610-r45.hap`（git 导出），Downloads 已刷新，已装真机。
- 红线守卫：`COLOR_MODE_NOT_SET`、语义资源、看图红圈、「我的」页单点契约、`NavPathStack` 路由、双轨隔离、业务请求/占位器均未触碰。

## 2026-12-22（第四十五轮）— 紧急回修：恢复悬浮胶囊毛玻璃 Dock（拒绝降级白条）

- **背景与决策**：第 44 轮官方-only 切换后，LMR-AL00 因缺 `ohos_hmos_hds_tab_pattern` 把 HdsTabs 降级为贴底、左右拉满、实色白的标准整宽 TabBar，用户明确拒绝该形态并要求恢复**悬浮大圆角胶囊 Dock**（左右/底部安全间距 + 官方模糊材质 + 下方内容隐约透出），且红线要求「保持 `DockHdsNative.ets` / `DockGlassCustom.ets` 双轨隔离」→ 本轮**选择性回退第 44 轮的壳层删除**（第 44 轮「彻底放弃手绘」与用户最新指令冲突，以最新指令为准，如实记录）。
- **改动（`git checkout 2854987 --` 四文件恢复，DockHdsNative 保留第 44 轮官方侧栏增强）**：
  1. `components/DockGlassCustom.ets` 恢复——悬浮胶囊容器（宽 94%、maxWidth 560、底部避让 `max(indicatorHeight-8,12)`、`Radius.large` 大圆角）、官方 `backgroundBlurStyle(COMPONENT_REGULAR/THICK 档位)` + 同色系 scrim token（`dockScrimFor`）+ `dockBorder` 0.75vp 发丝描边 + 官方 shadow + 语义滑块（`Theme.bgElevated`/accent）——**无实色纯白底、无手绘渐变贴图**，即用户要的「官方半透模糊 + 语义材质 + 发丝描边」悬浮胶囊；
  2. `common/DockSwitch.ets` 恢复（`USE_HDS_DOCK=false` 默认自绘悬浮轨，官方 HdsTabs 轨保持备用、开关可切）；
  3. `pages/Index.ets` 恢复双轨装配（自绘轨：竖屏悬浮 Dock 覆盖层 + 横屏自绘 Side Rail 严格互斥、底栏彻底卸载；官方轨备用）；
  4. `common/DockBlur.ets` 恢复 `dockBlurFactor()`；
  5. `components/DockHdsNative.ets` **保留**第 44 轮新增的官方 `.barPosition(Start/End)+.vertical()` 横竖屏属性（备用轨增强，不影响默认轨）。
  第 39–43 轮成果（搜索三板块/官方焦点环、排行光标拖拽、IDENTITY 出场）不受影响。
- **真机自测（15:54–15:55，已过）**：重启应用 → 悬浮胶囊 Dock 恢复（`r55_home.jpeg`：我的页，左右边距/底部避让/大圆角/语义滑块）；切推荐页滚动卡片至 Dock 后方 → 胶囊内隐约透出卡片边缘，无贴底白条（`r55_dockzone.png`）。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r55.log`）；签名 HAP 16,923,722 B，旧包 `…-20261222-1600-r44.hap`（git 导出），Downloads 已刷新，已装真机。

## 2026-12-22（第四十四轮）— 彻底放弃手绘 Dock，全面切换 API 26 官方原生实现

- **已删除的手绘代码/文件清单**：
  1. `components/DockGlassCustom.ets` **整文件删除**（自绘悬浮毛玻璃 Dock：手绘底板/折射高光渐变层/滑块/动态 backdropBlur/速度吸附拖拽，约 345 行）；
  2. `common/DockSwitch.ets` **整文件删除**（双轨开关 `USE_HDS_DOCK`，官方轨自此为唯一轨道）；
  3. `pages/Index.ets` 删除自绘 Side Rail 全部代码：`sideRail()`/`railWrap()`/`tabContent()` 三个 Builder（约 136 行）、`railY/railHover/railDragging/railStartY/railLastVelocityY` 瞬态、`useRail()/hapticLight()/animateRailTo()/clampRailY()/railActiveId()/onRailPanStart/Update/End/Cancel` 方法（约 86 行）、`visitedTabs` 状态、`TabItem/TABS`（换 `TAB_COUNT` 常量）、`Icon/Recommend/Ranking/Search/Profile` 页与 `vibrator/curves/Radius` 导入；
  4. `common/DockBlur.ets` 删除 `dockBlurFactor()`（仅自绘轨动态模糊消费）。
- **实际调用的官方 API 与 SDK 核对**：
  - `HdsTabs`（`@kit.UIDesignKit`）+ `HdsTabsController.changeIndex/applyHideAnimation/applyShowAnimation`（官方滚动收纳与搜索编辑隐藏，已有 try/catch）；
  - **`HdsTabsAttribute.barPosition(BarPosition)`(:5511) 与 `.vertical(boolean)`(:5501) 实查存在**——横屏 `barPosition(Start)+vertical(true)` 即官方侧栏，底部底栏由官方组件整体卸载（非 visibility 隐藏），属性由 `windowWidthVp>=600` 驱动，横竖屏互斥为官方行为；
  - `barFloatingStyle(systemMaterialEffect: MaterialType.NONE/ADAPTIVE + MaterialLevel.ADAPTIVE, thermoCtrl)` + `blurStrategy(ENABLE/DISABLE/ADAPTIVE)` + `barBackgroundBlurStyle`——Dock 模糊度三档设置继续按官方参数透传；
  - `BottomTabBarStyle + TabBarSymbol(对象字面量) + SymbolGlyphModifier`（`sys.symbol` 语义图标）。
- **官方降级声明（无官方 API，按指令报出待确认）**：
  1. LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` → 悬浮胶囊材质运行时降级为**系统标准整宽底栏**（第 23 轮已实测记录，本轮作为官方形态接受，不再以自绘悬浮 Dock 硬顶）；
  2. **无官方「lux→材质」接口**（第 37 轮实查）→ 设置页「Dock 光感材质」开关在官方轨由系统 `ADAPTIVE` 材质托管，开关对该轨无实际效果——是否在官方轨隐藏该开关待确认；
  3. **无官方「滑块拖拽切 Tab」**→ 官方替代 = 点按页签 + TabContent 内容横滑切换；自绘拖拽/速度吸附/触感随文件删除。
- **行级最小 diff**：`DockHdsNative.ets` 新增 `@StorageProp('windowWidthVp')` + `isLandscape()`，build 追加 `.barPosition(isLandscape ? Start : End)` / `.vertical(isLandscape)` / 底部避让 padding 仅竖屏生效；`Index.ets` build 的 `if (USE_HDS_DOCK)…else 自绘…+DockGlassCustom 覆盖层` 收敛为仅 `DockHdsNative({...})`（回调不变：onSelect→switchTab、onOpen→open、onEditingChange、activeTickFor）；`switchTab` 移除 `visitedTabs/animatorRailTo` 依赖；其余为纯删除。
- **真机自测（LMR-AL00，15:48–15:52，竖屏）**：安装启动正常；推荐→排行→搜索→我的 四 Tab 官方底栏点切全通（`s20–s27` dump）；搜索框聚焦/「取消」退出无残留（第 43 轮修复保留）；「我的」→「设置」单点直达→返回正常（`r54_top.png`）；降级整宽底栏渲染正常（4 槽 y≈2699）。横竖屏互切 3 次：真机无 hdc 旋转指令，`barPosition/vertical` 属性切换为代码级确认，待人工复测；Dock 滚动收纳在降级 bar 上依赖 `applyHideAnimation` 兼容性（try/catch 包裹，无效时为官方形态不隐藏），待人工确认。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r54.log`，中间三次编译错均为删除残留引用：ICON_*/animateRailTo/TabItem，已随删除清单清理）；签名 HAP 16,820,667 B / sha256 `ef78db8e50d97c47b76c…`（完整哈希见提交），旧包 `…-20261222-1550-r43.hap`（git 导出），Downloads 已刷新，已装真机。

## 2026-12-22（第四十三轮）— 搜索退出残留叠影 + 右侧「消」截断修复（IDENTITY 出场）

- **根因定位**（横屏截图）：`resultArea` 四处条件分支（标题行/`idleArea`/`editingArea`/结果列）与「取消」按钮都用 `TransitionEffect.OPACITY(+位移).animation()` 单向过渡——退出编辑态时**出场动画**（160–200ms 淡出+滑出）一旦被输入法收起/联想刷新等状态churn打断，退场节点就滞留半透明（「搜索历史/清空」叠在热门标签卡上、「清空」与「展开」同坐标重叠）；「取消」出场沿 +x 滑出 12vp 又被屏幕右缘裁切，留下半截「消」。根因是**出场过渡**这一类，非布局或状态互斥缺失（if/else 本就互斥）。
- **修复**（仅 `SearchPage.ets`，5 处过渡统一改 `TransitionEffect.asymmetric(入场动画, TransitionEffect.IDENTITY)`）：入场保留淡入/滑入动效；出场一律 `IDENTITY` 瞬时移除，残留叠影与「消」截断两类问题同源消除。另给「取消」补 `.flexShrink(0)` 收缩保护（Search `layoutWeight(1)` 先行收缩，「取消」永不被挤压）。「展开」与「清空」分属 `idleArea`/`editingArea` 互斥容器，出场瞬时移除后不再可能同坐标共存。
- **clip(true) 取舍说明**：未在搜索框行加 `.clip(true)`——该行裁切会剪掉焦点环 `radius 12` 外溢辉光（第 42 轮官方焦点环的组成部分）；`IDENTITY` 出场已使滑出截断不可能发生，属等效更优解，如实记录。
- 回归守卫：搜索提交/联想/历史逻辑、路由、`COLOR_MODE_NOT_SET`、语义资源、看图红圈、Dock 双轨、「我的」页契约均未触碰；横屏 Side Rail 互斥未动。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r53.log`）；签名 HAP sha256 `12a9d6d56d8e4dbb…`，旧包 `…-20261222-1540-r42.hap`（git 导出），Downloads 已刷新；**未装真机**（15:40 前台 `com.aira.browser`+输入法，用户在用，按共享设备红线停手），复测步骤（横竖屏各一次：点搜索框→退出→检查历史区与右侧按钮）待设备空闲执行。

## 2026-12-22（第四十二轮）— 官方材质收口 + 排行光标拖拽跟手 + 手绘清理

- **手绘清理清单**（「彻底舍弃手绘」落地）：
  1. 删除 `Theme.haloRing/haloGlow` 两个手写 hex 色板（`#4D007DFF` 等）——搜索框焦点环改为纯官方语义资源实现：`Theme.accent` 描边 1.5vp + `Theme.accent` 0 偏移辉光，整层 `.opacity(focus ? 0.3 : 0)` 220ms 收放（颜色全部来自 `$r` 语义 accent，无常量色值）；
  2. 删除分类/排序选中胶囊的 border+shadow 手绘光环（6 行）——选中态回归官方 accent 胶囊 + `textContrary` 文字（参考图二官方样式：选中页签无额外辉光）；
  3. 排行小光球删除 `haloRing` 底 + `haloGlow` 辉光 shadow——改为官方 `Theme.accent` 低透明度光标垫（opacity 0.18 / 脉冲 0.32）+ `cardBorder` 发丝，即「克制官方高光」；
  4. 第 41 轮已移除的壳层手绘羽化渐变未回退；无新增渐变/遮罩/贴图。
- **排行光标拖拽跟手**（`RankingPage.ets`）：光球置顶层（Stack 末子节点）+ `hitTestBehavior(Block)` 承接横向 `PanGesture(distance 3)`——拖拽中 `ballX = startX + offsetX` 直接赋值跟手并 clamp 到已测胶囊区间（min/max center）；松手 `0.06s` 速度预测 + 最近胶囊吸附，`SEGMENT_SWITCH_MS(200ms)` `animateTo` 过渡（可覆盖追帧），命中胶囊走既有 `selectMode`（R-18 门控时光球回弹当前选中）；`syncBallFor` 改为 `animateTo` 驱动（移除 `.animation` 属性，避免拖拽期橡皮滞后）；点击与拖拽由 3vp 阈值区分互不干扰；光球仅覆盖选中胶囊，其余胶囊点击不受影响。新增「刷新触发」脉冲：点刷新时光球透明度 0.18→0.32→0.18（120ms+180ms delay，纯 opacity 无贴图）。
- **色块统一**（两侧/顶底）：搜索分类板与排序板补 `.flexShrink(0)` 修复窄宽度下右侧选项被挤压裁切；三板块（搜索框/分类组/排序组）与排行玻璃顶栏、双轨 Dock 的材质档位（`dockBlurStyle/dockBlurScale`）、兜底 scrim（`dockScrimFor/dockSurfaceFor` 内外两档）与发丝描边（`Theme.cardBorder`）已同源映射，无断层。
- **官方 API/降级核对**：`HitTestMode` 仅 `{Default, Block, Transparent, None}`（`enums.d.ts:3349` 实查，无 `Self`，首次编译报错后改 `Block`）；无官方「分段指示器跟随/拖拽」组件（HdsTabs 悬浮栏仅整条 tab bar、且 LMR-AL00 缺 pattern 资源）→ 光标垫为官方 token（accent/cardBorder/官方 PanGesture/animateTo）最小组合，属声明式降级而非手绘硬顶；`Area.position` 沿用。
- **真机自测（LMR-AL00，15:31–15:33，前台为本应用）**：①排行光标拖拽：从日排行光标横拖至月排行位置松手 → 光标跟手、吸附月排行并完成选中切换（`r52_drag_chips.png`）；②连点 5 次交替（新人/原创/日/新人/月）全部受理、终态正确（`r52_taps_chips.png`）；③搜索框聚焦：官方 accent 焦点环+辉光呈现（`r52_focus_crop.png`），点「取消」回收无残留（`r52_blur_crop.png`），画师选中胶囊为纯官方 accent；④点「刷新」光球脉冲后页面存活（布局 dump 正常）。竖屏 Dock 快拖吸附第 40 轮已过未改动；横竖屏互切 3 次仍无 hdc 旋转指令，待人工。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r52.log`，中间 `HitTestMode.Self` 不存在已改 `Block`）；最终签名 HAP 16,917,136 B / sha256 `33230c2fcfa022865fb7629c7417032ca4c3ea691ff5939980d6e799be87e97a`，旧包 `…-20261222-1530-r41.hap`（git 导出防覆盖），Downloads 已刷新，已装真机。

## 2026-12-22（第四十一轮）— 搜索/排行独立胶囊板块 + 小光球跟随层

- **搜索页顶栏拆分**（`SearchPage.ets`）：拆除整块大底壳层（原 `backgroundBlurStyle + headerScrim + 10vp 羽化 linearGradient` 一并移除，「放弃手绘渐变/大光圈遮罩」），改为三个独立玻璃板块：①搜索框本体 = `fieldScrim + borderRadius(capsule) + cardBorder 发丝 + backgroundBlurStyle(dockBlurStyle 档位)`；②分类组（作品/画师/小说）独立板 `Row`：4vp 内衬 + 胶囊圆角 + 发丝描边 + `headerScrim()`（dockScrimFor 同源）+ 官方 blur 档位 + 620ms 材质缓动；③排序组（热门/最新/最早）独立板同款，与分类组同行 `Blank()` 分隔、`bottom: 10` 与「展开」保持清晰间距；标题行不再带任何底板。板块底色继续走 `DockBlur` 共享档位 + 低频光感映射（深浅色同源无断层）。
- **排行页分段胶囊容器 + 小光球**（`RankingPage.ets`）：11 枚分段胶囊的横向 Scroll 自身变为独立玻璃胶囊板（4vp 内衬 + 发丝描边 + `boardBlurStyle/boardScrim` 与 Dock/搜索同源档位）；新增小光球微高光跟随层——`ballX/ballW` @State + 各胶囊 `onAreaChange` 实测（center,width）存 `chipCenters` Map，光球为宽=胶囊宽+6、高 24 的 `haloRing` 发光底垫（`haloGlow` 外溢辉光）垫在胶囊层下，`translate` + 200ms `SEGMENT_SWITCH` 曲线随选中胶囊追帧平移，`hitTestBehavior(None)` 纯装饰；`selectMode`/重测时同步光球目标。
- **真机修复过程**：首版光球层用 `height('100%')` 包裹 Row，在 Stack 内形成父高循环测量，把 GlassHeader 内容撑到整屏导致头部掉到屏幕中部——改为固定尺寸光球 + 固定 y 后恢复；再因选中胶囊 accent 底不透明盖住光点，改为随胶囊宽度的发光底垫（外溢辉光成环）。
- **SDK/官方适配说明**：板块材质用官方 `backgroundBlurStyle` + `AdaptiveColor.DEFAULT`（HdsTabsFloatingStyle 悬浮胶囊栏同款视觉语言，LMR-AL00 缺 pattern 资源自绘等效实现）；`Area` 相对坐标字段为 `position`（非 offset，编译器实查）；发丝描边沿用既有 `Theme.cardBorder`（浅 1vp/暗全透明）语义 token，未新增手绘渐变。
- **真机自测（LMR-AL00，15:18–15:23）**：①搜索页三板块独立渲染+发丝描边+间距正常（用户接管后的实拍 `r51_w.jpeg` 亦确认）；②排行页板+光球辉光环在「日排行」周围呈现（`r51_rank_chips2.png`）；③点「周排行」切换时设备已切回 QQ（15:23 用户接管），光球平移/连点追帧/旋转 3 连切**未完成**，待空闲补测。
- **归档防覆盖**：旧包从 git HEAD 导出为 `…-20261222-1523-r40.hap`（不再用 `mv` 时间戳，杜绝第四十轮撞名事故复发）。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r51.log`，中间一次 `Area.offset` 编译错已改 `position`）；最终签名 HAP 16,905,446 B / sha256 `6e7fa5af252452819f37f890ea67d94c9c1e827d9dccce57247a4c84455e1965`，Downloads 副本已刷新，已装真机（15:21 版本）。

## 2026-12-22（第四十轮）— 底栏光感/搜索光圈收口 + 材质过渡统一 + 真机四项自测

- **SDK 能力核对（API 26 本地 SDK，`ets/component/common.d.ts`）**：`BlurStyleActivePolicy`（:7406，`BackgroundBlurStyleOptions.policy` :7604）存在且**默认 `ALWAYS_ACTIVE`**——Dock/搜索页头模糊在窗口失焦时仍渲染，无需改动即满足「后台不失焦变色」，未引入冗余参数；`backgroundBrightness(BackgroundBrightnessOptions)`（:24497，API 12+）可用但本轮**不接线**（对毛玻璃做亮度重映射在高饱和内容上易引入观感漂移，且无实际需求）；lux→HDS 材质直通接口仍不存在（沿用第三十七轮结论），`DockHdsNative` 保持仅透传 `MaterialType.NONE/ADAPTIVE + MaterialLevel.ADAPTIVE + thermoCtrl`（`DockHdsNative.ets:92-107`），无手绘写死；LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` → 自绘轨继续为默认轨。
- **材质过渡统一**（`Motion.ets` + `DockGlassCustom.ets` + `SearchPage.ets`）：新增 `Motion.MATERIAL_EASE_MS = 620`，替换三处硬编码 620ms（Dock 底座光感缓动、搜索框 scrim、搜索页头壳层），Dock 与搜索顶栏的档位切换/低频光感过渡共用同一档时长，动效曲线统一为 `Curve.EaseOut`。
- **搜索光圈防残留兜底**（`SearchPage.ets`）：`setEditing(false)` 时强制 `fieldFocus = false`——焦点若移到非可聚焦控件（如胶囊点击后键盘收起路径）可能不触发 `onBlur`，退出编辑态（取消/提交/返回拦截）一律回收光圈，与 `.onFocus/.onBlur` 双保险。
- **真机自测（LMR-AL00，15:00–15:02，前台为本应用）**：
  1. 搜索框聚焦：外缘极轻蓝环 + 辉光呈现，`focused=true`（`screenshots/r50_focus.jpeg`）；点「取消」失焦：光圈干净回收无残留、键盘收起（`r50_blur.jpeg`）；
  2. 分类/排序连点 10 次（画师/作品/小说交替 + 热门/最新/最早交替）：10 次 uiInput 全部受理、页面无卡死，最终状态正确回「作品」且排序行随模式显隐（`round50` 布局 dump）；
  3. 浅色 + 高饱和内容（红衣插画/黑白漫画直接压在 Dock 后）：Dock 保持中性白无色块跳闪（`r50_rank.jpeg`）；Dock 快拖（搜索→我的，3000px/s）：速度吸附命中「我的」页不丢目标；
  4. 滚动收纳：内容下滑 Dock 收起（y>2600 无 Dock 标签）、回滑展开（标签回到 y≈2702）。
  横竖屏互切 3 次：真机无 hdc 旋转指令（沿用第十七轮结论），仅代码级确认常驻槽位/`windowWidthVp` 路径未动，待人工复测。
- **产物事故与修复**：本轮归档旧包时 `mv` 时间戳撞上历史归档 `…-20261222-1500.hap`（第三十四轮归档的第三十三轮包 `35947a41…`）并将其覆盖；已用 `git restore` 还原原件（哈希核对一致），第三十九轮包（`6862f594…`）另存 `…-20261222-1500-r39.hap`。后续归档改为「存在即报错」防覆盖。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r50.log`）；新签名 HAP 16,893,633 B / sha256 `b9d8b1899f3f99791cb43dd8178a7d8e708d36e2770ac8c9d355fe902ad71f7b`，Downloads 副本已刷新；已装真机并完成上述自测。

## 2026-12-22（第三十九轮）— 搜索栏与内容选项「光圈」（极轻外缘光圈 + 分段联动 + Dock 材质对齐）

- **共享光圈色板**（`Glass.ets` Theme）：新增 `haloRing`（极轻品牌色 1vp 级描边，浅 `#4D007DFF` / 暗 `#59007DFF`）与 `haloGlow`（0 偏移 shadow 辉光，浅 `#26007DFF` / 暗 `#33007DFF`），沿用 `headerScrim/headerFade` 的明暗双字面量模式；因 `Theme.accent` 是官方语义 Resource 无法叠加透明度，光圈层用固定低透明度品牌蓝，仅出现在交互瞬间，不与 Dock 兜底 scrim 形成常驻色差。
- **搜索栏光圈**（`SearchPage.ets`）：新增 `@State fieldFocus` 与 `fieldHalo()` builder（100%×100% 胶囊层 `border(1.3, haloRing)` + `shadow(radius 12, haloGlow, offsetY 0)` + `opacity(focus?1:0)` + 220ms EaseOut + `hitTestBehavior(None)`），以 `.overlay()` 挂在 Search 组件上；`.onFocus/.onBlur` 驱动收放——聚焦/按压即聚焦呈现光圈，失焦/取消（`stopEditing` 触发 blur）干净回收；光圈仅边缘描边+外缘辉光，不遮盖文字与图标；未触碰搜索提交/联想/历史/输入法时序。
- **内容选项光圈**：作品/画师/小说选中胶囊与热门/最新/最早选中胶囊在 `.scale` 前插入 `border(width 选中?1.2:0, haloRing)` + `shadow(radius 选中?10:0, haloGlow)`，纳入既有 `.animation(SEGMENT_SWITCH_MS/SEGMENT_SWITCH_CURVE)`——光圈随 200ms 分段动画与胶囊同步收放（跨胶囊平滑交接）；连点仍走第 35 轮可覆盖、不锁死的无锁动画与 `@State` 直接覆盖目标状态。
- **Dock 联动对齐**：红圈区/搜索框/胶囊底继续复用第 38 轮 `dockBlurStyle/dockScrimFor/dockSurfaceFor` + `ambientBlend` 低频光感；本轮未改模糊与光感映射，光圈为瞬态交互层，明暗/光感底色与 Dock 同源不断层。
- 回归守卫：双轨隔离（`DockGlassCustom`/`DockHdsNative`/`DockSwitch`）、≥600vp 侧栏互斥、`COLOR_MODE_NOT_SET`、API 26 语义资源、看图页红圈标注、「我的」页单点契约、搜索请求令牌与结果列表骨架均未改动。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r49.log`）；新签名 HAP 16,893,784 B / sha256 `6862f5948d5940660bdb73db1858537843e2716edda08738ff580dde7a1054a4`，旧包归档 `…-20261222-1455.hap`，Downloads 副本已刷新；**未安装真机**（14:55 检测到 QQ 聊天前台，用户在用，按共享设备红线停止自动化），光圈收放/连点追帧/横竖屏互切 3 次自检待设备空闲补测。

## 2026-12-22（第三十八轮）— 搜索页红圈区接入 Dock 光感与模糊档位共享材质

- **SDK 能力核对（沿用第三十七轮实查，API 26 本地 SDK）**：`@hms.hds.hdsMaterial` 公开 `MaterialType { NONE, ADAPTIVE, IMMERSIVE }`、`MaterialLevel { EXQUISITE, GENTLE, SMOOTH, ADAPTIVE }`、`getSystemMaterialTypes()`；`HdsTabsFloatingStyle` 提供 `lightColor/systemMaterialEffect/thermoCtrl/barOpacity`，`BlurStrategy { ENABLE, DISABLE, ADAPTIVE }`；**SDK 无公开「环境光 lux → HDS 材质档位」直通接口**，且 LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` 使 `barFloatingStyle` 降级 → `DockHdsNative` 保持备用（`USE_HDS_DOCK=false`、仅透传系统材质参数，不叠手绘遮罩）；光感融合在自绘轨 `DockGlassCustom` 与共享 `DockBlur` 中实现。
- **搜索红圈区共享材质**（`DockBlur.ets` + `SearchPage.ets`）：`DockBlur` 新增 `dockSurfaceFor(mode, light, ambientOn, ambientLevel, ambientBlend)`（基础不透明度 ×0.62、浅色 −6、光感 ±range×0.6、clamp 56–200，同色系白/黑基色）；`SearchPage` 新增 `@StorageProp('dockBlurMode'/'ambientDock'/'ambientLevel'/'ambientBlend')`，标题「搜索」+ 搜索框/搜索按钮 + 分类（作品/画师/小说）/排序（热门/最新/最早）胶囊统一包进材质壳层：`backgroundBlurStyle(dockBlurStyle(mode), { adaptiveColor: AdaptiveColor.DEFAULT, scale: dockBlurScale(mode) })` + `backgroundColor(dockScrimFor(...))` + `.animation({ duration: 620, curve: Curve.EaseOut })`，下缘 10vp `linearGradient(headerScrim → headerFade)` 羽化，`hitTestBehavior(Transparent)` 放行输入框焦点与点击。
- **清理实色底**：`Search` 输入框背景 `Theme.bgCard` → `this.fieldScrim()`（`dockSurfaceFor`）+ 620ms 缓动；分类未选中胶囊 `Theme.bgCard` → `fieldScrim()`；排序选中胶囊 `Theme.glass` → `fieldScrim()`；选中类别仍用 `Theme.accent`/`textContrary` 官方语义色。分段切换继续复用 `SegmentMotion`（200ms EaseOut、0.97 刻度），结构不重建、不触碰输入焦点。
- 回归守卫：`DockGlassCustom`/`DockHdsNative`、`showMineFavorites` 与「我的」页契约、横竖屏常驻槽位、收藏列数、详情/看图原生退场均未改。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r48.log`）；新签名 HAP 16,885,756 B / sha256 `d5e821a172d73c623661bdacf6e2016f5ddafc2f01d18b96fa3f2c9207732e55`，旧包归档 `…-20261222-1525.hap`，已装真机；搜索页红圈区控件布局/渲染正常（`round48_search.json`）。后续分类/排序连点测试被设备切到「我的」Tab 打断，已按共享设备红线停手；明暗切换与旋转实测待空隙补测。

## 2026-12-22（第三十七轮）— Dock 原生光感适配实验（低频采样 + EMA 平滑 + 模糊档位融合）

- **SDK 能力核对（API 26 本地 SDK）**：
  - `hms/ets/api/@hms.hds.hdsMaterial.d.ets`：`MaterialType { NONE=0, ADAPTIVE=100, IMMERSIVE=101 }`、`MaterialLevel { EXQUISITE=0, GENTLE=1, SMOOTH=2, ADAPTIVE=10 }`、`getSystemMaterialTypes()`；
  - `hms/ets/api/@hms.hds.hdsBaseComponent.d.ets:5444-5473 HdsTabsFloatingStyle` 提供 `lightColor/systemMaterialEffect/thermoCtrl/barOpacity`；`:992 BlurStrategy { ENABLE, DISABLE, ADAPTIVE }`；**无公开「环境光 lux → HDS 材质档位/材质等级」直通接口**，光感只能由系统 `thermoCtrl` 托管或自绘轨道调节兜底透明度；
  - 真机 LMR-AL00 缺 `ohos_hmos_hds_tab_pattern`，`barFloatingStyle` 运行时仍降级为整宽底栏 → `DockHdsNative` 保持备用、`USE_HDS_DOCK=false`；本轮仅在 `DockHdsNative.floatingStyle/blurStrategy` 按模糊档透传 `MaterialType.NONE/ADAPTIVE`、`BlurStrategy.DISABLE/ADAPTIVE/ENABLE`，不叠手绘遮罩；
  - 另探测 `openharmony/ets/api/@ohos.display.d.ts:1007-1030`：`display.getBrightnessInfo(displayId)`（API 22）可读 `sdrNits/currentHeadroom/maxHeadroom/brightnessPosition`，本轮未接入（环境光传感器已满足，不额外引入窗口亮度依赖）。
- **节流光感 + 模糊档位融合**（`AmbientLight.ets` + `DockBlur.ets` + `DockGlassCustom.ets`）：采样由 1s 调为 `SAMPLE_INTERVAL_NS = 2s` 低频 + `PUBLISH_THROTTLE_MS = 1s` 节流；lux 经 `EMA_ALPHA = 0.25` 平滑后连续映射 `ambientBlend = clamp((lux-80)/(6000-80),0,1)`，按 `1/24` 量化发布 `AppStorage('ambientBlend')`；离散 `ambientLevel` 改为带迟滞（弱光进入 <120/退出 >180，强光进入 >6500/退出 <5500）兼容旧值；`dockScrimFor(mode, light, ambientOn, level, blend)` 在各档基础 α（关闭 217/均衡 166/磨砂 128，浅色 −8）上按连续 blend 做 ±range（14/30/24）插值，clamp 92–235；`DockGlassCustom` 新增 `@StorageProp('ambientBlend')`，胶囊 `backgroundColor` 后加 `.animation({ duration: 620, curve: Curve.EaseOut })` 平滑光感变化；关闭光感开关/启动异常回退 `ambientBlend=0.5`（旧固定值），无实色底。
- 回归守卫：双轨隔离、`showMineFavorites` 与「我的」页入口契约、横竖屏互斥、旋转常驻槽位/列数、Dock 速度吸附/收纳、搜索并发解锁与分段 200ms 动画、详情/看图原生退场均未改动。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r47.log`）；新签名 HAP 尺寸/哈希见打包输出，旧包归档 `…-20261222-1520.hap`；**未安装真机**（14:43 检测到 QQ 聊天前台，用户在用，按共享设备红线停止自动化），明暗切换/快拖/旋转自检待设备空闲补测。

## 2026-12-22（第三十六轮）— 「我的」页浏览历史收口为单行入口 + 独立历史页

- **入口收敛与排序**（`ProfilePage.ets`）：删除下方平铺的浏览历史长列表与行内「清空」；`ProfileEntry` 复用 `badge` 机制，新增「浏览历史」入口排在「设置」下方（顺序：条件显示的星标 → 下载队列 → 设置 → 浏览历史 → 条件隐藏媒体），副标题「最近浏览的作品，点击查看详情」，角标显示 `AppState.history.length`（>0），整行 `hitTestBehavior(Block)` + `onClick` 单次直达。
- **独立历史页**（新增 `pages/HistoryPage.ets` + `ROUTE_HISTORY='history'`）：复用 `AppState.history` 数据源；标题栏「浏览历史」+ 内容 `浏览历史（共 N 条）`、清空（确认弹窗 `clearHistory`，移入本页）、ListItemGroup 列表行单次点击直达作品详情；底部避让 `max(bottomIndicatorHeight,16)+16`；`Index.titleFor`/`routeView` 注册路由；`routes` 镜像校准（第 34 轮）保证系统/标题栏返回后再次单点不被误拦。
- **防劣化契约**：`showMineFavorites` 仍只控制星标入口显隐；星标/设置/历史三入口均为整行单点直达、无二次确认/预热；未改 `NavPathStack` 退场动画（`systemTransition(DEFAULT)`）、双轨 Dock 互斥、`COLOR_MODE_NOT_SET`、列表基准列数/常驻槽位。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r46.log`）；新签名 HAP 16,868,542 B / sha256 `9ee4fbc77abca08019a73148d26121e1651e6b54b734069e7059433d1aae2e69`，旧包归档 `…-20261222-1515.hap`，已装真机。
- 真机自检：我的页入口顺序为 星标(角标2) → 下载队列 → 设置 → 浏览历史(角标95)，下方不再平铺长列表（`round46_profile.json`）；单次点击「浏览历史」进入独立页（标题/共 95 条/清空/列表），单击首条进入作品详情，返回回到历史页，再返回到我的页；单次点击「星标」进入星标页、单次点击「设置」进入设置页均通过（`round46_*.json`）。横竖屏互切 3 次仍受真机无 hdc 旋转指令限制，需人工复测。

## 2026-12-22（第三十五轮）— 分段器/子选项切换统一短程动画与防卡死

- **共享动画配置**（新增 `common/SegmentMotion.ets`）：`SEGMENT_SWITCH_MS = 200`、`SEGMENT_SWITCH_CURVE = Curve.EaseOut`、`SEGMENT_SCALE_IDLE = 0.97`，`segmentAnimate(ctx, action)` 可覆盖执行（新切换覆盖旧 animateTo，异常直接落状态不锁死）。
- **排行分段器**（`RankingPage.ets`）：日/周/月/新人/原创等 11 枚胶囊加 `scale(1↔0.97)` + `.animation(200ms, EaseOut)`，选中态 `backgroundColor/fontColor` 平滑过渡；`selectMode` 同项连击直接忽略；新增 `loadToken` 请求令牌 + `modeAt/pageAt` 快照 + try/catch/finally，旧响应不覆盖新分段、仅当前令牌清 `loading`；`reset` 不再先清空 `items`，旧列表节点保留至新数据到达（错误时清空），禁止切换时销毁重建整页列表。
- **搜索页**（`SearchPage.ets`）：作品/画师/小说与热门/最新/最早胶囊加同一 200ms 动画与刻度；排序选中态改为 `Theme.accent` + `Theme.glass` 胶囊底平滑过渡；`doSearch(reset)` 不再预先清空 `items/users/novels`、到达后整体替换（失败/异常清空当前模式），`resultsArea` 仅在当前模式无结果时显示加载/错误占位，已有列表在切换排序/重搜时保持挂载；沿用 `searchToken` 并发保护与 `loadTags` 8s 超时解锁。
- **设置 Dock 模糊度胶囊**（`SettingsPage.ets`）：三档芯片同款 200ms 动画；`setDockBlurMode` try/catch 包裹 Prefs 写入，异常不阻断状态切换。
- 回归守卫：Dock/侧栏/顶栏/双轨开关、「我的」页契约（`showMineFavorites`、星标/设置单点、routes 镜像校准）、滚动收纳 Dock、详情/看图无 `geometryTransition` 均未改动。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r45.log`）；新签名 HAP 尺寸/哈希见下条命令输出，旧包归档 `…-20261222-1505.hap`；**未安装真机**（14:37 检测到 QQ 聊天前台，用户在用，按共享设备红线停止自动化），排行/搜索连点与旋转自检待设备空闲补测。

## 2026-12-22（第三十四轮）— 修复「我的」入口偶发吞点击（routes 镜像残留）

- **根因**：`Index.open()` 首先用 `this.routes` 镜像判断栈顶同名去重，而该镜像依赖 `pushPathByName` 的 onPop 回调；真机上通过系统返回/标题栏返回后 onPop 回调可能滞后或未触发，镜像残留 `favorites`/`settings`。之后单次点击「星标」或「设置」命中镜像去重被直接 `return`，表现即首次点击无反应（第 32 轮日志复现：InputKeyFlow `CLK RACC Row` 已接受但页面未入栈）。
- **修复**（`Index.ets`）：新增 `reconcileRoutesMirror()`，用真实 `navPathStack.getAllPathName()` 深度/名称校正镜像：`names.length < routes.length` 时按真实栈深度截断并核对页面名，归零时同步 `visibleTick++` 并清理 `popFinalizeTimer`；在 `open()`、`onBackPress()` 步骤 3、`popRoute()` 开头统一调用。真实栈顶同名去重仍保留，不改变退场动画、双轨 Dock 互斥与导航生命周期。
- **防劣化契约对应**：显隐仍仅由 `showMineFavorites` 控制；「星标」「设置」继续整行热区 `hitTestBehavior(Block)` + 单次点击直达；导航锁/超时/真实栈顶去重逻辑未变；不触碰 `COLOR_MODE_NOT_SET`、NavPathStack 转场、双轨 Dock。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r44.log`）；新签名 HAP 16,847,841 B / sha256 `4f14998848e4460d7e89d09ab2e0d913e0954eaa6cc8364f938625e8347af34b`，旧包归档 `…-20261222-1500.hap`，已装真机。
- 真机自检：新包已安装启动，进入「我的」页确认「星标」入口含角标 `2`（`round44_profile.json`）；随后设备被切至 QQ 聊天前台（用户在用），按共享设备红线停止自动化，单次点击循环、开关显隐无空白占位与 3 次横竖互切驻留待设备空闲补测。

## 2026-12-22（第三十三轮）— 星标迁出 Dock/Side Rail，独立为「我的」页入口 + 设置开关

- **设置项**：`SettingsPage.ets` 外观组新增 `显示「星标」入口` switchRow，写 `AppStorage('showMineFavorites')`（1/0）与 `Prefs('show_mine_favorites', bool)`，默认 `true`；`Index.aboutToAppear` 启动读取并发布 `showMineFavorites`。
- **「我的」页入口**（`ProfilePage.ets`）：`ProfileEntry` 新增 `badge`；`entries()` 在 `showMineFavorites !== 0` 时插入「星标」行（`ICON_FAVORITES_FILL` + 副标题 + 角标 `AppState.favorites.length`），`openEntry` 打开新路由 `ROUTE_FAVORITES='favorites'`；不新建数据源，直接复用 `FavoritesPage`（`AppState.favorites`）。
- **独立页面路由**（`Router.ets` / `Index.ets` / `FavoritesPage.ets`）：新增 `ROUTE_FAVORITES`，`Index.titleFor` 返回「星标」，`routeView` 渲染 `FavoritesPage({ asRoute: true })`（隐藏页内大标题，底部避让改为手势条安全区；玻璃顶栏/列表/同步逻辑复用）。
- **槽位收缩**：`Index.TABS`、`DockGlassCustom.DOCK_TABS`、`DockHdsNative.HDS_TABS` 均移除星标，仅剩 推荐/排行/搜索/我的（id 0–3，我的=3）；`tabContent` 移除 favorites 分支并把 Profile 索引 4→3；Dock 拖拽 clamp/吸附与 `animateRailTo` 边界按 `TABS.length`/4 槽自动重算；HdsNative 同步移除 FavoritesPage TabContent。
- 回归守卫：双轨 `USE_HDS_DOCK=false` 未变、横竖屏常驻槽位与列数修复、详情/看图无 `geometryTransition`、搜索页请求令牌/超时解锁、Dock 模糊三档、滚动收纳 Dock、侧栏拖拽均未改。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r43.log`）；新签名 HAP 16,849,204 B / sha256 `35947a416c2c773cf5c3eb1992094337408215875840fdb73403018e0cfffd34`，旧包归档 `…-20261222-1450.hap`，已装真机。
- 真机自检：Dock 仅 4 槽（推荐/排行/搜索/我的，无星标）；我的页显示「星标」入口与角标 `2`，点击一次进入星标独立页（标题/卡片/同步按钮正常），返回正常；设置页 `显示「星标」入口` 关闭 → 我的页入口隐藏（首行变下载队列），重新开启 → 入口与角标恢复（`round43_*.json`）。快拖与旋转沿用 4 槽自动 clamp/既有驻留逻辑，未单独重跑真机旋转。

## 2026-12-22（第三十二轮）— 顶栏状态栏沉浸衔接 + 列表滚动收纳 Dock

- **红圈顶栏沉浸衔接**（`Glass.ets GlassHeader`）：内层模糊列增加 `.expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])`，同色系 scrim（`#A6FFFFFF/#A6000000`）+ `COMPONENT_REGULAR` 模糊向上无缝延伸进状态栏区域，下缘 14vp 羽化不变；不添加任何自定义手势/pan，外层保持 `hitTestBehavior(HitTestMode.Transparent)`，非按钮区放行点击，系统控制中心从顶部下拉手势不被应用拦截。
- **列表滚动收纳 Dock**（`DockMotion.ets` 中心化发布 `AppStorage('dockHidden')`，所有列表共用）：
  - 阈值参数：向下累计 `DOCK_HIDE_THRESHOLD = 24`（vp）收起；向上回滑 `DOCK_SHOW_THRESHOLD = 14`（vp）展开；转向或停顿 `DOCK_DIRECTION_RESET_MS = 180ms` 清零累计；切换冷却防抖 `DOCK_TOGGLE_COOLDOWN_MS = 260ms`；`onReachStart` 回顶强制 `revealDock()`。
  - `DockGlassCustom.ets`：`@StorageProp('dockHidden') @Watch` 平滑 `translate(y)` + `opacity` 下移淡出（`Motion.DOCK_RELEASE_MS`）；收起前复位拖拽瞬态，隐藏态 `hitTestBehavior(None)`；拖拽取消/切 Tab/旋转均 `revealDock/resetDockVisibility` 复位。
  - `DockHdsNative.ets`：同 `dockHidden` 触发官方 `HdsTabsController.applyHideAnimation/applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION)`，双轨同语义。
  - `Index.ets`：`switchTab`、返回遍历 Tab 历史、`onAreaChange` 旋转时调用 `DockMotion.revealDock()/resetDockVisibility()`；`Recommend/Ranking/Favorites/Profile/Search` 五个 Scroll 增加 `.onReachStart(() => DockMotion.revealDock())`。
- 回归守卫：Dock 速度吸附/选中同步、搜索页 `searchToken`/8s 标签解锁、横竖屏常驻槽位与欢迎列数重算、详情/看图无 `geometryTransition`、设置一次即进、Dock 三档模糊与双轨开关均保持。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r42.log`）；新签名 HAP 16,843,617 B / sha256 `f0ecce5092bbc78a99ea73f0705c689908fd41e22d05b57772bc1506ee708b23`，旧包归档 `…-20261222-1435.hap`，已装真机。
- 真机自检：顶栏 bounds `[0,133][1276,323]`、状态栏/顶栏采样均为 (255,255,255) 无接缝色差，首屏卡片 y=330 不被遮挡；列表上滑后 Dock 槽位从布局中退场（dump 无底栏项），下滑/回顶后 Dock 居中胶囊恢复（`round42_home/scrolled/backdown.json`）。控制中心手势与横竖屏旋转因设备无人手/无 hdc 旋转指令，待人工确认。

## 2026-12-22（第三十一轮）— 修复横屏转竖屏星标/收藏页布局错位

- **根因**：`IllustGrid.columns` 为普通成员，各页传入的是已按横屏宽度展开过的 `gridColumns(AppState.get().columns)`（横屏 4–6 列）；`IllustGrid` 断点变化后自身重渲染但 `this.columns` 不会随父级更新，`effectiveColumns()` 在竖屏宽度下直接返回这个被污染的旧 `columns` → 竖屏仍按 4+ 列排 2 张收藏卡，卡片被压扁/偏移；另 `GlassHeader` 的 `headerH` 实测值在横屏（24vp 边距）与竖屏（16vp 边距）之间可能残留旧高度导致首屏留白错位。
- **修复**：`Glass.ets IllustGrid.columns` 改为 `@Prop columns` 且语义固定为用户设置基准列数；`FavoritesPage/RecommendPage/RankingPage/SearchPage/ActorPage` 全部改为传 `AppState.get().columns`（不再预展开），断点展开统一由 `effectiveColumns()=gridColumns(this.columns)` 在每次重渲染按当前 `windowWidthVp` 实时计算。`FavoritesPage/RecommendPage/RankingPage` 的 `windowWidthVp` 增加 `@Watch('onWindowWidthChanged')`，断点切换时把 `headerH` 重置为默认值，待 `GlassHeader` 新宽度 `onAreaChange` 重新测量，清除横屏残留顶部留白。`Index` 常驻侧栏槽位（横屏 72+leftInset ↔ 竖屏 0）与 `DockGlassCustom` 挂载条件不变，不触发 `reload()/aboutToAppear`，收藏列表与滚动状态不被重拉。
- 回归守卫：顶栏 `COMPONENT_REGULAR` + 同色 scrim 去色差、Dock 模糊三档与 Prefs 持久化、`@Prop activeTab` 同步+速度吸附、搜索页 `searchToken`/`loadTags` 超时解锁、详情/看图无 `geometryTransition`、设置整行热区+导航锁均未改；双轨 `USE_HDS_DOCK=false` 隔离保持。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r41.log`）；新签名 HAP 16,838,736 B / sha256 `5058e40f7fb38a1d52e5edcdc9bd2d61cd51828538733ec92a913640c4a0f873`，旧包归档 `…-20261222-1425.hap`，已装真机。
- 真机竖向自检：星标页 2 张收藏卡 bounds `[48,406][613,1262]` / `[663,406][1228,1262]`（标准 2 列，无横屏列数残留/无左侧偏移，`round41_fav_portrait.json`）。横转竖 3 次连续实测仍受真机无 hdc 旋转指令限制，需人工旋转确认。

## 2026-12-22（第三十轮）— Dock 模糊度可控开关（off / balanced / frosted）

- **档位与配置**（新增 `common/DockBlur.ets`）：`'off' | 'balanced' | 'frosted'`（默认 `balanced`），`normalizeDockBlurMode` 兜底非法值；`dockBlurStyle` 映射 `NONE / COMPONENT_REGULAR / COMPONENT_THICK`，`dockBlurScale`（0 / 0.75 / 1.0，写入官方 `BackgroundBlurStyleOptions.scale`），`dockBlurFactor`（DockMotion 附加 backdropBlur 系数 0 / 0.6 / 1），`dockScrimBaseAlpha`（217 / 166 / 128，模糊越弱兜底越实防透字）+ 光感亮度微调 `dockScrimFor`；兜底色与页面同色系（浅白 / 暗黑），无实色纯白。
- **设置项**（`SettingsPage.ets`）：外观分组新增「Dock 模糊度」行（关闭 / 均衡 / 磨砂 三胶囊，选中用官方 `Theme.accent` + `Theme.textContrary`），`setDockBlurMode` 写入 `AppStorage('dockBlurMode')` 与 `Prefs('dock_blur_mode')`；`Index.aboutToAppear` 启动时读取归一化后发布 `dockBlurMode`；「设置」一次点击即进未受影响。
- **双轨共享映射**：`DockGlassCustom.ets` 读取 `@StorageProp('dockBlurMode')` 驱动 `.backgroundBlurStyle(style, { adaptiveColor, scale })`、动态层 `backdropBlur(dockBlur * factor)` 与 `dockScrim()`（`dockScrimFor`），无其它手绘遮罩残留；`DockHdsNative.ets` 同档位透传 `.barBackgroundBlurStyle(style, { adaptiveColor, scale })`，不叠加手绘遮罩，悬浮材质由系统 `barFloatingStyle/systemMaterialEffect` 托管（本地 API 26 SDK 的 `barBackgroundBlurStyle` 已核对公开支持）；`USE_HDS_DOCK=false` 开关未写死旁路。
- 回归守卫：竖屏 Dock 仍居中胶囊 + 拖动/速度吸附/选中同步；横竖屏常驻槽位布局、Side Rail 滑动块与拖拽、搜索页请求令牌/超时解锁、详情/看图无 `geometryTransition`、设置一次即进均未改。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r40.log`）；新签名 HAP 16,832,208 B / sha256 `223e859bbf56e1cf09fa506359153ec41873c1fabe3a9d8b9d347290823d6dd5`，旧包归档 `…-20261222-1418.hap`，已装真机。
- 真机自检：设置页三档芯片均可点选并即时变色（关闭蓝 (4,95,228) / 均衡蓝 (56,132,220) / 磨砂蓝 (45,128,250)）；选「磨砂」后 `aa force-stop` 冷启动重进设置页仍为磨砂选中（`round40_settings_persist.jpeg`），Prefs 持久化生效；随后已切回默认「均衡」；「我的→设置」正常进入。

## 2026-12-22（第二十九轮）— Dock 选中/滑块同步与速度吸附 / 搜索页并发解锁 / 侧栏拖拽 / 去灰紫色块

- **Dock 拖拽丢目标与选中不同步**（`DockGlassCustom.ets`）：根因为 `activeTab` 是普通成员，父级 `switchTab` 后子组件不更新，选中图标停留在旧 Tab，滑块移到新 Tab（截图1），且 `onDockTap` 以旧 `activeTab` 判重会吞掉点击；另 `onDockPanEnd` 仅用 `dragHover`，快拖松手时易丢目标。修复：`@Prop @Watch('onActiveTabChanged') activeTab` 并在变化时 `animateSliderTo` 同步；`onDockPanStart` 以当前 `sliderX` 为起点；记录 `lastVelocityX`，`onDockPanEnd(velocityX)` 用 `clampDockX(sliderX + v*0.06)` 速度预测 + 最近槽吸附；`onActionCancel`/宽度变化统一 `resetDockTransient()` 复位并释放 DockMotion；根节点 `hitTestBehavior(Transparent)` 仅胶囊 Tab 槽位接收手势。
- **搜索页选项防卡死**（`SearchPage.ets`）：`loadTags` 原 `try/finally` 缺失，异常会让 `tagsLoading` 永久 true；补 `try/catch/finally` + 8s 超时解锁（`tagsGuardTimer`，`aboutToDisappear` 清理）。`doSearch` 增加 `searchToken` 请求令牌与 `mode/sort/query` 快照，旧请求返回不覆盖新选项/不提前清 `loading`；异常 catch 解锁并提示；`selectMode`/排序同项连击直接忽略，避免重复并发请求。
- **横屏 Side Rail 跟手拖拽**（`Index.ets`）：新增 `railDragging/railStartY/railHover/railLastVelocityY`，胶囊内 Column 绑定纵向 `PanGesture`：按下取当前 Tab 偏移，拖动 `railY=clamp(start+offsetY, 0, 4*58)` 跟手并触感切换 hover，松手按 `velocityY*0.06` 速度预测最近槽 spring 吸附（`animateRailTo` → `Motion.TAB_SLIDER_MS` + `curves.springMotion`），`onActionCancel` 回弹当前 Tab；拖拽期间图标/文字按 `railHover` 高亮；仅 ≥600vp 挂载，竖屏卸载无热区。
- **去灰紫色块/统一材质**（`Glass.ets`、`DockGlassCustom.ets`）：`navHighlight` 由低透明蓝紫 hex 改为官方语义色 `Theme.bgElevated`（`$r('sys.color.ohos_id_color_component_normal')`），滑块/Side Rail 选中底为中性胶囊（文字/图标仍 `Theme.accent`）；`dockScrim` 改为与页面同色系 `#A6FFFFFF/#A6000000`，光感档位同步白/黑基色（暗 `#80/#4D`、浅 `#B3/#73`）；Dock 胶囊模糊改 `BlurStyle.COMPONENT_REGULAR`（与顶栏/Side Rail 一致），保留细边/高光/阴影与 `backdropBlur` 动态层。
- 保留：双轨开关 `USE_HDS_DOCK=false` 未旁路、横竖屏常驻槽位不重建、详情/看图无 `geometryTransition`、设置整行热区+导航锁。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r39.log`）；新签名 HAP 16,815,024 B / sha256 `6fa0c354b0ea5894776363ee1d3e785fc0c753ec00ecf0c3a3f1b66ca8fd700d`，旧包归档 `…-20261222-1410.hap`，已装真机。
- 真机自检：竖屏顶栏采样纯白 (255,255,255) 与页面同色；Dock 点「搜索」→ 搜索页正常、再点「推荐」→ 恢复推荐（`round39_search.json`/`round39_back_rec.json`），选中/滑块同步修复；测试中设备发生一次横屏状态（`round39_after_drag.json` 捕获 Side Rail 5 项 + 4 列网格），随后自动回竖屏；快速拖拽与搜索选项连击在设备被手动旋转/触屏干扰下未完成完整断言，留待人工复测。

## 2026-12-22（第二十八轮）— 横竖屏互切整页刷新止血

- **根因**：`Index.ets` 主壳 `Row` 内 `if (this.useRail()) { this.railWrap() }` 作为第一个子节点条件插拔；跨 600vp 时子节点位置漂移，ArkUI 重建其后的内容 `Column` → `tabContent()` 整棵页面子树销毁重建 → `RecommendPage/RankingPage/SearchPage/FavoritesPage/ProfilePage` `aboutToAppear` 重新触发 `reload()/load()`，表现为整页刷新、滚动位置丢失、图片重新加载。`activeTick/visibleTick/routes` 在旋转中未变化，但重建重跑了加载逻辑。
- **修复**（`Index.ets`）：`Row` 始终保留两个固定子节点——左侧 Side Rail 槽位 `Column().width(this.useRail() ? 72 + this.leftInset : 0)`（内部才条件挂载 `railWrap()`，竖屏宽 0 且不渲染，横屏 72+leftInset 挂载，无残留热区），右侧内容 `Column` 位置恒定承载 `tabContent()`；HDS 备用分支条件改为纯 `USE_HDS_DOCK`（不随横竖屏切换）。Dock 仍只在 `!useRail() && !searchEditing && !keyboardShown` 时作为 `Stack` 末尾子节点挂载/卸载，不影响内容子树身份。旋转仅重算 `windowWidthVp/windowHeightVp` 与网格列数（`gridColumns`/`IllustGrid.effectiveColumns`），不再卸载任何列表页。
- **保留**：`GlassHeader`（`COMPONENT_REGULAR` + 页面同色 scrim + 羽化）、Side Rail 独立滑动指示块、`DockGlassCustom`/`DockHdsNative`/`DockSwitch` 双轨隔离（默认自绘轨道）、详情/看图无 `geometryTransition`、缩略图缓存隔离+pin、历史延后写入、「我的→设置」整行热区+导航锁，均未回退。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r38.log`）；新签名 HAP 16,799,514 B / sha256 `2f2f0a53d669e4e1588a5b61637d668ef3a051330f6a13e76653d102b95d1df6`，旧包归档 `…-20261222-1405.hap`，已装真机启动正常（竖屏 Dock/列表回归正常）。
- 旋转验证限制：真机 LMR-AL00 无 hdc 旋转指令，`uitest uiInput` 不支持旋转，3 次横竖互切需人工执行；代码级确认 `tabContent()` 子节点索引在 0 与 72+leftInset 槽位间保持恒定、旋转路径不再触发 `aboutToAppear/reload()/load()`。

## 2026-12-22（第二十七轮）— 顶栏去色差 / Side Rail 独立滑动块 / 双轨 Dock 隔离

- **顶栏色差根因与修复**（`Glass.ets`）：色差来自 `GlassHeader` 的 `BlurStyle.COMPONENT_THICK` 灰色材质叠加偏灰 scrim `#8CF7F8FA`（白底页上采样 236,234,235 vs 页面 255）；改为 `backgroundBlurStyle(BlurStyle.COMPONENT_REGULAR, { adaptiveColor: AdaptiveColor.DEFAULT })` + 与页面同色系 scrim（浅 `#A6FFFFFF` / 暗 `#A6000000`）与羽化终点（`#00FFFFFF`/`#00000000`）；根容器/`Navigation` 的 `Theme.bgPrimary`、状态栏扩展区无实色白底或 `inactiveColor` 残留。真机竖屏顶栏复采样为 (255,255,255)，与页面一致，滚动后模糊仍生效。
- **横屏 Side Rail 独立滑动块**（`Index.ets`）：核对 API 26 SDK 无公开 HDS 竖排导航可直接替代（`HdsTabs`/`HdsSideBar` 属 HMS 且 LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` vs 系统资源），保留自绘但升级为：玻璃胶囊容器改用 `BlurStyle.COMPONENT_REGULAR` + `Theme.headerScrim`（与顶栏同色系，打通交界色调）；新增独立指示块层 `Row 52×52/borderRadius group/navHighlight/dockBorder`，通过 `translate y = 6 + railY` 随 `railY` 以 `animateTo(Motion.TAB_SLIDER_MS, curves.springMotion(0.32,0.9))` 纵向滑动（`switchTab`/返回历史调用 `animateRailTo`），Tab 项本身透明仅负责命中与语义色（`Theme.accent`/`textSecondary`）；`>=600vp` 条件挂载 rail、竖屏卸载无残留热区。
- **双轨 Dock 隔离**：新增 `common/DockSwitch.ets`（`USE_HDS_DOCK=false` 单一开关）、`components/DockGlassCustom.ets`（从 Index 抽出的自绘毛玻璃 Dock：完整滑块/拖动/spring/触感/光感 scrim，默认启用）、`components/DockHdsNative.ets`（官方 `@kit.UIDesignKit` `HdsTabs` 方案：`BottomTabBarStyle + TabBarSymbol`、`barFloatingStyle(hdsMaterial ADAPTIVE)`、`barBackgroundBlurStyle`、`applyHideAnimation/ShowAnimation`）；`Index.ets` 删除内联 dockBar/滑块状态，改为按开关渲染对应组件。编译状态：两套均在 Clean 下 0 error 0 warning（`compatibleSdkVersion` 提升至 6.1.0(23) 以满足 HdsTabs API 23 声明）；运行态 `DockHdsNative` 因 LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` 仍会退化为整宽底栏，故开关默认 `false`，不再在其上叠补丁。
- 保留回归保护：详情/看图无 `geometryTransition`（原生 pop）、主列表缩略图缓存隔离+同步 peek+pin、详情历史退场后写入、「我的→设置」整行热区 + 导航锁。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r37.log`）；新签名 HAP 16,799,979 B / sha256 `b7f66f9cf6c202d7ee1c281b2b4ad6022672b35980bf80a643aace83cc2b5165`，旧包归档 `…-20261222-1355.hap`，已装真机。
- 真机自检（浅色竖屏）：顶栏区域 (255,255,255) 与页面一致无灰带；Dock 居中悬浮胶囊（文案 x137–1139）切「推荐/排行/我的」正常；「我的→设置」一次即进；详情返回推荐正常且无飞脱。横屏 Side Rail 滑动块/顶栏交界与暗色为编译+代码级核对（真机无 hdc 旋转指令）。

## 2026-12-22（第二十六轮）— 竖屏复用共享 GlassHeader 模糊/羽化顶栏

- **共享组件**（`Glass.ets GlassHeader`）：抽离 `@BuilderParam content` + `onHeight` 回调，内部统一 `backgroundBlurStyle(BlurStyle.COMPONENT_THICK, { adaptiveColor: AdaptiveColor.DEFAULT })` + `backgroundColor(Theme.headerScrim)`（浅 `#8CF7F8FA`/暗 `#80000000` 轻量兜底，禁止纯白实底）+ 14vp `linearGradient` 下缘羽化（`headerScrim → headerFade`）；非按钮层 `hitTestBehavior(Transparent)` 放行列表滚动与控件点击，羽化层 `None`；`onAreaChange` 挂在外层测完整高度（含羽化）。
- **三页接入**（`RecommendPage/RankingPage/FavoritesPage`）：删除各自 `wideHeader()/glassHeader()` 分支，竖屏/横屏一律使用 `GlassHeader { headerBar() }` 覆盖顶栏；首屏滚动列统一 `top: headerH + 10`（实测外层高度，首屏卡片 y=353 对顶栏底 y=323 留约 10vp，无遮挡）；不再区分横竖屏。
- **边界保持**：`Index.ets` Dock/Side Rail 未改动（竖屏悬浮 Dock 仍居中胶囊 bounds `[38,2596][1237,2775]`）；`ActorPage` 顺带保留既有未提交的 `gridColumns/gridMargin/GRID_MAX_WIDTH` 统一补丁。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r36.log`）；新签名 HAP 16,750,224 B / sha256 `dc87074c1b6c29c618955ec5b63be59bf4d377b2516e4326a0ec2bd9eb45052e`，旧包归档 `…-20261222-1345.hap`，已装真机。
- 真机自检：竖屏顶栏 bounds y133–323（模糊区内采样随下方卡片变化 (236,234,235)），首屏卡片 y=353 不遮挡；上滑后卡片进入 y=133 顶栏之下仍被羽化/模糊覆盖；Dock 与切页、设置入口未受影响。暗色与横屏（无 hdc 旋转）沿用同一 `GlassHeader` 逻辑，待人工复测。

## 2026-12-22（第二十五轮）— 局部回滚 HdsTabs 恢复悬浮 Dock + 横屏 Side Rail 玻璃质感

- **回滚止血**：HdsTabs 虽能编译并在真机渲染，但 LMR-AL00 系统缺少 `ohos_hmos_hds_tab_pattern` 资源，`barFloatingStyle` 无效、底栏退化为整宽白条（无悬浮/模糊质感）。按用户策略暂停 HdsTabs 强行替换，`Index.ets`/`SettingsPage.ets`/`build-profile.json5` 恢复到 `5335b9b`（自绘悬浮 Dock：`COMPONENT_THICK` 背景模糊 + 轻量中性 scrim + 高光/描边层 + 漫反射阴影 + 淡蓝胶囊滑块；恢复「Dock 光感材质」设置与 AmbientLight；compatibleSdkVersion 回 5.0.5(17)）；`Glass.ets` 保留并恢复 `dockScrim/dockBorder/dockBorderWidth/dockSlider/dockShadow` token。保留不动的文件：`RecommendPage/RankingPage/FavoritesPage`（横屏顶栏 `COMPONENT_THICK` 模糊 + 14vp 羽化 + 首屏 `top: headerH+10`）、`IllustGrid.effectiveColumns()`、`DetailPage/ViewerPage/IllustCard`（无 `geometryTransition`、缩略图缓存隔离/pin、历史延后单次写入）、`SettingsPage` 整行热区 + 导航锁。
- **横屏 Side Rail 质感优化**（`Index.ets sideRail/railWrap`）：由零散透明项改为悬浮玻璃胶囊容器（`COMPONENT_THICK` 背景模糊 + `Theme.dockScrim` + `Theme.dockBorder` 细边 + `shadow(18, dockShadow)`），项 52×52、间距 6、容器内边距 6、圆角 `Radius.large/group`；选中态由实心强调蓝块改为 `Theme.navHighlight` 轻量品牌色底 + `Theme.dockBorder` 细边 + `Theme.accent` 图标/文字，未选中 `Theme.textSecondary`，与竖屏 Dock 语义色/选中层级统一；`>=600vp` 才挂载，竖屏不残留热区。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r35.log`）；新签名 HAP 16,760,583 B / sha256 `3c8b7915018a6a6a5424a6083bb656fc259e3305400381a651e3d2797fe48140`，旧包归档 `…-20261222-1340.hap`，已装真机并启动。
- 真机自检：竖屏 Dock 文案 bounds x 137–1139（居中胶囊，非整宽），像素采样可见背后彩图透出（模糊/半透明生效）；切「我的」「推荐」正常；「我的」→「设置」一次即进；详情返回推荐正常。横屏 Side Rail 与顶栏模糊为编译 + 代码级核对（真机无 hdc 旋转指令）。

## 2026-12-22（第二十四轮）— 横屏顶栏实时模糊/羽化过渡 + 网格列数自适应 + 竖屏 Dock 安全区

- **竖屏 Dock 安全区**（`Index.ets hdsBar`）：HdsTabs 根部补 `.padding({ bottom: Math.max(bottomIndicatorHeight, 0) })`，原生页签栏上移至 y 2607–2750（底部留 98px 手势条避让），竖屏 `<600vp` 稳定挂载、`>=600vp` 条件卸载保留 Side Rail。
- **横屏顶栏材质与羽化**（`Glass.ets` + `RecommendPage/RankingPage/FavoritesPage`）：新增 `Theme.headerScrim`（浅 `#8CF7F8FA` / 暗 `#80000000` 低不透明兜底）与 `Theme.headerFade`（同 RGB 全透明）；`windowWidthVp >= 600` 时顶栏改为悬浮覆盖层：`backgroundBlurStyle(BlurStyle.COMPONENT_THICK, { adaptiveColor: AdaptiveColor.DEFAULT })` + `linearGradient` 14vp 下缘羽化渐隐；顶栏非按钮区域 `hitTestBehavior(HitTestMode.Transparent)` 放行下方列表滚动/点击，羽化层 `None`；列表首屏加 `top: headerH + 10`（`onAreaChange` 实测顶栏高度）避免遮挡第一排卡片；排行筛选项保持横向 Scroll + `layoutWeight(1)`，右侧 margin 14 不挤压「刷新」。
- **少条目巨图修复**（`Glass.ets IllustGrid`）：根因是 `columns` 为普通成员，旋转跨断点后父页未重算旧列数（星标 2 条按 2 列撑满横向）；`IllustGrid` 改为 `effectiveColumns() = gridColumns(this.columns)` 始终按当前 `windowWidthVp` 重解析，旋转后星标自动按 4+ 列布局、单卡不再被撑宽。
- **保留既有止血**：详情/看图无 `geometryTransition`（原生 pop），`IllustCard` 缩略图缓存键隔离 + 同步 `peek` + pin，详情历史退场后单次合并；设置入口整行热区 + 导航锁一次即进。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r34.log`）；新签名 HAP 16,725,613 B / sha256 `270cc50b16fac75703affb705d0b02b4600425d04c3a3fbef5c1abdbbfc54f35`，已装真机；竖屏 Dock 槽位 bounds `y 2607–2750`、切「我的」「星标」正常、「设置」一次即进（`round34_*.json`）。横屏顶栏模糊/羽化与列数自适应为编译 + 代码级验证（真机无 hdc 旋转指令）。

## 2026-12-22（第二十三轮）— 底部导航改用官方 UIDesignKit HdsTabs（删除自绘 Dock）

- **SDK 实查更正**：本机 API 26 SDK 的 `hms/ets/kits/@kit.UIDesignKit.d.ts` 实际导出 `HdsTabs/HdsTabsAttribute/HdsTabsController/HdsTabsFloatingStyle/HdsTabsBackgroundStyle/HdsBarWidthRangeOptions/HdsAnimationMode/HdsBarMode/ExtendBarMode/hdsMaterial` 等（此前 NATIVE_CAPABILITY_AUDIT 的「无 UIDesignKit」结论过时，已更正）；`hds/ets/api/@hms.hds.hdsBaseComponent.d.ets` 声明 `HdsTabs(options?: HdsTabsOptions)`、`barFloatingStyle(style?: Optional<HdsTabsFloatingStyle>)`、`barBackgroundBlurStyle(style, options?)`、`barMode(HdsBarMode)`、`onTabBarClick/onChange`、`HdsTabsController.applyHideAnimation/applyShowAnimation/changeIndex`；`@hms.hds.hdsMaterial.d.ets` 声明 `MaterialType.ADAPTIVE/IMMERSIVE`、`MaterialLevel.ADAPTIVE`；`tab_content.d.ts:850` 声明 `BottomTabBarStyle.of(icon, text)`。HdsTabs since 6.0.0(20)、barFloatingStyle/hdsMaterial since 6.1.0(23)，`build-profile.json5` compatibleSdkVersion 由 5.0.5(17) 提升至 6.1.0(23)。
- **重构**（`Index.ets`）：彻底删除自绘 Dock（`dockBar`/模糊层/滑块状态/拖拽手势/dockScrim/DOCK_* 常量/DockMotion 订阅）与 `SettingsPage` 旧「Dock 光感材质」开关及 AmbientLight 接线；竖屏 `<600vp` 使用 `HdsTabs({ barPosition: BarPosition.End, index, controller })` + 5 个 `TabContent().tabBar(BottomTabBarStyle.of(TabBarSymbol{normal/selected: SymbolGlyphModifier(sys.symbol.*).fontColor([Theme.textSecondary/Theme.accent])}, label))`，`.barFloatingStyle({ barSideMargin:12, barBottomMargin:max(indicator-8,12), systemMaterialEffect:{ materialType: ADAPTIVE, materialLevel: ADAPTIVE }, thermoCtrl:true })`、`.barBackgroundBlurStyle(COMPONENT_THICK, { adaptiveColor: DEFAULT })`、`.animationDuration(Motion.TAB_SLIDER_MS)`；`≥600vp` 条件渲染彻底卸载 HdsTabs，仅保留 Side Rail + tabContent；搜索编辑/键盘弹出通过 `hdsController.applyHideAnimation/applyShowAnimation(HdsAnimationMode.CLICK_ANIMATION)` 隐藏/恢复页签栏；`switchTab`/返回历史程序化同步 `changeIndex`。
- **运行时问题与降级**：首次真机启动 `ReferenceError: TabBarSymbol is not defined`（SDK 只有类型声明无运行时构造器）→ 改为对象字面量 `const sym: TabBarSymbol = { normal, selected }` 编译并运行正常。真机日志 `ResourceManager: GetPatternByName error name = ohos_hmos_hds_tab_pattern`：LMR-AL00 系统缺少 HDS Tab 图案资源，`barFloatingStyle` 悬浮胶囊效果未生效，HdsTabs 自动降级为原生标准底部页签栏（仍为原生组件+系统材质，未回退到任何自绘 Dock）；该降级如实记录，未硬写私有接口。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r33.log`）；新签名 HAP 16,711,624 B / sha256 `c1b5c8aa643d9f515ac975e8a01582dc5bc0be16506d70f2ba2c05c30c9d5b0d`，已安装真机并启动。
- 真机自检：HdsTabs 原生底部 5 槽位（推荐/排行/搜索/星标/我的）渲染正常，切「我的」「排行」正常；「我的」→ 点「设置」一次即进设置页（`round33_settings_final.json`）；浅色下原生栏像素 (231,232,234) 与白色页面对比可辨；深色采样与横竖屏切换（真机无 hdc 旋转指令）待补。

## 2026-12-22（第二十二轮）— 移除详情主图共享元素飞回（止血主图飞脱叠压按钮）

- **出错定位**：`DetailPage.ets` 主图圆角 Stack 上 `.geometryTransition(this.geoId(), { follow: true })` + `.opacity(this.heroDim)` + `.scale({x:heroScale,y:heroScale})` 与 `onAppear` 兜底动画；`ViewerPage.ets` 图片同样绑定 `geometryTransition`；`IllustCard.ets` 源卡片 `.geometryTransition(this.geoId())`；`Index.ets` `isHeroNav` 驱动 `systemTransition(NONE)`/`fallbackPop` 延迟 pop。复测截图显示 pop 过程中当前详情主图脱离原容器尺寸（缩成小条）叠压在「收藏/下载」按钮与简介上、原位留白，属 ArkUI 跨 NavDestination `geometryTransition` 退场未复位/层级脱离布局流。
- **止血补丁**：彻底移除 `IllustCard`/`DetailPage`/`ViewerPage` 三处 `geometryTransition` 及其 `heroDim/heroScale/heroFallback/heroExitDim` 透明度缩放状态与 onAppear 兜底动画；`Index.isHeroNav` 恒为 false，`NavDestination.systemTransition` 统一 `DEFAULT`（原生平滑进退场），`open()` 去掉 heroActive/heroExitDim 注入。详情主图保留固定 `coverWidth()/coverHeight()` 占位 + `borderRadius(Radius.medium)` + `clip(true)` + 顶层描边覆盖层；看图页仅保留 `imgAlpha` 淡入与 `zoom` 缩放；`onRoutePopped` 对带 `heroId` 路由（详情/看图）继续延后 `HERO_EXIT_MS + 20ms` 更新 `routes/visibleTick`，避免退场帧主列表重建。
- 保留：`COLOR_MODE_NOT_SET`、既有 API 26 语义资源、相关推荐已加圆角边框、Dock/Side Rail、看图页顶栏红圈区域均未改。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r32.log`）；新签名 HAP 16,730,087 B / sha256 `085be899f0c18eb73a57821455a3ae72db2372d73d72be67014c2d3bee511396`，已安装真机并启动。
- 真机复测（13:21–13:24，`artifacts/screenshots/round32_cycle*`）：第 1/3/4 组成功采样显示详情主图为单一封面图 `[48,323][1229,1117]`（无小图叠压按钮/无白块），返回推荐正常；第 2/5 组采样与转场/用户触屏重叠出现错位，期间检测到 QQ 聊天前台（用户在用），已按共享设备红线停止自动化，完整 5 连测待空闲时复测。

## 2026-12-22（第二十一轮）— 作品详情返回退场单路径收口

- **卡点定位**：① `fallbackPop` 只改 `heroExitDim` 淡出，但源卡片/目标封面的 `geometryTransition` 绑定仍在 → 淡出与共享元素两套退场叠加；② `onRoutePopped` 在 pop 回调帧同步改 `@State routes`/`visibleTick` → `activeTick` 变化驱动推荐/我的页整项重绘落在退场帧；③ `popRoute` 退场仍触发 `flashHeroActive` → 所有卡片退场帧同步重绘；④ `NavDestination.systemTransition(NONE)` 与页面无 `pageTransition`，原生转场未双触发，异常来自①②③叠加。
- **最小修复**：`Index.fallbackPop` 先置 `AppStorage('heroFallback')=1`（IllustCard/DetailPage/ViewerPage 的 `geometryTransition` 改绑 `heroFallback > 0 ? '' : geoId()`，SDK 明确空串清绑定），pop 后 80ms 恢复；`IllustCard/DetailPage/ViewerPage` 入场锚点失效时同样走 `heroFallback` 原地淡入+微缩放；hero 路由 `onRoutePopped` 延迟 `HERO_EXIT_MS + 20ms` 再更新 `routes/visibleTick`（`open()` 前强制 `flushPendingPop()`），退场帧不再重绘主列表；`popRoute` 移除退场 `flashHeroActive`；`popRoute`/`onBackPressed` 增加 `fallbackTimer/popFinalizeTimer` 重复返回吞并，保证单次 pop 只执行一套退场。详情历史写入维持退场后 `HERO_EXIT_MS + 260ms` 单次合并。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r31.log`）；新签名 HAP 16,742,361 B / sha256 `6bbcaec5bbff16d1a9d54c198439c7c81e236a47e76f408405fabd4ae0530b48`，已安装真机 LMR-AL00 并启动成功。
- 真机实测（13:15–13:17，`artifacts/screenshots/round31_*`）：① 首屏卡片→详情→返回推荐正常；② 推荐滑动后卡片→详情→返回推荐正常；③ 卡片→详情→看图（1/1，下载本页/分享）→下滑回详情→返回推荐正常。无崩溃/无白屏；动画连贯性为主观项，功能路径与状态均恢复正确。

## 2026-12-22（第二十轮）— 详情白底图顶层描边 / 原生光感悬浮 Dock / 返回顺畅度

- **详情页白底图圆角与边界（锁定 `DetailPage.ets` 实际组件 + `IllustCard` 共用）**：根因是容器 `.border` 画在子节点之下，被 100% 满铺的 `Image` 盖住导致边界不可见。改为在圆角 Stack 内追加顶层描边覆盖层 `Column().width/height('100%').borderRadius(Radius.medium).border(mediaBorderWidth, mediaBorder).hitTestBehavior(None)`（详情主图与列表/相关推荐卡片同样），`Theme.mediaBorder` 浅色加强为 `#33000000` 1vp、暗色透明；主图外层 `borderRadius + clip(true) + geometryTransition(follow:true)` 同层，圆角不被未裁切外层破坏；相关推荐卡片（纯文字卡片）补同档圆角 + 描边。
- **返回顿挫**：设置页 `NavDestination` 移除 `systemTransition(NONE)`，恢复原生 DEFAULT 平滑进退场（无共享元素，无半屏残影）；详情标题栏原生返回不再全局触发 `flashHeroActive`（避免返回瞬间所有卡片同步重绘）；详情浏览历史写入延后到 `HERO_EXIT_MS + 260ms`，避开退场动画与主线程序列化峰值。
- **原生光感悬浮 Dock**（`Glass.ets` + `Index.ets`）：`backgroundBlurStyle(BlurStyle.COMPONENT_THICK, { adaptiveColor: AdaptiveColor.DEFAULT })` + 低不透明度中性着色层（浅 `#66F7F8FA` / 暗 `#4D000000`；光感档位浅 `#80/#66/#4D`、暗 `#66/#4D/#38`，关闭光感回退固定值）；新增顶层折射边缘/高光渐变层（`linearGradient` 白高光 + `dockBorder` 极细描边，`hitTestBehavior(None)`）与低不透明漫反射阴影 `shadow(radius 24, offsetY 6)`；滑块由实心蓝块改为轻量品牌色高亮胶囊 `Theme.dockSlider`（浅 `#240A59F7`/暗 `#330A59F7`），选中图标/文字改用官方 `Theme.accent`；滑块过渡沿用 `Motion.TAB_SLIDER_MS` 弹性曲线、拖动吸附 `Motion.DOCK_SNAP_MS`；模糊装饰层与高光层全部 `hitTestBehavior(None)`，仅 Tab 槽位响应点击；≥600vp 仍卸载 Dock 走 Side Rail。
- SDK 校验（本地 API 26 d.ts）：`BlurStyle.COMPONENT_THICK/COMPONENT_REGULAR/COMPONENT_ULTRA_THICK`、`backgroundBlurStyle(style, options?)`、`BackgroundBlurStyleOptions.policy/inactiveColor`、`BlurStyleOptions.adaptiveColor/scale`、`AdaptiveColor.DEFAULT`、`shadow(ShadowOptions)`、`linearGradient`、`hitTestBehavior(HitTestMode.None/Block)` 均公开存在；未找到系统「材质等级/环境光材质」公开 API（沿用 `AmbientLight` 三档仅调 scrim 透明度）。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r30.log`）；新签名 HAP 16,739,148 B / sha256 `50f54c8751097a8dc18f625924e7a6d4c1e33625f4ac5f868fe11edc24ccefe1`，旧包归档 `…-20261222-1310.hap`，Downloads 同哈希。自检为已编译 + 代码级核对；真机浅/暗色、实时模糊、白底边界与设置连点回归待补（13:08 真机前台为系统界面，未抢占）。

## 2026-12-22（第十九轮）— 设置点击防重入 / 详情返回卡片闪重载修复

- **Bug 1 · 我的页设置需多次点击**（`Index.ets`、`ProfilePage.ets`）：
  - 根因：`open()` 仅靠 150ms 时间戳锁 `openLockUntil` 静默丢弃点击；`routes` 镜像若因 pop 回调滞后/转场打断残留 `settings`，后续点击被 `routeIdentity` 去重永久跳过；`NavPathStack.pushPathByName` 异常无回滚复位。
  - 修复：改为 `navBusy` 显式导航锁，由 `NavDestination.onShown/onHidden` 与 `push` 的 `onPop` 回调统一 `endNavLock()`，并加 450ms 超时兜底；锁期间的点击存 `pendingRoute`，锁释放后自动执行不丢弃；简单页（settings/downloads/login/hidden）额外用 `navStack.getAllPathName()` 真实栈顶同名去重；`pushPathByName` try/catch 回滚镜像并复位锁。`ProfilePage.entryRow` 整行 Row 加 `hitTestBehavior(Block)`，图标/标题/副标题/箭头/内边距全部落入行级热区。
  - 设置页 `NavDestination` 保持 `STANDARD` + `bgPrimary` 不透明底与 `systemTransition(NONE)`，无半屏残影。
- **Bug 2 · 详情返回主界面卡片图片先重载再退场**（`Glass.ets`、`DetailPage.ets`）：
  - 根因：`IllustCard.loadCover` 仅异步 `ImageLoader.load(...).then` 回填 `pixelMap`，卡片若在返回时重新挂载/重建会先闪一帧空占位再出图；列表缩略图未 pin，`ImageLoader.trim()` 可能释放上屏 PixelMap；详情进入时两次 `addHistory`（`aboutToAppear` seed + `load` merged）即时写状态层。
  - 修复：`IllustCard.loadCover` 先 `ImageLoader.peek()` 同步命中内存缓存并上屏（禁止闪回空占位），异步分支加 `coverToken` 防过期回写；固定封面缓存键 `coverUrl/thumbUrl` 与详情/看图 `masterUrl` 隔离；卡片挂载期间 `pin` 自己显示的缩略图、`aboutToDisappear` 解除；详情浏览历史改为 `historyPending` 单次合并写入，并延后到退出动画（`HERO_EXIT_MS + 40ms`）结束后再 `AppState.addHistory`。退场锚点仍走 `heroAnchorUsable` → 不可用即 `fallbackPop` 原地淡出/微缩放，不阻塞等待图片。标题栏返回走原生 pop 时同样 `flashHeroActive` + 导航锁。
- 不变量：`COLOR_MODE_NOT_SET`、既有 `$r('sys.color.*')/$r('sys.float.*')/SymbolGlyph`、Dock 居中/滑块/防透字、≥600vp Side Rail、多列自适应、看图页顶栏红圈区域均未改动。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r29.log`）；新签名 HAP 16,729,355 B / sha256 `d81714c0e09b1f51b578f7ce3e10868ef7cec5ec666af17694583b28015c1198`，旧包归档 `…-20261222-1256.hap`，Downloads 同哈希。自检为已编译 + 代码级核对；真机回归（连点设置 5 次、副标题区点击、推荐/排行→详情→看图→返回 ×3）待空闲时补测。

## 2026-12-22（第十八轮）— 浅色白底图圆角描边 / 浅色 Dock 对比度 / 详情相关推荐与首屏留白

- **白底/浅底图圆角可读性**（`Glass.ets`、`DetailPage.ets`）：新增 `Theme.mediaBorder`（浅色 `#24000000`，暗色透明）与 `Theme.mediaBorderWidth`（浅色 1vp，暗色 0），给 `IllustCard` 封面圆角 Stack 与详情主图圆角容器补极轻描边，描边与 `clip(true)` 同一外层壳层，白底插画不再与浅色页面融合致圆角“消失”；暗色零变化。
- **浅色 Dock 对比度与层次**（`Glass.ets`、`Index.ets`）：`Theme.dockScrim` 浅色 `#BFF2F4F6`(75%) → `#E6E4E7EC`(90% 中性灰)，新增 `Theme.dockBorder`/`dockBorderWidth`（浅色 1vp `#40000000`，暗色保持 0.5vp `#40FFFFFF`）；`Index.dockScrim()` 光感档位浅色同步改用 `E4E7EC`（强光 `#F0`/正常 `#E6`/弱光 `#BF`），暗色 `#E6/#BF/#A6 + 000000` 不变。防透字、Dock 居中、滑块几何与 ≥600vp Side Rail 未动；底部列表避让仍统一 `dockContentInset()`（Dock 60 + 间距 `max(ind-8,12)` + 12 呼吸间隙），四个列表页一致。
- **详情页核对**（`DetailPage.ets`）：相关推荐当前为纯文字卡片（无缩略图），补 `mediaBorder` 描边与既有 `Radius.medium` 统一；首屏滚动列补 `top: 8` 留白，封面不再紧贴标题栏。看图页顶栏/红圈区域未触碰；`COLOR_MODE_NOT_SET` 与既有 `$r('sys.color.*')/$r('sys.float.*')/SymbolGlyph` 未改。
- 构建/产物：Clean + `assembleHap` 0 error 0 warning（`artifacts/build_r28.log`）；新签名 HAP `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap` 16,725,885 B / sha256 `5a795fb7b26dec36b17a10c9ab054b2d1aa5e20acfafdc78dd0ae8b80775e6b5`，旧包归档 `…-20261222-1238.hap`，Downloads 副本同哈希。**自检状态：已编译 + 代码级核对；真机浅/暗色视觉复测待补**（12:57 检测到 QQ 前台持续触屏，按共享设备红线未安装/未抢前台）。

## 2026-12-22（第十七轮·GLM 分工轮）— B1 横竖切状态保持 / B2 看图翻页修复 / B3 Dock 残留复位 / B5 光感 scrim

> 依据 `docs/handoff-round-2026-12-22.md` 与 `WORK_DISPATCH.md`（G1→G5）；执行角色 GLM（写码+构建），真机验收留给 Kimi。派发前取证结论见 `WORK_DISPATCH.md` 取证表，B5 SDK 能力探测见 `docs/material-probe.md`。

- **G1 · B1 横竖切换推荐页刷新/丢状态**（`Index.ets`）：根布局 `if (this.useRail())` 两个分支各自持有 `tabContent()`，跨 600vp 断点时 if 分支切换销毁重建整个 Tab 子树 → `RecommendPage.aboutToAppear` 重跑 `reload()`。改为 Tab 内容常驻单实例（Row 内 sideRail 用 `if` 覆盖层挂载/卸载），Dock/动态模糊层独立 `if` 浮层——旋转/折叠不再触发 Tab 页重建。
- **G2 · B3 Dock 滑块残留/材质失效**（`Index.ets`）：拖拽中旋转跨断点时 Dock 子树销毁、PanGesture `onActionCancel` 不可达 → `dragging` 卡 true，重建后 `onDockAreaChange` 的 `!dragging` 门控挡住 sliderX 重算。新增 `railMode` 跟踪 + `resetDockTransient()`：`dragging/dragHover` 复位、`DockMotion.release()`、sliderX 对齐当前 Tab、`dockBlur/sliderScale` 动画归零回基准材质。
- **G3 · B2 看图卡顿/异常重复加载**（`ViewerPage.ets` + `ImageLoader.ets` + `DetailPage.ets` + `Index.ets`）：
  - `loadPage` 成功分支补 `token !== errorToken` 丢弃——快速翻页时旧页图异步完成后不再覆盖新页（原仅失败分支有校验，乱序必现覆盖）。
  - 缓存未命中不再 `pixel=undefined` 清屏：保留上一张（Image 节点与 geometryTransition 不重建），新图就绪后淡入替换；首图仍走 loading 态。
  - `ImageLoader` 新增 `pin/unpin`：`trim()` 淘汰跳过正在显示的 URL，不再 `release()` 已上屏 PixelMap（此前 90 张上限 FIFO 可释放当前显示图，黑块/重复解码来源之一）；ViewerPage 翻页换 pin、aboutToDisappear 解 pin；DetailPage 封面同法。
  - 翻页成功后静默预取下一页 `ImageLoader.load(pageUrl(index+1))`（失败静默不伪造）。
  - `Index.open()` 连点防抖 260ms→150ms（防双 push 主责由 routeIdentity 去重承担），缓解「进入看图概率需多次点击」。
- **G4 · B4 动画**：不改代码（用户定案不重构转场层；点击失效已由 G3 openLock 缓解，空飞已有 `fallbackPop`/`HeroAnchor` 视口门控）。
- **G5 · B5 Dock 光感自适应**（新增 `common/AmbientLight.ets` + `Index.ets` + `Glass.ets` 不动）：SDK 实探 API 26 `sensor.on(SensorId.AMBIENT_LIGHT)` 存在且无 @permission（见 `docs/material-probe.md`）；订阅 1s 上报 + 500ms 节流，lux 分档 `>6000→2 强光 / <150→0 弱光 / 其余 1 正常`，发布 `AppStorage('ambientLevel')`；`Index.dockScrim()` 三档（强 `#E6*` 防透字 / 弱 `#A6*` 显材质 / **NORMAL 档 = Theme.dockScrim 旧值逐字节一致**）。订阅失败/无传感器静默降级 NORMAL（旧行为），`AppStorage('ambientDock')=0` 可整体关闭（代码级开关，真机对比通过前保留）。
- 红线自查：`shared/` Kotlin 与上游 `app/` 零改动；看图页顶栏未触碰；Dock 居中/防透字、Side Rail ≥600vp、浅色沉浸、`COLOR_MODE_NOT_SET` 不变量全部保持；无新增 `$r('sys.*')`（scrim 为半透明遮罩透明度调整，沿用既有色值家族）。
- **Kimi 复核补修**：`ImageLoader.pin/unpin` 改引用计数，避免详情与看图同 URL 时提前解 pin；`ViewerPage/DetailPage` 改为新图真正应用后才切换 pin，并补 `disposed`/令牌防销毁后回写与旧请求 finally 误清 loading；缓存失败时清掉旧页图避免错误页仍显示上一张；Dock 拖拽取消改为复位，宽度变化时拖拽态也归位；光感开关接入设置页并 Prefs 持久化（原为仅内存/代码级），Index 运行时启停订阅。
- 构建/产物：分段增量构建与修正后最终 `artifacts/build_r27_final.log` 均 0 error 0 warning。最终签名 HAP `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap` 16,723,402 B / sha256 `f70134bf87c853208a5e20ae56ac68d939cab19a3c94904231a0af5b57bbe965`，旧包归档 `…-20261222-1235.hap`，Downloads 副本同哈希。合并提交 `6d34209`（DS `docs/round-readout.md` + GLM G1–G5 + Kimi 复核补修）。**真机实测（2026-12-22 12:45–12:52，LMR-AL00）**：`hdc install -r` 成功并启动；已验证推荐加载/切 Tab、卡片→详情、详情→看图（1/6 图片+分享+翻页）、连续快速下一页 ×3 → 4/6 无错误、下滑退场回详情、设置页「Dock 光感材质」开关关/开生效、主题深/浅/跟随系统循环（像素采样深色 (0,0,0)/浅色 (255,255,255)，顶栏沉浸同色）。**待补**：B1 横竖连续旋转 5 次（真机无 hdc 旋转指令）、B2 弱网/缓存重进/失败重试、B3 拖拽中旋转、B4 首次/快速返回稳定性、B6 Cookie 域隔离与浅色观感；12:51 检测到用户真实触屏输入后已按红线停止自动化，证据见 `artifacts/screenshots/round27_*` 与 `docs/round-readout.md` 真机实测补记。

## 2026-12-22（第十四轮）— 浅色修复 / 共享元素转场 / 看图手势与媒体闭环 / 断点联动 / 限制补齐
- 浅色三项（`7217d46`）：根 Stack 铺 `Theme.bgPrimary` + `windowBgColor()` 用 `resourceManager.getColorSync($r('sys.color.ohos_id_color_background').id)` 取实际值设窗口底色（修浅色顶部白条）；Dock 底座 `backgroundBlurStyle` THICK→`COMPONENT_ULTRA_THICK`、`dockScrim` 调 75%（浅 `#BFF2F4F6`/暗 `#BF000000`）恢复磨砂散射且防透字；新增 `Theme.cardBorder`（浅 `#1A000000`/暗透明）极淡边框给浅色卡片分层。
- 共享元素转场（`7671819`）：新增 `common/Hero.ets`（`heroIdFor(tab,id)=hero_<tab>_<id>` + 计数式 `HeroAnchor`）；`IllustGrid.heroTab`→`IllustCard.heroId`，封面 Stack 加 `geometryTransition`；四板块（推荐/排行/星标/搜索）详情路由带 `heroId`；`Index` NavDestination `customTransition` 对 hero 路由抑制侧滑、源存活 300ms 收回到原卡片、源被回收写 `AppStorage('heroExitDim',0)` 淡出+缩至 0.92 兜底；`DetailPage` 封面 `geometryTransition(follow:true)` + opacity/scale 兜底。
- 手势与媒体闭环（`65dc7b5`）：看图页竖向 `PanGesture` 下滑退场（`zoom>1.05` 不触发，>140vp 或速度>900px/s 才退场，否则弹性回位），详情→看图复用同一 `heroId` 做共享锚点回退；看图区右下角悬浮「分享」胶囊（不改顶栏）走 `@kit.ShareKit` `systemShare`；页码按作品存 `AppStorage('viewerIdx_<id>')` 恢复并越界回落；新增 `common/Haptics.ets`（官方 `ohos.vibrator.preset.impact`），星标切换/刷新/看图下载调用。
- 断点与避让（`65dc7b5`）：`Glass.ets` 新增 `gridMargin()/gridGap()`，宽 ≥840vp 时 16→24vp，`IllustGrid` 内置 `@StorageProp('windowWidthVp')` 响应；四页 padding 改引 `gridMargin()`；`Index.onAreaChange` 增 `syncInsets()` 重读 `TYPE_SYSTEM`/`TYPE_NAVIGATION_INDICATOR` 避让，不出现白条回流。
- x64 工具链解锁（`6fa7be6`）经核实：KGP 2.4 `-Xfragment-sources` 下需 `ohosShared` 源目录，双架构 libkn 与注册符号 `org_cpf_kotlin_akinterop_register` 均验证通过，但用户决定取消模拟器路线 → `039afcf` 回滚锁定 akinterop 1.2.0 / arm64-v8a / `ohosMain`；x64 候选库留存 `artifacts/x64_candidate/libkn_ohosx64.so`，配方保留在 `6fa7be6`（可 cherry-pick）。
- 限制补齐：看图分享优先用 `ImagePacker` 将当前页 PixelMap 打成 JPEG 写缓存 + `fileUri` 走 `general.jpeg` 分享，失败回退作品链接文本；页码恢复持久化到 Prefs `viewer_idx_<id>`（内存→Prefs→首页兜底）；星标页长按移除、看图下载补触感。
- 构建/产物：Clean + Debug 0 error / 0 warning；真机（7FE0226305002039）已装此前版本并拉起（`round14_install_home.jpeg`）；最新包 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap` 16,653,053 B / `24277ed8…`，Downloads 副本刷新。**真机/模拟器观感验收项（浅色三项、四板块 hero、下滑退场、图片分享面板、横屏断点）仍待实测。**
- 收尾打磨（第十五轮）：新增 `common/Motion.ets` 统一时长档位（Tab 滑块/Dock 吸附 320、Dock 释放 260、淡入淡出 180、hero 进 320/退 300、兜底 240/260、下滑回弹 240/退场 200、换图 180），替换 Index/Detail/Viewer 散点数值；`open()` 加 260ms 连点防抖；详情页封面首帧 `ImageLoader.peek` 同步接力、仅变化时替换，移除内层 Image 圆角让 Stack 单层圆角+clip；看图 `loadPage` 缓存同步上屏 + 高清换图淡入，按真实像素比例居中适配视口（宽屏节点矩形=绘制矩形，退场锚点不飞偏）；`gridMargin/gridGap` 增 ≥1200vp 32 档，四页 Scroll 内容列 `maxWidth: GRID_MAX_WIDTH(1280)` 居中防超宽拉长/空洞。代码中不存在 Side Rail，导航保留底部居中 Dock。Clean 0/0，签名 HAP 16,664,752 B / `62b93813…`。
- 退场断层专项（`8b18119`）：移除 hero 路由 `customTransition` 空事件过渡（与 geometryTransition 叠加默认侧滑 → 返回推荐瞬间飞出），改 `systemTransition(NONE)`/`DEFAULT` 按路由区分；`HeroAnchor` 拆 source/cover 两命名空间，`IllustCard` 挂 `onVisibleAreaChange` 记录源卡片在视口状态，pop 时 `sourceUsable` 才走几何回退，否则原地淡出+缩 0.92 后再 pop（`fallbackPop`）；详情/看图兜底判断改用新接口；看图 Image 补 `Radius.medium + clip` 同层圆角。Clean 0/0，HAP 16,673,464 B / `e8c39b66…`，已装真机。
- 横屏 Side Rail + 动画收口（第十六轮）：Index 新增 `useRail()`（窗口宽 ≥840vp 隐藏底部 Dock/动态模糊层，启用左侧 72vp 窄边 Side Rail，避让 `leftInset`=TYPE_SYSTEM/TYPE_CUTOUT 左侧挖孔，选中项强调色胶囊）；`gridColumns` 改为按容器宽度自适应（目标卡宽 ~210vp，3..6 列）；Ranking 顶栏收口为单行（标题+横向滚动分类条+刷新）；`IllustCard` 增 `@StorageProp('heroActive')` 转场期隐藏暗角/角标（Index `flashHeroActive` 驱动）；设置页 `NavDestination` 显式 STANDARD + 路由壳铺 bgPrimary，Settings 路由 `systemTransition(NONE)` 消除半屏重叠残影；详情封面失败态 `coverLoading/coverFailed` 防抖，看图失败延迟 260ms token 校验。Clean 0/0，HAP 16,693,632 B / `e4573ef8…`，已装真机。
- Side Rail 断点下调（`31ac772`）：`useRail()` 840→600vp（横屏手机/折叠展开即启用，之前真机横屏未触发）；`gridColumns` 扣除 72vp 侧栏与边距后按目标卡宽 195vp 自适应 3..6 列；看图页主图区加底距 10、单页（total<=1）隐藏上一页/下一页仅留居中缩放按钮、操作栏底部避让手势条（`bottomIndicatorHeight+12`）；详情页底部 padding 提到 `48+max(ind,16)` + Scroll `align(Top)` 防尾部描述硬截断；详情占位移除自有圆角改由外层 Stack 统一圆角+clip。Clean 0/0，HAP 16,699,169 B / `89a398fe…`，已重装真机。
- 横屏视觉割裂修复（`1bd8af1`）：Side Rail 移除 `Theme.glass` 实心底与右侧描边改透明，与右侧共用语义底色贯穿安全区，仅保留选中胶囊；`IllustCard` 封面 Stack 去掉 `constraintSize(maxHeight)`（横屏封顶触发百分比子节点重解析致 Image Contain 内缩露灰边），仅保留确定 `aspectRatio + Radius.medium + clip`，Image `100%×100% ImageFit.Cover` 铺满；角标内边距 6→8；`gridColumns` 宽屏（可用宽≥760vp）最低 4 列起步自适应 3..6。Clean 0/0，HAP 16,691,389 B / `65db42a3…`，已重装真机。

## 2026-12-21（第十三轮）— Dock 防透字 + 卡片对比度 + 多形态断点 + 图标包核对
- Dock 材质：新增 `Theme.dockScrim` 中性高不透明底（浅 `#E6F1F3F5` / 深 `#E0000000`）叠在 `backgroundBlurStyle(COMPONENT_THICK)` 上，消除暖灰偏色与下层卡片文字/点赞数重影；第十二轮动态模糊独立层、滑块居中、单层避让、`COLOR_MODE_NOT_SET` 全部保持。
- 断点：`gridColumns` 改用官方 GridRow 默认阈值（`grid_row.d.ts:403-499`）：`<600vp` 用户基准列、`<840` ≥3、`≥840` 且高 `<500vp`（手机横屏）≥3、其余 ≥4（上限 4）；`display.on('foldStatusChange')` 折叠切换重读避让区；四页 `@StorageProp('windowWidthVp')` 响应。
- 卡片：封面 Stack `aspectRatio + maxHeight + clip(true)` 修横屏标题压图；底部整高暗角渐变 stop 0.6→1 提升浅色插画角标对比；`dockContentInset(ind)=72+max(ind-8,12)` 单一来源替换各页旧避让；推荐/排行/星标 Scroll 内容 Column 补 `width('100%')` 修窄列。
- 灰块回归诚实记录：百分比高度子节点在内容自适应 Stack 中按 `maxHeight` 约束解析（实测 467vp≈938×0.5），一级改整高渐变无效，最终改 Stack 自身定高；证据 `round13_bug_*` / `round13_mid_*`。最终修复 Clean 0 error / 0 warning；真机重装复核待用户设备空闲（交付时手机正被用户操作，已停止真机自动化）。
- 四形态自检：竖屏真机实测；横屏 ≈984×441→3 列、折叠展开 707×773→3 列、平板 1440×960→4 列为代码级断点自检（模拟器全 x86_64，akinterop 1.2.0 无 ohos_x64 变体，arm64 HAP 装不进模拟器；ohosX64 尝试已回滚）。
- 图标包：`小果冻的素材.zip` 仅启动器分层素材（192×192 #80E3E0+白 P），与已确认启动图标同源；新增 0 / 替换 0 / 未覆盖 0，launcher 与 COLOR_MODE_NOT_SET 未动（`docs/icon-sources.md` §6）。
- 产物：签名 HAP 16,601,893 B / `bb30549e…`，旧包归档 `…-20261221-2333.hap`，Downloads 副本刷新。文档 `docs/multi-form-dock-contrast.md`。
- 补充（23:35–23:43）：r13d 真机实测灰块消除（`round13d_*`）；r13e 封面 Stack 统一 `borderRadius(Radius.medium)+clip`、移除 Image/占位各自圆角；`GRID_MARGIN/GRID_GAP 12→16` 单源、搜索页 5 处 16vp 改引常量；占位与插画共用 Stack 定高约束。r13e Clean 0/0 + 真机实测（`round13e_rec0/rec1`）。HAP 16,601,782 B / `74873b94…`，r13d 归档 `…-20261221-2343.hap`。看图页顶栏红圈为用户标注非 Bug 未动。
- 折叠屏/横屏模拟器实测：用户批准解锁工具链（Kotlin 2.4.21-0.2.0-05 + akinterop 1.3.0-12 含 ohos_x64），交接见 `docs/x64-unlock-handover.md`。

## 2026-12-21（第十二轮）— Dock 动态模糊（仅公开 ArkUI API）
- 新增 `common/DockMotion.ets`：拖拽 `GestureEvent.velocityX` / 滚动 `onDidScroll` 逐帧偏移归一化为 0..1 活动度，32ms + 死区 0.04 节流写 `AppStorage('dockMotion')`，Idle/松手立即归零 + 140ms 空闲兜底。
- `Index.ets` 双层材质：底座 `backgroundBlurStyle(COMPONENT_THICK)` 不变；新增与 Dock 同足迹的透明层 `backdropBlur(dockBlur)`（上限 24vp、`HitTestMode.None` 不拦手势），归零时 260ms EaseOut 恢复基准；拖拽期滑块胶囊 `scale 1→1.06` 中心缩放过渡。踩坑：外壳直接叠 `backdropBlur(0)` 会覆盖材质模糊（静态底座消失），故改独立层；证据 `round12_regression_single_layer.jpeg`。
- 五板块滚动挂点：推荐/排行/星标/搜索主 `Scroll` 用 `(xOffset,yOffset,state)` 签名，`ProfilePage` `List` 用 `(scrollOffset,state)` 签名（SDK d.ts 核实）。
- 圆角统一：`Icon.ets` IconButton 唯一数字圆角 `999` → `Radius.capsule`；其余板块已全 Token 化。
- 构建 0 error / 0 warning；模拟器实测静态底座、fling 增强、拖拽中滑块跟随+增强模糊、松手吸附居中（`round12_dock_*.jpeg`）。HAP 16,595,604 B / `07f58131…`，旧包归档 `…-20261221-2308.hap`，Downloads 副本同步刷新。文档 `docs/dock-dynamic-blur.md`。

## 2026-12-21（第十一轮）— 卡片网格统一 + 横屏/宽屏断点
- 统一度量：`Glass.ets` 新增 `GRID_MARGIN=12` / `GRID_GAP=12` / `gridColumns(base)`；推荐/排行/星标三页边距、行列间距、卡片文本内边距（10/10/6/8）统一；网格 `Scroll` 补 `.align(Alignment.Top)` 消除星标页垂直居中空白。
- 行内等高：`IllustGrid.rowRatio` 取行内最高封面比例（收敛 0.66–1.45）作为 `coverRatioOverride`，同行封面等高、文字基线对齐；`IllustCard` 封面 `constraintSize({ maxHeight: windowHeightVp * 0.5 })` 防横屏标题裁切。
- 横屏断点：`Index` 根容器 `onAreaChange` 写 `AppStorage('windowWidthVp'/'windowHeightVp')`；宽屏自动扩列（`floor(width/240)`，上限 6）；Dock `width('94%') + constraintSize({ maxWidth: 560 })` 保持居中紧凑；底部避让仍单一来源不叠加。
- 构建 0 error / 0 warning；模拟器竖屏实测星标/排行网格对齐无裁切（`round11_*.jpeg`）；横屏为代码级适配（模拟器无旋转注入）。HAP 16,577,643 B / `3a2a19f7…`，旧包归档 `…-20261221-2247.hap`，并复制一份到 `C:\Users\muzi\Downloads\`。文档 `docs/grid-landscape-fix.md`。

## 2026-12-21（第十轮）— 最终收尾：官方资源复核 + Dock 滑块修复 + 上游图标 + Release 打包
- Dock 滑块：`Index.ets` 将 `onAreaChange` 移入滑块所在内层 `Stack`，按 `(width - 8) / 5` 计算格宽与 `translate` 基准（gap 2、滑块高 52/y 4），`clampDockX`/`nearestTabForX` 约束 PanGesture 拖动与松手吸附，Tab 列 `justifyContent/alignItems Center` 居中；底部避让仅保留 Dock 外框 `margin.bottom`。模拟器逐 Tab 点击 + 拖动吸附验证（`round10_*.jpeg`）。
- 启动崩溃修复：`AppState.applyResourceColorMode` 记录 `appliedColorMode` 并在 `setColorMode` 前赋值，阻止 `onConfigurationUpdate → refreshSystemTheme → applyTheme` 在「跟随系统」主题下无限递归 `RangeError: Stack overflow!`。
- 上游图标：临时 `git fetch upstream`（`f3e426d`）确认上游仅 Android；按上游 `ic_launcher_background/foreground.xml`（#80E3E0 + 白 P scale 0.68）生成 `AppScope` 与 `entry` 的 `background/foreground`（1024）与 `startIcon`（144），`layered_image.json` 引用不变，`start_window_background` 改 `#80E3E0`；模拟器桌面图标已刷新。
- 编译告警清零：新增 `common/Toast.ets` / HAR `components/HdUi.ets`（safeToast/safeAlert/safeActionSheet，58 处弃用 API 迁移）、`getHostContext` 2 处；`Prefs/AuthService/HiddenMediaStore/MediaSourceRegistry/HiddenPlayerController` 补 try/catch；media/crypto syscap 加 `canIUse` + `// @SuppressWarnings syscap`；`DownloadManager.exportToAlbum` 受限权限 `WRITE_IMAGEVIDEO` 用 `// @SuppressWarnings permission` 并保留沙箱回退；`entry/src/main/cpp/CMakeLists.txt` 加 `-Wno-unused-command-line-argument` 消除 SDK clang 驱动告警。Clean + Debug 全量构建 **0 error / 0 warning**。
- Release：`buildMode=release` 构建签名成功（仅 hvigor 1 条未开混淆提示）；产物 `Pexiov-1.6.119-harmony-arm64-release-signed.hap`（8,170,195 B，`7668d334…`）；Debug 最终包 16,569,455 B / `b41921b9…`；旧包全部时间戳归档。文档 `docs/final-wrapup.md`（资源清单/改动清单/保留手写实现/图标与缓存提醒）。

## 2026-12-21（第九轮）— 纯官方原生化规范收敛
- 全部颜色改官方 sys.color（background / card_bg / component_normal / list_separator / emphasize / text_primary·secondary·tertiary / text_primary_contrary / warning / connected / alert），AppState.applyTheme 同步 setColorMode 使系统资源跟随深浅色；HiddenTheme 同步。
- 圆角改官方 sys.float.corner_radius_level12/10/8/6/4（24/20/16/12/8）。
- 图标全部改官方 SymbolGlyph + sys.symbol（house/ranking/magnifyingglass/heart/person/gearshape/download/eye_slash/slider_horizontal_2/arrow_clockwise/xmark/chevron_*/play_fill 及 _fill 对）；删除自绘 SVG rawfile 与 BackAction。
- 所有二级页启用 NavDestination 系统标题栏（圆形毛玻璃返回按钮），移除 Detail/Viewer/Actor/Novel/Downloads/Login/HiddenHome 手写返回头部；隐藏媒体内页返回改圆形图标按钮。
- 触感改官方 preset（ohos.vibrator.preset.impact, count 1）；EntryAbility.onConfigurationUpdate 同步 setWindowSystemBarProperties 状态栏反色。
- 文档 docs/official-native-convergence.md（含官方资源清单与保留手写项）；HAP 08020281…；截图 39–42。

## 2026-12-21（第八轮）— 纯血 HarmonyOS NEXT 风格重构
- 色板：`Theme` 去灰去描边（bgPrimary `#000000`、bgCard `#1A1A1D`、bgElevated `#262629`、divider `#1AFFFFFF`、accent `#0A59F7`、文字 `#E6/99/66FFFFFF`；glassBorder 透明全局停用 1px 描边；`GlassBackground` 纯黑 + expandSafeArea）。
- 圆角：`Radius` 改为 24/20/16/12 + capsule/circle（HiddenRadius 同步）；63+ 处引用已用 Token。
- 原生 Grouped List：`ProfilePage` 重写（24vp 资料卡、下载+设置同组 20vp、浏览历史整组平铺 + 0.5vp 缩进分割线）；`SettingsPage` 重写为 ListItemGroup（内容过滤/外观/屏蔽/下载/AI/隐藏媒体/关于）并由 `Navigation + NavDestination` 承载（系统标题栏/返回按钮，AI 输入框 12vp `#262629` 无描边）。
- Index：路由栈迁移到 ArkUI 原生 `Navigation(this.navStack)` + `NavDestination`（mirror routes + onPop 同步）；Dock 改为 `backgroundBlurStyle(COMPONENT_THICK)` 毛玻璃浮动栏 + `Stack` 分离的 `#0A59F7` 高亮滑块 + `PanGesture` 拖动/`curves.springMotion()` 吸附 + `vibrator.startVibration` 轻震（新增 VIBRATE 权限）；底部间距 `Math.max(bottomIndicatorHeight-8,12)`。
- EntryAbility：全屏布局 + `TYPE_NAVIGATION_INDICATOR` 高度写入 `AppStorage('bottomIndicatorHeight')` + `avoidAreaChange` 更新。
- 搜索页：Search 44/胶囊/`#1A1A1D` 无边框；分类 chip 无边框（选中 `#0A59F7`）；标签卡 16vp + `#99000000` 蒙层；大标题 30fp。
- 列表：推荐/排行/星标/搜索/详情/画师/小说/下载/我的/设置 全部补 `edgeEffect(Spring)` 与底部偏移（一级 `80+indicator`，二级 `indicator+24`）。
- 构建成功；HAP `490cc6fa…`；文档 `docs/harmonyos-next-style-refactor.md`；截图 `37`–`38`。

## 2026-12-21（第七轮）— 圆角规范统一 + 底部黑边修复 + 原生能力审计
- 新增 `common/Radius.ets`（capsule/large/medium/small/circle/badge）与隐藏媒体 `HiddenRadius`；全工程 **63 处** `borderRadius` 硬编码全部替换为语义 Token（entry 12 文件 + hidden-media 4 文件）。
- 修复窗口底部黑边：`EntryAbility` 启用 `setWindowLayoutFullScreen(true)`；`GlassBackground` `expandSafeArea(SYSTEM, TOP|BOTTOM)`；`Index` 以 `getWindowAvoidArea(TYPE_SYSTEM/TYPE_NAVIGATION_INDICATOR)` + `avoidAreaChange` 动态计算 `topInset/bottomInset` 并仅对内容容器统一 padding；`applySystemBarStyle` 按主题设置系统栏前景/背景色（`themeTick` 驱动）。
- 新增 `NATIVE_CAPABILITY_AUDIT.md`（SDK 实查：无 UIDesignKit/HDS、无 ShareKit；PhotoViewPicker/pasteboard/Refresh 可用未接入）、`docs/radius-and-window-fix.md`、`CHANGELOG_AGENT.md`。
- 构建：`hvigorw assembleHap` BUILD SUCCESSFUL；新 HAP 存入 `artifacts/` 并安装模拟器验证（黑边消失、Dock 位置/手势条/圆角）；上一版 HAP 保留。

## 2026-12-21（第六轮）— 搜索页专项优化 + 图标体系上游化
- 搜索页：键盘/编辑时隐藏 Dock（`onEditingChange` + `avoidAreaChange TYPE_KEYBOARD`）；编辑态专用布局—历史优先（单条删除/清空）、分类对应建议（真实 `tagInfo` 相关标签，防抖+缓存）、紧凑可展开标签墙（4↔8 张 74vp）、原生 Search 样式与状态反馈、`Scroll.align(Top)` 修复；`AppState.clearSearchHistory`；`TagWallService` 封面上限 18→8。
- 图标：`tools/convert-nexioui-icons.js` 将上游 NexioUI@0.1.11 `Regular` 矢量定义转换为 17 个 SVG（`resources/rawfile/icons/`）；`components/Icon.ets`（Icon/IconButton/BackAction + 上游溯源）；隐藏媒体 `HdIcon`；替换全部字符/Emoji 图标（Dock/返回/收藏/下载/刷新/筛选/隐藏等）；`docs/icon-sources.md`。
- 文档 `docs/search-page-optimization.md`；截图 `19–32`；新 HAP `2eb64ae1…`。

## 2026-12-21（第五轮）— 导航返回统一 + 原生 Search 栏 + 深浅主题
- `NavManager.ets`（浮层栈/页面拦截器/键盘状态/routeIdentity）；`Index` 重写 `onBackPress` 优先级、路由与 Tab 保活、Tab 历史、`open` 去重、`KeyboardAvoidMode.RESIZE`、`themeTick` 重挂载；`SearchPage` 原生 `Search` 组件；`Theme` 双色 token + 设置页主题循环 + `EntryAbility.onConfigurationUpdate`；隐藏媒体内部返回；`docs/navigation-and-search-rework.md`；截图 `01–18`。

## 2026-12-21（第四轮）— 上机验证与运行期修复
- 排行 404（空日期）/HTML（桌面 UA）/收藏数（rating_count 回退）；画师搜索补 Authorization；原图 jpg→png→gif 候选回退；收藏编辑弹窗（`is_registered` 语义、写后校验、删除）；屏蔽管理解除列表；搜索门槛筛选 + `searchFiltered` 自动翻页预算；`docs/migration-status.md` 更新。

## 2026-12-21（第一~三轮）— 审计、工程搭建、核心功能
- 共享层 KMP（core/models/pixiv-api/repository/translation/download/ohos-bridge，`PexiovCore` FFI）；ArkTS 客户端与隐藏媒体 HAR；签名 HAP 上模拟器首页渲染；见 `docs/dependency-audit.md`、`docs/architecture.md`、`docs/migration-status.md`。
- 横屏详情收口（`r26`）：详情主图改适配框（宽上限 760vp 居中、横屏保底高 250vp、高上限 520 或 `windowHeightVp*0.62`），Image `100%×100% ImageFit.Cover` 填充外层单次 `Radius.medium + clip`（新增 `coverRatio/coverWidth/coverHeight`，`initCoverRatio` 在 seed 与 merged 更新）；底部内容 padding 提至 `72 + max(ind,16)` 保留相关推荐与手势条间距；侧栏保持透明沉浸、底部手势条避让已含于列表 `dockContentInset` 与侧栏 bottom padding。
## 2026-12-27（第六十一轮）— 彻底清理 Hidden media / 媒体扩展 + 状态栏/顶栏双态无缝

- **Hidden media 全部移除**：删除 `harmony/features/hidden-media/` HAR 目录；`build-profile.json5` 移除该模块；`entry/oh-package.json5`/`lock` 移除 `hidden_media` 依赖；`Router.ets` 删 `ROUTE_HIDDEN`；`Index.ets` 删 import / `HiddenMediaStore.init` / `hiddenBackHandler` / `ROUTE_HIDDEN` 标题·返回·destination 分支；`ProfilePage.ets` 删 Hidden media 入口与 state；`SettingsPage.ets` 删 Hidden media 区块、解锁 7 连击（`onVersionTap`/`promptUnlockHidden`/`setHiddenEnabled`/`VERSION_TAPS_TO_UNLOCK`/`versionTaps`）；三语 string.json 各删 19 个 hidden key（335/335/335，key 集一致，en 无 CJK）。
- **状态栏/顶栏双态无缝（根因：窗口底色仍取 `ohos_id_color_background` 而页面已用 `bgPage`；浅色顶栏 COMPONENT_REGULAR 材质自带白色调）**：`Index.windowBgColor()` 改读 `sys.color.background_secondary`（= bgPage，兜底 `#F1F3F5`/`#0D0D0F`）；`Index` 注册 `ThemeModeController.setApplier(new IndexSystemBarApplier(...))`，三态切换/冷启动/avoidAreaChange 同帧刷新 `setWindowSystemBarProperties`（栏色透明+内容色）+ `setWindowBackgroundColor`；`Theme.headerScrim/headerFade` 改 bgPage 同 RGB（浅 `#A6F2F3F5`/`#00F2F3F5`，深 `#A6000000`/`#00000000`）；`GlassHeader` 浅色 `BlurStyle.NONE`、深色保留 `COMPONENT_REGULAR`。
- **验证**：`hvigorw assembleHap`（debug）BUILD SUCCESSFUL；模拟器像素采样：暗色 For you/Ranking/Profile/详情 跨状态栏边界均 RGB(0,0,0)，浅色 Profile/For you/Ranking 均 RGB(242,243,245)。
- **交接**：`docs/handoff-2026-12-27-round61.md`（本轮改动与待办）。

## 2026-12-27（第六十轮）— 最小接线 MediaNetClient + 状态栏/Dock 视觉统一

- **MediaNetClient → ImageLoader 最小接线**（`common/ImageLoader.ets`，+96/−64）：`init` 调 `wireMediaNet()`，注入 `ImageMediaFetcher`（复用 `ImageLoader.imageHeaders()` 并合并 MediaNetClient 的 Referer/超时）与 `ImageDiskAdapter`（复用既有 cacheDir 读写）；`loadScoped` 改为 `MediaNetClient.loadWithKey(key, true)`（内存字节 LRU → 磁盘 → in-flight 合并 → 网络，含重试/并发上限 6/熔断/`allowFallbackCache`），ImageLoader 仍负责 PixelMap 解码、pin/unpin、状态机与 `tierOf`/`normalizedKeyOf` 辅助。
- `infra/media-net/MediaNetClient.ets` 增 `loadWithKey(key, allowFallbackCache)`：不重写 CDN 路径（ImageLoader 已规范化的真实尺寸 URL 原样请求），只复用缓存/并发/重试/熔断管线；`load(raw, tier)` 仍保留规范化入口。
- **状态栏安全区 + Dock 材质统一（对齐 Profile 层级）**：`GlassBackground`/`Index` 根与 `Navigation` 背景 `bgPrimary` → `bgPage`（`sys.color.background_secondary`，与「我的」页底同色）——顶部 padding=topInset 外露的状态栏区域与页面底同色，消除顶栏割裂；`Theme.headerScrim`/`Theme.dockScrim` 深色 `#A6000000` → `#A6202224`，`DockBlur.dockScrimFor/dockSurfaceFor` 深色 hex `000000` → `202224`（与 Profile 卡片表面 `comp_background_primary` 同族），浅色保持白；Dock 仍 capsule 圆角、0.5vp 发丝边。
- **暂不合并（按要求）**：Kotlin `Prefill`/`TranslationBatch` 的 FFI 暴露与 `akinterop` KSP 源集修复；`libkn.so` 保持 12-22 版本不动。本地约束兜底（ArkTS `PrefillConstraintEngine`/`Prefill.ets` 与 `PrefillGuard` 校验）保持可用。
- **Profile 副标题核对**：Settings 副标题中英均不含 theme/外观；`theme_mode_*` 与 `settings_section_display` 词条三语齐全；en_US 无 CJK 混排（0 条）。
- **验证**：`hvigorw assembleHap`（debug）BUILD SUCCESSFUL；模拟器 LMR-AL00 实测：Feed/Ranking/Search/Profile 四页在浅色/深色下渲染正常，Feed 图片经新管线加载成功，主题开关三态循环正常，设置页无 Theme 入口（截图 `D:\12.21\.shots\r60_*.jpeg`）。
