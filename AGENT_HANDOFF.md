# AGENT_HANDOFF — Pexiov → HarmonyOS 移植交接文档

- 交接时间：2026-12-21（Asia/Shanghai）
- **当前收口（2026-12-27 第六十三轮）**：双参考分工收口（壳层借鉴 `PiliNara` ohos、业务/媒体契约对齐 `Rinrroy/Pexiov` Android）；完成统一安全区契约、透明系统栏/全屏容器、顶栏内容避让、转场隐藏一级壳层与路由镜像校正、`FeedQuery` 刷新契约、Search 画师/小说 URL 补齐与 `ImageLoader.trim` 保护、详情主图恢复；真机浅/暗双态顶栏零重叠与滚动/详情复测通过。**已知遗留（非阻塞）**：状态栏真透明沉浸式形态暂缓至后续沉浸式/看图页迭代；搜索页全媒体/暗色完整截图与最终版转场逐帧录屏待补齐。详见 `docs/harmony-ohos-closeout.md`。
- 原 Agent 平台：TraeCode（本地 Windows 开发环境，模型 DeepSeek-V4.1-Flash-1214）
- 当前完成阶段（2026-12-22 00:45 更新，第十四轮）：**浅色修复 + 共享元素转场 + 看图手势/分享/触感 + 断点避让联动**——根容器/窗口底色取官方背景值消除浅色白条，Dock `COMPONENT_ULTRA_THICK`+75% 中性底，浅色卡片 `cardBorder` 分层；`helper Hero.ets` 实现 `hero_<tab>_<id>` 计数锚点、四板块卡片→详情→看图共享元素 `geometryTransition` 与回收兜底；看图下滑退场、`systemShare` 图片文件分享（回退链接）、页码 Prefs 持久化恢复；`Haptics.light()` 星标/刷新/下载/移除；`gridMargin()/gridGap()` ≥840vp 24vp 与 `syncInsets()`。x64 解锁已回滚（`039afcf`，配方留 `6fa7be6`，候选库 `artifacts/x64_candidate/`）。Clean 0/0，最新包 16,653,053 B / `24277ed8…` 已发布；**真机观感验收（浅色三项/hero/下滑/分享/横屏）仍待实测**。详见 `CHANGELOG_AGENT.md` 第十四轮与 docs/multi-form-dock-contrast.md。上一轮（第十三轮）为 Dock 防透字+卡片对比度+多形态断点；第十二轮为 Dock 动态模糊（docs/dock-dynamic-blur.md）；第十一轮为卡片网格统一（docs/grid-landscape-fix.md）
- 第十五轮（2026-12-22 00:34 收尾打磨）：`common/Motion.ets` 统一时长档位；open 防连点；详情/看图首帧缓存接力+换图淡入；看图按真实比例居中适配（宽屏退场锚点不偏）；≥1200vp 边距/间距 32 + 内容列 maxWidth 1280 居中；代码无 Side Rail，保持底部居中 Dock。Clean 0/0，HAP 16,664,752 B / `62b93813…`。
- 第十七轮（2026-12-22，GLM 分工轮，依据 `docs/handoff-round-2026-12-22.md` + `WORK_DISPATCH.md`）：B1 横竖切 Tab 子树重建修复（tabContent 提升常驻单实例）；B3 跨断点/拖拽取消/宽度变化复位 Dock 瞬态；B2 看图 loadPage 成功/失败/finally/恢复页码令牌校验 + 缓存未命中保留上一张 + `ImageLoader.pin/unpin` 引用计数保护上屏 PixelMap + 下一页预取 + `open()` 连点锁 260→150ms；B5 `AmbientLight.ets` 以 API 26 公开 `sensor.on(AMBIENT_LIGHT)` 三档驱动 `dockScrim()`，设置页「Dock 光感材质」开关 + Prefs 持久化，关闭恢复固定旧材质；B4 不做动画重构。合并提交 `6d34209`（含 DS `docs/round-readout.md`、GLM `WORK_DISPATCH.md` G1–G5、Kimi 复核补修）。Clean 0/0，最终 HAP 16,723,402 B / `f70134bf…`，旧包归档 `…-20261222-1235.hap`。**真机实测（LMR-AL00，12:45–12:52）**：安装启动成功；已验证推荐加载/切 Tab、卡片→详情→看图（1/6）、快速连点下一页 ×3→4/6 无错误、下滑退场、设置页「Dock 光感材质」开关生效、主题深/浅/跟随循环（顶栏沉浸像素同色）。**待补**：B1 横竖连续旋转 5 次（真机无旋转指令）、B2 弱网/缓存重进/失败重试、B3 拖拽中旋转、B4 返回稳定性、B6 Cookie 域隔离与浅色观感；12:51 用户触屏后已停手，证据见 `artifacts/screenshots/round27_*`、`docs/round-readout.md`。
- 第十八轮（2026-12-22 12:58）：浅色收口——`Theme.mediaBorder/mediaBorderWidth`（浅 1vp `#24000000`、暗透明）补 `IllustCard` 封面与详情主图圆角容器；`Theme.dockScrim` 浅色 `#E6E4E7EC`(90%)、`Theme.dockBorder/dockBorderWidth`（浅 1vp `#40000000`、暗 0.5vp `#40FFFFFF`），光感浅色档位同步 `E4E7EC`，暗色与防透字/滑块/侧栏不变；相关推荐（纯文字卡片无缩略图）补描边、详情首屏列 `top: 8`；Clean 0/0，HAP 16,725,885 B / `5a795fb7…`（旧包归档 `…-20261222-1238.hap`）。已编译 + 代码级核对；真机浅/暗色复测待补（12:57 QQ 前台触屏未抢占）。
- 第十九轮（2026-12-22 13:05）：Bug1 设置点击——`Index` 用 `navBusy` 导航锁（`onShown/onHidden/onPop` 复位 + 450ms 兜底 + `pendingRoute` 排队不丢点击）+ `getAllPathName()` 真实栈顶同名去重 + push 异常回滚，`ProfilePage.entryRow` 整行 `hitTestBehavior(Block)`；Bug2 卡片闪重载——`IllustCard` 封面 `ImageLoader.peek` 同步命中+`coverToken`+挂载 pin/卸载 unpin，缓存键固定 coverUrl/thumbUrl，详情 `historyPending` 单次合并延后 `HERO_EXIT_MS+40` 写入。Clean 0/0，HAP 16,729,355 B / `d81714c0…`（旧包 `…-20261222-1256.hap`）；真机回归待补。
- 第二十轮（2026-12-22 13:10）：详情主图/卡片白底圆角——顶层描边覆盖层（容器 border 被满铺 Image 盖住的根因修复），`mediaBorder` 浅 `#33000000` 1vp，相关推荐卡片同步；返回顿挫——设置恢复原生 DEFAULT 转场、标题栏返回不再全局 `flashHeroActive`、历史写入延后至 `HERO_EXIT_MS+260`；Dock 原生光感材质——`COMPONENT_THICK` + 低透明中性 scrim + 高光/描边层 + 漫反射阴影 + 淡蓝胶囊滑块 + `Theme.accent` 选中层级，装饰层全部 `hitTestBehavior(None)`。Clean 0/0，HAP 16,739,148 B / `50f54c87…`（旧包 `…-20261222-1310.hap`）；真机视觉/回归待补。
- 第二十一轮（2026-12-22 13:17）：详情返回退场单路径——`heroFallback` 清空 `geometryTransition` 绑定（fallback 淡出不再与共享元素叠加），hero pop 镜像/visibleTick 延后 `HERO_EXIT_MS+20`，移除退场 `flashHeroActive`，重复返回吞并；Clean 0/0，HAP 16,742,361 B / `6bbcaec5…` 已装真机并完成首屏/划走后/看图后三组返回实测（均正常回推荐）。
- 第二十二轮（2026-12-22 13:25）：止血详情主图飞脱——移除 IllustCard/DetailPage/ViewerPage 全部 `geometryTransition` 及 heroDim/Scale 状态，`Index.isHeroNav` 恒 false、二级页统一原生 NavDestination DEFAULT 转场；详情主图保留固定宽高+clip+圆角描边；Clean 0/0，HAP 16,730,087 B / `085be899…` 已装真机；复测中 3 组采样正常（主图单一封面无叠压），期间 QQ 前台用户在用已停手，5 连测待补。
- 第二十三轮（2026-12-22 13:35）：底部导航改为官方 `@kit.UIDesignKit` `HdsTabs`（删除自绘 Dock/滑块/模糊层与旧光感设置），`BottomTabBarStyle+TabBarSymbol(对象字面量)`+`barFloatingStyle(hdsMaterial ADAPTIVE)`+`barBackgroundBlurStyle`，≥600vp 条件卸载 HdsTabs 保留 Side Rail；compatibleSdkVersion 升至 6.1.0(23)；真机 LMR-AL00 缺 `ohos_hmos_hds_tab_pattern` 资源 → 悬浮样式降级为原生标准页签栏（如实记录）；Clean 0/0，HAP 16,711,624 B / `c1b5c8aa…` 已装真机，实测切页与设置一次即进正常。
- 第二十四轮（2026-12-22 13:40）：竖屏 HdsTabs 补底部手势安全区；横屏（≥600vp）推荐/排行/星标顶栏改悬浮 `COMPONENT_THICK` 实时模糊 + 14vp 羽化渐变 + 轻兜底，Transparent 放行滚动，首屏 top=headerH+10；`IllustGrid.effectiveColumns()` 修复旋转后星标等少条目沿用旧列撑成巨图。Clean 0/0，HAP 16,725,613 B / `270cc50b…` 已装真机；竖屏 Dock 位置/切页/设置一次即进实测通过，横屏项待空闲旋转复测。
- 第二十五轮（2026-12-22 13:42）：回滚 HdsTabs（真机缺 `ohos_hmos_hds_tab_pattern` 致整宽白条）恢复悬浮 Dock 与旧光感设置，保留横屏顶栏模糊/羽化与网格列数修复；Side Rail 改悬浮玻璃胶囊 + `navHighlight` 轻选中态 + accent 语义色。Clean 0/0，HAP 16,760,583 B / `3c8b7915…`（旧包 `…-20261222-1340.hap`）；真机实测悬浮 Dock/切页/设置一次即进/详情返回正常，横屏项待人工旋转复测。
- 第二十六轮（2026-12-22 13:48）：抽出共享 `GlassHeader`（`COMPONENT_THICK` 模糊 + 轻兜底 + 14vp 羽化 + Transparent/None 命中 + 外层 onAreaChange），推荐/排行/星标竖屏横屏统一复用，首屏 `top: headerH+10`；Dock 未动。Clean 0/0，HAP 16,750,224 B / `dc87074c…` 已装真机；竖屏实测顶栏模糊/羽化与首屏避让正常，暗色与横屏待人工复测。
- 第二十七轮（2026-12-22 14:00）：顶栏改 `COMPONENT_REGULAR` + 页面同色 scrim 消除灰带；Side Rail 加独立滑动指示块层（`railY` spring 动画）+ headerScrim 玻璃；拆出 `DockGlassCustom.ets`（默认）/`DockHdsNative.ets`（HdsTabs 备用）+ `DockSwitch.ets` 单开关，Index 仅按开关装配；compatibleSdkVersion 6.1.0(23)，两轨均 0/0 编译，Hds 轨运行态因缺 pattern 资源仍降级未启用。Clean 0/0，HAP 16,799,979 B / `b7f66f9c…` 已装真机；竖屏浅色顶栏/Dock/切页/设置/详情返回实测通过，横屏与暗色待人工复测。
- 第二十八轮（2026-12-22 14:08）：修复横竖屏互切整页刷新——根因 `Index` 主壳 `Row` 首个 `if(useRail)` 兄弟导致内容 Column 重建；改为常驻侧栏槽位（宽 0↔72+leftInset）+ 恒定位置内容 Column，HDS 分支不再随断点切换。Clean 0/0，HAP 16,799,514 B / `2f2f0a53…` 已装真机；真机无旋转指令，3 连旋转与请求日志需人工/后续验证。
- 第二十九轮（2026-12-22 14:15）：Dock `@Prop activeTab` 同步+速度预测吸附+取消复位；搜索页 `searchToken` 并发防护 + `loadTags` try/finally+8s 超时解锁 + 同项连击忽略；Side Rail 纵向 PanGesture 跟手拖拽+spring 吸附；`navHighlight/dockSlider` 改官方 `Theme.bgElevated`、Dock scrim 改白/黑同色 + `COMPONENT_REGULAR`。Clean 0/0，HAP 16,815,024 B / `6fa0c354…`（旧包 `…-20261222-1410.hap`）已装真机；竖屏切页/顶栏白色实测通过，快拖与搜索连击因设备旋转/触屏干扰待人工复测。
- 第三十轮（2026-12-22 14:20）：新增 `DockBlur.ets` 三档（off/balanced/frosted，默认 balanced）+ SettingsPage「Dock 模糊度」芯片与 Prefs 持久化；DockGlassCustom 用 `BackgroundBlurStyleOptions.scale`+动态层系数+同色系兜底，DockHdsNative 仅透传 `barBackgroundBlurStyle` 不叠手绘遮罩。Clean 0/0，HAP 16,832,208 B / `223e859b…`（旧包 `…-20261222-1418.hap`）已装真机；三档点选与冷启动持久化实测通过（已恢复均衡）。
- 第三十一轮（2026-12-22 14:28）：修横屏→竖屏星标错位——`IllustGrid.columns` 改 `@Prop` 且五页改传基准 `AppState.columns`（不再传预展开列数），`effectiveColumns()` 实时按 `windowWidthVp` 重算；三列表页 `windowWidthVp` watch 重置 `headerH` 清除横屏留白缓存。Clean 0/0，HAP 16,838,736 B / `5058e40f…`（旧包 `…-20261222-1425.hap`）；竖屏星标 2 列 bounds 实测正常，3 连旋转需人工复测。
- 第三十二轮（2026-12-22 14:40）：`GlassHeader` 加 `expandSafeArea(TOP)` 同色模糊延伸状态栏且 Transparent 不劫持控制中心；`DockMotion` 新增滚动收纳阈值（下 24vp 收/上 14vp 展/180ms 转向清零/260ms 冷却/onReachStart 回顶），发布 `dockHidden`，`DockGlassCustom` 平移淡出、`DockHdsNative` 走控制器官方隐藏动画，切 Tab/旋转/取消复位。Clean 0/0，HAP 16,843,617 B / `f0ecce50…`（旧包 `…-20261222-1435.hap`）已装真机；上滑收起/下滑展开/顶栏无接缝实测通过，控制中心手势与旋转待人工确认。
- 第三十三轮（2026-12-22 14:55）：星标迁出 Dock/Side Rail → `ROUTE_FAVORITES` 独立 DivDestination 页 + ProfilePage 条件入口（角标 `favoriteCount`）+ SettingsPage `显示「星标」入口`（`showMineFavorites`/`show_mine_favorites` 默认 true 持久化）；Dock/侧栏收缩为 4 槽（我的=3），双轨同步。Clean 0/0，HAP 16,849,204 B / `35947a41…`（旧包 `…-20261222-1450.hap`）已装真机；4 槽 Dock、入口显隐开关与跳转实测通过。
- 第三十四轮（2026-12-22 14:36）：修复「我的」星标/设置偶发吞首击——`Index.reconcileRoutesMirror()` 按真实 `getAllPathName()` 截断残留 routes 镜像，在 `open/onBackPress/popRoute` 调用。Clean 0/0，HAP 16,847,841 B / `4f149988…`（旧包 `…-20261222-1500.hap`）已装真机；自检因用户切 QQ 前台中断，待空闲补测。
- 第三十五轮（2026-12-22 14:38）：新增 `common/SegmentMotion.ets`（200ms EaseOut/0.97 刻度/可覆盖执行）；Ranking 11 胶囊 + loadToken + reset 不清空旧列表；Search 分类/排序胶囊同款动画 + 结果保留挂载 + hasVisibleResults 占位条件；Settings 模糊度芯片同款动画 + Prefs 异常兜底。Clean 0/0，HAP 已打包但**未装真机**（QQ 前台用户在用），连点/旋转实测待空闲补。
- 第三十六轮（2026-12-22 14:42）：我的页浏览历史收口——`ProfilePage` 移除长列表，新增单行入口（角标+箭头，排在设置下方）；新增 `HistoryPage.ets` + `ROUTE_HISTORY`（复用 AppState.history，清空动作移入历史页）。Clean 0/0，HAP 16,868,542 B / `9ee4fbc7…`（旧包 `…-20261222-1515.hap`）已装真机；入口顺序、历史/星标/设置单次点击、历史行→详情→返回实测通过；3 连旋转需人工。
- 第三十七轮（2026-12-22 14:45）：AmbientLight 改 2s 低频 + 1s 节流 + EMA 0.25 连续 ambientBlend（迟滞 ambientLevel）；DockBlur 按档 ±range 插值与浅色 −8；DockGlassCustom 620ms 缓动；DockHdsNative 透传 MaterialType/BlurStrategy 并记录无公开 lux→HDS 接口；Clean 0/0，HAP 已打包但未装真机（QQ 前台用户在用），自检待补。
- 第三十八轮（2026-12-22 14:50）：`DockBlur.dockSurfaceFor` 新增；SearchPage 红圈区（标题/Search/分类/排序）接入 `dockBlurStyle`+`dockScrimFor`+`dockSurfaceFor`+620ms 缓动+10vp 羽化，替换 bgCard 实色底；分段动画保持 200ms。Clean 0/0，HAP 16,885,756 B / `d5e821a1…`（旧包 `…-20261222-1525.hap`）已装真机；搜索页布局正常，连点/明暗/旋转因设备被切走待补测。
- 第三十九轮（2026-12-22 15:00）：搜索栏/选项光圈——`Theme.haloRing/haloGlow`（明暗双字面量低透明品牌蓝）；SearchPage `fieldFocus` + `fieldHalo()` overlay（1.3vp haloRing 描边 + 0 偏移 haloGlow 辉光 + 220ms opacity 收放 + `hitTestBehavior(None)`），Search `.onFocus/.onBlur` 驱动（取消/失焦干净回收）；作品/画师/小说与排序选中胶囊加 `border+shadow` 光圈，纳入既有 200ms 分段动画随胶囊同步交接；未触碰提交/联想/历史/输入法/Dock 双轨。Clean 0/0，HAP 16,893,784 B / `6862f594…`（旧包 `…-20261222-1455.hap`）已打包未装真机（QQ 前台用户在用），光圈收放/连点/旋转自检待空闲补。
- 第四十轮（2026-12-22 15:05）：底栏光感/搜索光圈收口——SDK 核对 `BlurStyleActivePolicy`（默认 ALWAYS_ACTIVE，无需改动）与 `backgroundBrightness`（可用不接线，避免高饱和内容观感漂移）；`Motion.MATERIAL_EASE_MS=620` 统一 Dock/搜索页头三处材质过渡；`setEditing(false)` 强制回收 `fieldFocus` 防 blur 丢失残留。真机四项自测通过：聚焦光圈/取消回收无残留（`r50_focus/r50_blur.jpeg`）、连点 10 次追帧不卡死、浅色高饱和图下 Dock 无色块跳闪 + 快拖吸附不丢目标（`r50_rank.jpeg`）、滚动收纳/展开；横竖屏 3 连切仍受真机无旋转指令限制待人工。归档撞名事故：`…-20261222-1500.hap` 被 mv 覆盖，已 `git restore` 还原（`35947a41` 核对一致），第三十九轮包另存 `…-1500-r39.hap`；后续归档先查存在。Clean 0/0，HAP 16,893,633 B / `b9d8b189…` 已装真机。
- 第四十一轮（2026-12-22 15:25）：搜索/排行独立胶囊板块——搜索页拆大底壳层（去 headerScrim 壳+羽化渐变）为三独立玻璃板（搜索框本体/分类组/排序组，均 blur 档位+同源 scrim+cardBorder 发丝，排序组与「展开」间距 10vp）；排行页 11 胶囊 Scroll 变独立玻璃板 + 小光球跟随层（ballX/ballW 实测驱动 + haloRing 底垫/haloGlow 辉光 + 200ms 追帧，禁命中）。踩坑记录：Stack 内 `height('100%')` 父高循环测量曾把 GlassHeader 撑爆（改固定尺寸）；`Area` 用 `position` 非 offset；选中胶囊盖住光点改发光底垫成环。真机 15:18–15:23：搜索三板块渲染+排行光球辉光环确认（`r51_rank_chips2.png`/`r51_w.jpeg`），15:23 用户接管（QQ 切回）停手，光球平移/连点/旋转待补；归档改 `git show HEAD:` 导出防覆盖（`…-1523-r40.hap`）。Clean 0/0，HAP 16,905,446 B / `6e7fa5af…` 已装真机。
- 第四十二轮（2026-12-22 15:35，最终收口）：手绘清理——删 `Theme.haloRing/haloGlow` hex 色板；搜索焦点环改 `Theme.accent` 语义资源 + 层 opacity 0.3 收放；分类/排序胶囊手绘光环删除（官方 accent 胶囊选中）；排行光球改 `Theme.accent` opacity 0.18 光标垫 + cardBorder 发丝（无辉光 shadow）。排行光标可拖拽：光球置顶 `HitTestMode.Block`（SDK 无 Self）+ PanGesture(3) 跟手 clamp + 0.06s 速度预测吸附 200ms animateTo，R-18 门控回弹；`syncBallFor` 改 animateTo；刷新触发透明度脉冲 0.18→0.32→0.18。搜索分类/排序板 `flexShrink(0)` 防右侧挤压裁切。真机：拖拽日→月选中切换、连点 5 次、聚焦/失焦回收、刷新脉冲全部通过（`r52_*.png`）；Dock 快拖第 40 轮已过未动；旋转 3 连切无 hdc 指令待人工。官方降级声明：无官方分段指示器跟随组件（HdsTabs 仅整条 tab bar 且真机缺 pattern），光标垫为官方 token 最小组合。Clean 0/0，HAP 16,917,136 B / `33230c2f…`（旧包 `…-1530-r41.hap`）已装真机。
- 第四十三轮（2026-12-22 15:42，抓虫）：搜索退出残留——根因是四处条件分支+「取消」的单向 `OPACITY(+位移)` **出场过渡**被状态churn打断滞留半透（历史/清空叠热门标签、清空与展开同坐标、取消滑出被右缘裁成半截「消」）；修复仅 `SearchPage.ets`：5 处 transition 统一 `TransitionEffect.asymmetric(入场动画, TransitionEffect.IDENTITY)`（入场保留动效、出场瞬时移除）+「取消」`.flexShrink(0)`；未加行级 `clip(true)`（会剪掉焦点环辉光，IDENTITY 已等效消除截断，如实记录）。Clean 0/0，HAP sha256 `12a9d6d5…`（旧包 `…-1540-r42.hap`）；**未装真机**（前台浏览器+输入法，用户在用），横竖屏「点搜索框→退出→查历史与右侧按钮」复测待空闲。
- 第四十四轮（2026-12-22 15:55，官方 Dock 切换）：**删除手绘轨**——`DockGlassCustom.ets`/`DockSwitch.ets` 整文件删除，Index 删自绘 Side Rail（sideRail/railWrap/tabContent Builder、rail 手势与瞬态、visitedTabs、Icon/页面导入等约 300 行），`DockBlur.dockBlurFactor` 删除；**唯一轨道 = 官方 HdsTabs**：新增 `windowWidthVp` 驱动 `.barPosition(Start/End)+.vertical()`（d.ts:5511/:5501 实查），>=600vp 官方侧栏、底部底栏官方整体卸载；模糊三档继续透传 systemMaterialEffect/blurStrategy/barBackgroundBlurStyle。**官方降级待确认**：①LMR-AL00 缺 pattern → 标准整宽底栏（不再自绘悬浮顶回）；②无 lux→材质接口 → 设置「Dock 光感材质」开关对官方轨无效果（是否隐藏待确认）；③无官方滑块拖拽切 Tab → 点按 + 内容横滑替代。真机竖屏：四 Tab 切换/搜索聚焦退出/我的→设置单点→返回全部通过；横竖屏 3 连切与降级 bar 滚动收纳待人工（无 hdc 旋转）。Clean 0/0，HAP 16,820,667 B / `ef78db8e…`（旧包 `…-1550-r43.hap`）已装真机。
- 第四十五轮（2026-12-22 16:02，紧急回修）：用户拒绝第 44 轮降级白条（贴底/拉满/实色），要求恢复悬浮胶囊毛玻璃 Dock 并保持双轨隔离红线 → **选择性回退第 44 轮壳层删除**（`git checkout 2854987 --` 恢复 DockGlassCustom/DockSwitch/DockBlur/Index 四文件，DockHdsNative 保留官方侧栏属性为备用轨增强）；恢复轨材质 = 官方 `backgroundBlurStyle` 档位 + `dockScrimFor` 同色系 scrim token + `dockBorder` 发丝 + 语义滑块，无实色白底/手绘贴图。真机已验：悬浮胶囊恢复、滚动卡片在胶囊内隐约透出无白条（`r55_home.jpeg`/`r55_dockzone.png`）。第 39–43 轮成果不受影响。Clean 0/0，HAP 16,923,722 B（旧包 `…-1600-r44.hap`）已装真机。⚠️ 轨道决策史：44 轮官方-only → 45 轮按用户指令回退双轨（`USE_HDS_DOCK=false` 默认自绘悬浮轨）；后续若再切官方轨直接翻 `DockSwitch` 开关即可，勿再删轨。
- 第四十六轮（2026-12-22 16:08，Kimi 接手收口）：只读盘点确认②横竖屏互斥/③搜索 IDENTITY 出场/④排行光标拖拽均已达标，唯一手绘残留 = DockGlassCustom 折射高光 `linearGradient`（3 个硬编码 hex）→ 已删除，保留纯 `dockBorder` 发丝层；双 Dock 文件 0 硬编码 hex。真机竖屏全项验收通过：悬浮胶囊透出插画（`r56_dock.png`）、搜索聚焦→取消无残影/无半截「消」（`r56_search_top.png`）、排行拖拽+连点追帧（`r56_drag_chips.png`/`r56_taps_chips.png`）、Dock 快拖命中我的；旋转 3 连切待人工（无 hdc 旋转）。Clean 0/0，HAP 16,923,945 B / `30487c86…`（旧包 `…-1610-r45.hap`）已装真机。
- 第四十七轮（2026-12-22 16:25，官方组件化收口）：参考 GitCode「代码工坊」示例 `SegmentButtonComponent.ets`——搜索页分类/排序自绘胶囊换**官方 `SegmentButton`**（`@kit.ArkUI` advanced，`SegmentButtonOptions.capsule` + `@Link selectedIndexes` 双向 + `onItemClicked` 走构造参数【不能链式，编译实错】+ 全官方默认语义色 `ohos_id_color_emphasize`）；独立玻璃板块容器不变；宽度规则分类 `layoutWeight(1)`+`width('100%')`、排序板固定 216vp（SegmentButton 默认铺满、无约束塌缩——真机实证）；删自绘 `SortChip/SORTS` 与 `SEGMENT_*` 导入。真机：双组并排渲染/画师切换动画/排序联动全过（`r57b_seg.png`/`r57_final2_seg.png`/`r57b2_seg.png`）。API 26 `backgroundSystemMaterial` 字段已核对未启用（后续可选项）。Clean 0/0，HAP 16,921,669 B（旧包 `…-1615-r46.hap`）已装真机。
- 第四十八轮（2026-12-22 16:45，API 26 官方系统材质）：用户要求原生悬浮、拒绝手绘 → Dock 材质切官方 `uiMaterial.ImmersiveMaterial` + `.systemMaterial()`（系统接管背景/描边/阴影；`isImmersiveMaterialSupported()` 真机 true；模糊档→五档厚度 off→ULTRA_THIN/frosted→THICK/balanced→REGULAR；`interactive:true` + `lightEffect` 白色光感反射）；真机实证可读组合 = `materialColor + backgroundColor(dockScrim())` 双写；不支持设备回退 blur+scrim 旧链路；圆角真胶囊化（壳/模糊层/发丝层/滑块全 `Radius.capsule`）。真机：胶囊折射（`r59a_dock.png`）、拖拽吸附搜索（`r59b_drag.png`/`r59c_landed.png`）、滚动收纳（`r58e_dock.png`）。Clean 0 error / 14 warn（同类 API26-vs-compat23 官方提示，r58 起既有），HAP 16,927,684 B / `837e13ad…`（旧包 `…-1640-r47.hap`）已装真机。
- 第四十九轮（2026-12-22 17:29，算力档位排查 + HdsTabs 原生悬浮轨 + 搜索过渡优化）：真机 probe `immersive=false level=2(SMOOTH) state=0 type=2 hdsTypes=[101] osApi=260001` → uiMaterial 光感在本机为低算力 no-op，HDS IMMERSIVE 可用；`DockSwitch.USE_HDS_DOCK` 翻 true，`DockHdsNative.ets` 照抄官方样例（HdsTabs + BottomTabBarStyle 语义色单色符号 + barOverlap + barFloatingStyle{IMMERSIVE, ADAPTIVE/EXQUISITE, adaptToHandedness, barBottomMargin} + 横屏 vertical/Start 侧栏），`Index` 防双 Dock 门控；`SearchPage` 去掉入场 OPACITY 淡入改纯位移（治发白）+ 顶栏 padding 动画 + 建议改分组卡片；`EntryAbility` 加 materialProbe 日志。真机：HDS 悬浮折射/四 Tab 切换/滚动收放/编辑态与返回无发白/结果与详情转场/设置单点均过（r62a–r64c）。Clean 0 error / 14 warn（API26-vs-compat23 既有类），HAP 16,936,390 B / `09166e6e…`（旧包 `…-1726-r48.hap`）已装真机；横屏旋转待人工复测。
- 第五十轮（2026-12-22 17:52，专项微调：HDS Dock 瘦身 + 搜索二级过渡 + 我的页对齐官方列表）：`DockHdsNative` `.barHeight(58)`（实测胶囊 89→~59vp）+ `barFloatingStyle.barWidth{small 296/medium 360/large 420}`（426vp 竖屏实测宽 ~289vp，原 ~322vp）+ 4 槽 label 10vp Medium / padding 0 / verticalAlign Center（材质、语义色、双轨开关未动，横屏侧栏不传 floatingStyle）；`SearchPage` 新增 `SEARCH_TRANSITION_MS=200` 统一 7 处时长、结果入场去 OPACITY 改纯 translate、新增 `contentScroller` 在 setEditing / 退出结果 / 新搜索时复位滚动；`ProfilePage` 资料卡留白（头像 56、昵称 19、统计栏标签+数值分层）、行 16vp Medium + 图标 22 + 角标 minWidth22/lineHeight18 对齐、divider startMargin 50、新增 `stateStyles` 按压反馈（单点直达契约/showMineFavorites/计数绑定零改动）。真机 17:46–17:52 竖屏全过（r50a–r50p），Clean 0 error / 14 warn，HAP 16,940,518 B / `b9aac1c6…`（旧包 `…-1727-r49.hap`）已装真机；横屏旋转仍待人工复测。
- 第五十一轮（2026-12-22 18:45，「我的」+ 4 个二级页对齐官方 ArkUI + 横屏侧栏遮挡修复）：5 页硬编码数字字号全换 `$r('sys.float.ohos_id_text_size_*')`（Profile 页标题 headline6 / 昵称 headline9 / 统计 sub_title3 / 行 body1+body3 / 角标 caption；Settings 行 body1+body3、chips 未选中底 → bgElevated、linkRow/版本行 stateStyles；History 行 body1 Medium + 箭头 + stateStyles + 空态卡片；Downloads 逐条胶囊→List/ListItemGroup 分组卡片 + divider；Favorites asRoute 去 GlassHeader 改原生文档流注记行）；`DockHdsNative` `.barOverlap(!isLandscape())` 修横屏 >=600vp 侧栏叠内容左溢（barWidth 覆写竖屏胶囊宽度已回退）。真机：竖屏全过（r65e/r65f/r67a/r67b/r67c/r68a），横屏 4 页零裁切（r66c–r66f，r66 包）、横→竖 Dock 恢复（r66g）；Clean 0 error / 13 warn，最终 HAP 16,952,852 B / `33dbdbb3…`（旧包 `…-1820-r50.hap`、r51 `…-1820-r51.hap`）已装真机；r67 包横屏默认侧栏宽复测 + 横竖互切剩余 2 次待人工。
- 第五十二轮（2026-12-22 19:20，小收尾）：`DockHdsNative` 竖屏 `barWidth` 296→360 / 360→384（左右外边距 ~65→~33vp，4 槽 ≈90vp 等分；`barHeight(58)` 不变）；横屏实测官方 HdsTabs `barFloatingStyle` 纵向不出胶囊（r70a 透明列 / r71a 矩形带）→ 改 `Stack` + `sideCapsuleBackdrop()`：68×216vp 官方 `backgroundBlurStyle` 胶囊背板（语义底 component_normal + 0.5vp 发丝 separator，居中于 96vp 纵向栏、上下 ~104vp 边距），图标/标签/原生选中态仍由 HdsTabs 纵向栏渲染，`barBackgroundBlurStyle(NONE)` + `barOverlap(!landscape)` 内容避让零裁切（r70a 实测 96vp、内容左缘 118vp）；`EntryAbility.trackLandscapeIndicator()` 用 `setSpecificSystemBarEnabled('navigationIndicator', !landscape)` 隐藏横屏系统手势条（最底缘浅色残条真身）；`SettingsPage.switchRow` `Row({space:10})` + 副标题 `textMuted→textSecondary` + `maxLines(2)` ellipsis、`linkRow` 副标题同改、星标入口副标题精简。Clean 0 error / 14 warn，最终 HAP 16,965,027 B（旧 r67 包回存 `…-20261222-1845-r51.hap`）已装真机；**19:05 起设备锁屏（10106102），最终包横屏胶囊/手势条/竖屏 360 档尚未真机目视复验**（r70a/r71a 中间证据已存档），待人工解锁复测。
- 对外 debug 包命名（2026-12-22）：最终 HAP 另存 `artifacts/Pexiov-1.6.119-debug-1222-harmony-arm64-debug-signed.hap`（同 sha256 `CD6728E4…`，README 引用的原名保留）；tag `ohos-v1.6.119-debug-1222`。
- 第五十三轮（2026-12-22，README 截图更新）：新增 9 张 ArkUI 原生重构后真机截图 `docs/assets/ohos/arkui_*.jpg`（7 竖屏 + 2 横屏胶囊侧栏），`README.md` 截图章节置顶「ArkUI 原生重构后界面」小节、旧图标注「早期迭代」，特性补记整体 UI 重构与悬浮胶囊形态。无代码 / HAP 改动。
- 第五十四轮（2026-12-22，GitHub Pages 落地页）：新增 `docs/index.html` 单页站点（特性 / 截图 / 下载引导 + 胶囊 Dock 导航）、`docs/.nojekyll`、`docs/assets/site/icon-512.png`；新建 Release `ohos-v1.6.119-debug-1222`（含 debug-1222 HAP）；Pages 源 = `main` 的 `/docs`，站点 https://trusts3596-create.github.io/Pexiov-ohos/ ，仓库 Homepage 指向它。无代码 / HAP 改动。
- 第五十五轮（2026-12-22，Release 说明规范化）：`gh release edit` 重写 `ohos-v1.6.119-debug-1222` 正文（安装包 + SHA-256 表、更新内容三节、已知问题、校验与文档），标题加注「ArkUI 原生重构」；未改资产与 tag，无代码 / HAP 改动。
- 第五十六轮（2026-12-26）：README 下载入口切到 `ohos-v1.6.119-debug-1222`（`12986ce`）。
- 第五十七轮（2026-12-26）：工作区既有改动汇总提交（`387f2ce`）——仅竖屏（orientation portrait）、移除 HiddenPlayerPage/Controller（AVPlayer）、I18n（355 词条×3 语种）、Prefill.ets、AdaptiveHand.ets + DETECT_GESTURE；文档同步 `03adfe6`、debug-1226 HAP 归档 `8e99369`。**横屏/侧栏与播放器相关验收项不再适用**。
- 第五十八轮（2026-12-26，审查 + 底层下沉，`4c35c3f`）：活动代码无横屏分支、3 处 Side Rail 注释改「已弃用」；`shared/translation/Prefill.kt` 新增 Kotlin 底层 `PrefillGuard`/`Prefill`/`TranslationBatch`（翻译批处理预留），JVM 单测 4/4 通过；**FFI 暴露未完成**：akinterop 1.2.0 KSP 生成源集在清 bridge build 目录后无法进入编译（原始桥接同样复现），`libkn.so` 保持 12-22 版；ArkTS 侧仍用同口径 `Prefill.ets`。鸿蒙 debug 构建通过。
- 第五十九轮（2026-12-26，收口）：新增 `harmony/entry/src/main/ets/infra/{extensions,theme,i18n,media-net}` 四库 + `FeatureSlots.ets`（FILL 模板）；「我的」右上角三态主题开关为唯一主题入口（Profile `themeMode`/`themeA11y`/`themeToast`，AppState 默认 `system`），Settings 移除 Theme 并改「显示」段；词条治理删 7 孤儿加 6 新（各 354 条）；`Index` 握持改走 `GripCapabilityGuard`；隐藏媒体占位文案去播放器字样；`hvigorw assembleHap` 通过并模拟器实测三态切换/设置页正常（`r59_*.jpeg`）。`shared/` FFI 未动。
- 交接原因：阶段性交付 + 用户切换 Agent；任务仍很大，需后续 Agent 继续
- 第六十轮（2026-12-27）：MediaNetClient→ImageLoader 最小接线（wireMediaNet 适配器 + loadWithKey 直通，不改写 CDN 路径；ImageLoader 保留 PixelMap/pin/状态）；GlassBackground/Index/Navigation 背景改 bgPage 统一状态栏安全区底色，header/dock scrim 深色对齐 Profile 卡片表面族（#A6202224 / 202224）；Kotlin Prefill/TranslationBatch 的 FFI 暴露与 KSP 源集修复按要求暂缓（libkn.so 保持 12-22）；hvigor debug 构建通过，模拟器四页浅/深色实测（r60_*.jpeg）。
- 第六十一轮（2026-12-27）：删 Hidden media 全链路（HAR 目录/模块/依赖/ROUTE_HIDDEN/Profile 入口/Settings 区块与 7 连击解锁/19×3 hidden 词条 → 335 key）；状态栏无缝修复（windowBgColor→background_secondary、ThemeModeController.setApplier + IndexSystemBarApplier 同帧刷系统栏、headerScrim/headerFade=bgPage RGB、浅色 GlassHeader 去 COMPONENT_REGULAR 白调）；详见 docs/harmony-ohos-closeout.md。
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

### 正在开发 / 部分实现（编译通过，部分已上机验证）
- 已在模拟器验证：登录（WebView PKCE + token 换取 + Asset Store 持久化）、推荐（登录后）、排行（日排行）、搜索（登录态热门搜索 + 历史 + 筛选面板显示）、详情（web 详情 + 相关推荐）、封面图片（Referer + ImageKit）、收藏编辑弹窗打开读取、本地星标切换、设置页渲染
- 仅编译通过 / 未上机验证：看图页（多图/缩放/下载本页）、画师主页、小说搜索与阅读、下载队列（含新接入的原图候选回退与相册导出）、设置页屏蔽管理解除列表、隐藏媒体（7 连击解锁 + AVPlayer 播放器）、画师搜索（已补 Authorization）、搜索门槛筛选结果与自动翻页、收藏编辑保存/删除与写后校验

### 2026-12-21 第四轮已完成（详情见 `docs/migration-status.md` 第 3 节）
- 修复：`PixivUrls.ranking/r18Ranking` 空白日期导致 `&date=`（排行 HTTP 404）；`USER_AGENT_WEB` 改为上游桌面 Chrome UA（否则 ranking.php 返回 HTML）；`parseRankingWeb` 的 `bookmark_count` 缺失时回退 `rating_count`；`searchUsers` 补 access token（`PixivRequests.searchUsers(query, accessToken)` / `PexiovCore.searchUsersRequest(query, accessToken)` / `Bridge.ets` / `PixivService.searchUsers`）
- 新功能：`Http.fetchBytesWithStatus` + `DownloadManager` 原图 jpg→png→gif 候选回退（仅 403/404 换候选）；`DetailPage`「收藏设置」弹窗（公开/私密、标签增删、删除账号收藏、写后校验；已选标签只取 `is_registered`）；`SettingsPage` 屏蔽管理列表（`AppState.removeMute`）；`SearchPage` 门槛筛选面板 + `PixivService.searchFiltered`（`AppState.minBookmarks/minViews/filterIllustsWithRules/updateSearchFilters`）；搜索页热门标签墙（`TagWallService.ets` + `PixivService.tagCover`，trending-tags + `TagSeeds` 合并、封面=标签搜索首图、10 分钟缓存、空封面延迟补齐、点击追加 `#标签` 搜索）；小说阅读页「导出TXT」（系统 `DocumentViewPicker`，`pixiv_novel_{id}.txt`）。后两项（标签墙/导出TXT）构建成功但尚未上机验证

### 2026-12-21 第五轮已完成（导航返回 + 原生搜索 + 深浅主题，详见 `docs/navigation-and-search-rework.md`）
- `common/NavManager.ets`（新增）：浮层栈、页面返回拦截器（按 scope）、键盘状态、`routeIdentity`。
- `pages/Index.ets`（重写）：`onBackPress` 返回优先级（浮层 → 键盘 → 二级页/隐藏媒体内部页 → 搜索编辑/结果 → Tab 历史 → 交给系统）；路由栈用 `ForEach`+`Visibility` 保活（仅栈顶可见）；Tab 懒加载保活 + Tab 历史；`open` 按身份去重；`KeyboardAvoidMode.RESIZE` + `avoidAreaChange(TYPE_KEYBOARD)` 监听；主题切换经 `AppStorage('themeTick')` + `ForEach` 重建整棵 UI；Dock 仅点击、无横向手势。
- `pages/SearchPage.ets`：改用原生 `Search` 组件（`$$this.query` 双向、searchIcon/cancelButton/searchButton、`onEditChange/onSubmit/onChange`）；编辑态「取消」按钮、实时建议（历史+标签墙）、清除、提交收起键盘、三处 `TransitionEffect` 动画、`tab:search` 拦截器；筛选面板只在有结果时显示。
- 主题：`Glass.ets` `Theme` 改为深浅双色 getter（新增 `dock/dockActive/scrim/panel/placeholder/readerBg`）；`AppState.applyTheme/setTheme/themeLabel/refreshSystemTheme`；设置页主题行循环 深色→浅色→跟随系统；`EntryAbility.onConfigurationUpdate` 跟随系统刷新；`NovelReaderPage`/`DetailPage` 硬编码色改 token。
- `DetailPage` 收藏浮层注册 `NavManager.registerOverlay`；`RecommendPage/FavoritesPage/ProfilePage` 通过 `@Prop @Watch('onActiveTick') activeTick` 在重新可见时刷新；隐藏媒体 `HiddenMediaHome` 新增 `onBackHandler` 回调（内部子页 → 首页）。
- 验收与截图见 `docs/navigation-and-search-rework.md` 第 5 节与 `artifacts/screenshots/`（01–18）；未覆盖：小说阅读页返回/画师内容（测试末段 pixiv HTTP 429 限流）、登录页返回（已登录状态无入口）、真机返回手势（模拟器注入滑动不被系统识别，返回键已验证同一 `onBackPress` 链）。
- HAP：新签名包 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,450,774 B，sha256 `3bb0ad6e…`，已安装到模拟器）；旧包保留为 `…-signed-prev.hap` / `…-unsigned-prev.hap`（21:18 构建，sha256 `09e40ba7…` / `62ea061f…`）。

### 2026-12-21 第六轮已完成（搜索页专项优化 + 图标体系上游化，详见 `docs/search-page-optimization.md`、`docs/icon-sources.md`）
- 搜索页：`SearchPage.ets` 重写编辑态（优先历史：单条 × / 清空；建议按 作品/画师/小说 分类对应；`PixivService.tagInfo` 真实相关标签防抖+缓存+静默失败；无数据不伪造）；紧凑标签墙（4 张 74vp，展开↔收起 8 张，`TagWallService` 上限 18→8）；`Scroll.align(Alignment.Top)` 修复内容居中；原生 Search 高 44 / 聚焦边框动画 / 搜索中状态 / 取消胶囊按压反馈。
- Dock 联动：`Index` 新增 `searchEditing`（SearchPage `onEditingChange` 回调）与 `keyboardShown`（`avoidAreaChange TYPE_KEYBOARD`）；Dock 渲染条件 `!searchEditing && !keyboardShown`，过渡动画隐藏/恢复；键盘避让沿用 `KeyboardAvoidMode.RESIZE`。
- 图标体系：`components/Icon.ets`（`Icon/IconButton/BackAction` + `ICON_*` 常量 + `upstreamIconSource`）、`resources/rawfile/icons/` 17 个 SVG（来自 NexioUI@0.1.11 `Regular` 变体转换，`tools/convert-nexioui-icons.js`）、隐藏媒体 `components/HdIcon.ets` + 4 个同源 SVG；已替换 Dock、返回、收藏/已收藏、收藏数、下载/下载本页/导出TXT、设置/隐藏媒体/下载队列入口、刷新、筛选、展开收起、历史删除、标签移除、动图播放角标等；桌面图标保持 HarmonyOS 模板（见 icon-sources §5）。
- 实测：`artifacts/screenshots/19…32_*`（优化后搜索各状态 + 新图标渲染：Dock/搜索页/我的/排行）；验收 1–10 全部通过，真实标签联想待有词条标签复测（`miku` 无词条/受限流时显示直接搜索项）。
- HAP：新包 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,596,718 B，sha256 `2eb64ae1…`，已安装模拟器）；旧包存为 `…-signed-20261221-2145.hap`（16,450,774 B，`3bb0ad6e…`）、`…-signed-20261221-2118.hap`（16,374,210 B，`09e40ba7…`）及对应 unsigned。

### 2026-12-21 第七轮已完成（圆角统一 + 底部黑边修复 + 原生能力审计，详见 `docs/radius-and-window-fix.md`、`NATIVE_CAPABILITY_AUDIT.md`、`CHANGELOG_AGENT.md`）
- 圆角：`common/Radius.ets`（capsule/large/medium/small/circle/badge）+ hidden-media `HiddenRadius`；63 处 `borderRadius` 全部改用 Token（Dock 外框/选中项胶囊、Search 胶囊、分类/筛选 chips 胶囊、卡片/列表行 16、弹窗 24、角标 8、头像/圆形按钮 circle）。
- 窗口：`EntryAbility.onWindowStageCreate` `setWindowLayoutFullScreen(true)`；`GlassBackground` `.expandSafeArea([SYSTEM],[TOP,BOTTOM])`；`Index` 新增 `topInset/bottomInset`（`getWindowAvoidArea(TYPE_SYSTEM)` top/bottom、`TYPE_NAVIGATION_INDICATOR` bottom，`avoidAreaChange` 实时更新，仅对内容容器统一 padding；`applySystemBarStyle()` 按主题设置系统栏前景色/透明背景 + 窗口背景色，`@StorageProp('themeTick') @Watch('onThemeTick')` 触发）。模拟器实测：推荐/排行页黑带消失、渐变延伸至手势条下、Dock 与手势条间距正常；`bb_fix2_search_kb` 因用户占用模拟器未采到本轮键盘弹出截图（待复核）。
- 审计结论：当前 SDK（HarmonyOS 26.0.1 / API 26）无 `@kit.UIDesignKit`、无 HdsNavigation/HdsTabs/hdsMaterial、无 `@kit.ShareKit`/systemShare；ArkUI 原生能力已用（Search/Scroll/ImageKit/AVPlayer/ArkWeb/AssetStore/IMEKit/TransitionEffect/expandSafeArea/Refresh 可用未接）；PhotoViewPicker、pasteboard 可用未接；完整表见 `NATIVE_CAPABILITY_AUDIT.md` 并严格区分已实现/已编译/模拟器验证/真机验证。
- HAP：新包 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,608,840 B，sha256 `84f30897…`，已安装模拟器）；旧包保留为 `…-signed-20261221-2159.hap`（第六轮 `2eb64ae1…`）、`…-2145.hap`（第五轮 `3bb0ad6e…`）、`…-2118.hap`（第四轮 `09e40ba7…`）及对应 unsigned。

### 2026-12-21 第八轮已完成（纯血 HarmonyOS NEXT 风格重构，详见 `docs/harmonyos-next-style-refactor.md`）
- 色板/圆角：见文档 §1/§2；`Theme.glassBorder` 设为透明即全局停用旧 1px 描边，卡片处已移除 border 语句；`Radius` = large 24 / group 20 / medium 16 / small 12 / capsule 999 / circle 999。
- 页面：`ProfilePage`、`SettingsPage` 重写为 Grouped List；`SearchPage` 净化（大标题 30fp、Search 44/胶囊/`#1A1A1D` 无边框、分类 chip 无边框选中 `#0A59F7`、标签卡 16vp + `#99000000` 蒙层）；`Index` 路由改 `Navigation(navStack)+NavDestination`（设置页系统标题栏/圆形返回按钮），Dock 毛玻璃 + 可拖动 `#0A59F7` 滑块（`curves.springMotion`）+ 震动；`EntryAbility` 写 `AppStorage('bottomIndicatorHeight')` + `avoidAreaChange`；一级列表 `contentEndOffset 80+indicator`、二级 `indicator+24` + `EdgeEffect.Spring`。
- 模拟器已验证截图：`37_ohos_ranking_dock_glass.jpeg`（排行/Dock/黑底/蓝强调）、`38_ohos_profile_grouped_list.jpeg`（我的 Grouped List）；日志确认 Dock 拖动连续震动、NavDestination 已创建、无 JS 错误。**待复核**：设置页标题栏/返回按钮与返回栈交互、滑块弹簧逐帧、浅色模式、键盘态（用户同时占用模拟器未补拍）。
- HAP：新包 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,684,955 B，sha256 `490cc6fa…`，已安装模拟器）；上一轮保留为 `…-signed-20261221-2205.hap`（`84f30897…`）。

### 2026-12-21 第九轮已完成（纯官方原生化收敛，详见 docs/official-native-convergence.md）
- 官方资源清单（SDK sysResource.js 实查）：sys.color（background/card_bg/component_normal/list_separator/emphasize/text_primary·secondary·tertiary/text_primary_contrary/warning/connected/alert）、sys.float.corner_radius_level12/10/8/6/4、sys.symbol（house/ranking/magnifyingglass/heart/person/gearshape/download/eye_slash/slider_horizontal_2/arrow_clockwise/xmark/chevron_*/play_fill 及 _fill）。
- 代码：Radius/Theme 改资源 getter；AppState.applyTheme 同步 applicationContext.setColorMode；Icon.ets/HdIcon.ets 改 SymbolGlyph；Index destinationBuilder 全量 NavDestination 标题栏（titleFor）；Detail/Viewer/Actor/NovelReader/Downloads/Login/HiddenMediaHome 去掉手写返回头部；NovelReader aboutToDisappear 保存进度；vibrator 改 preset(ohos.vibrator.preset.impact)；EntryAbility onConfigurationUpdate 同步系统栏反色；删除 rawfile SVG 图标与 BackAction。
- 模拟器实测：39_official_symbols_dock.jpeg（系统符号 Dock）、40_official_profile.jpeg、41_official_settings_nav_bar.jpeg（NavDestination 系统标题栏/圆形毛玻璃返回按钮）、42_official_search.jpeg；系统返回键从设置页正确弹回上一页。
- HAP：artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap（16,653,462 B，sha256 08020281…）；上一版保留 …-signed-20261221-2216.hap（490cc6fa…）。

### 2026-12-21 第十轮已完成（最终收尾：官方资源复核 + Dock 滑块修复 + 上游图标 + Release 打包，详见 `docs/final-wrapup.md`）
- 官方资源复核：`sys.color.*` 12 个、`sys.float.corner_radius_level*` 5 个、`sys.symbol.*` 20 个全部为 SDK API 26 实存名称；自定义 `color.json` 仅保留 `start_window_background`（base `#80E3E0` / dark `#000000`）；保留硬编码仅图片遮罩/角标/玻璃高光半透明色、系统栏与窗口背景字符串、封面动图 `#E6FFFFFF` 图标。
- Dock 修复：`Index.dockBar` 内层 Stack 挂 `onAreaChange`，格宽 `(width - 8)/5`，滑块 `translate(x+2, 4)`、高 52、宽 `格宽-4`；`clampDockX/nearestTabForX` 约束拖动与吸附；Tab 列完整居中；底部避让不叠加。
- 启动崩溃修复：`AppState.applyResourceColorMode` 用 `appliedColorMode` 去重并在 `setColorMode` 前记录，阻断「跟随系统」主题下 `EntryAbility.onConfigurationUpdate → refreshSystemTheme → applyTheme` 无限递归（`RangeError: Stack overflow!`）。
- 图标：临时 fetch `upstream`（`f3e426d`，随后移除 remote）确认上游无 HarmonyOS 工程；按上游 `ic_launcher_background.xml`/`ic_launcher_foreground.xml` 生成 `AppScope`/`entry` 的 `background.png`/`foreground.png`（1024×1024）与 `startIcon.png`（144×144）；`layered_image.json` 与 `app.json5`/`module.json5` 引用未变；`start_window_background` 改 `#80E3E0`。模拟器 `install -r` 后桌面图标已刷新；若仍为旧图标需卸载重装（会清数据）或清启动器缓存/重启。
- 零告警：新增 `common/Toast.ets` 与 HAR `components/HdUi.ets`（safeToast/safeAlert/safeActionSheet，迁移 58 处弃用 API）；`getContext(this)`→`getUIContext().getHostContext()`；`Prefs/AuthService/HiddenMediaStore/MediaSourceRegistry/HiddenPlayerController` 包裹 try/catch；media/crypto syscap 加 `canIUse` + `// @SuppressWarnings syscap`；`DownloadManager.exportToAlbum` 的受限权限 `WRITE_IMAGEVIDEO` 用 `// @SuppressWarnings permission`（不申请 ACL 权限，失败回退沙箱）；`entry/src/main/cpp/CMakeLists.txt` 加 `-Wno-unused-command-line-argument` 消除 SDK 工具链 clang 告警。
- 构建产物：
  - Clean：`hvigorw.bat clean --no-daemon` → 0 warning / 0 error；Debug 全量 `assembleHap -p buildMode=debug` → **0 error / 0 warning**，`artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,569,455 B，sha256 `b41921b917f33f5ff9b9fe196dc59fda83fe31e87a2e25c29156a620624c21d5`）。
  - Release：`assembleHap -p buildMode=release` → `BUILD SUCCESSFUL` + `SignHap`，仅 1 条 hvigor 提示「未开启混淆」（`entry/build-profile.json5` release `obfuscation.enable=false` 有意保留）；`artifacts/Pexiov-1.6.119-harmony-arm64-release-signed.hap`（8,170,195 B，sha256 `7668d3344618fcd1a953c6153e570bbaeb9116d68bac112b18257a95e76eeec9`）；Release 未安装验证。
  - 旧包保留：`…-debug-signed-20261221-2243.hap`、`…-release-signed-20261221-2242.hap` 及更早时间戳包。
- 模拟器验证（Pura 90 `7FE0226305002039`，最终 Debug 包）：启动无崩溃；推荐/排行/搜索/星标/我的 5 个 Tab 滑块均对齐且内容正确（`round10_tab1..5_*.jpeg`、`round10_final_home.jpeg`）；Dock 拖动吸附到排行（`round10_dock_swipe.jpeg`）；设置页 NavDestination + Grouped List（`round10_settings.jpeg`）；桌面图标青底白 P（`round10_dock_home.jpeg` 首版）。
- 未完成：设置页主题循环点击复测（共享模拟器被 QQ/人工操作打断）；Release 包上机；真机验证。Dock 拖动起点非当前 Tab 时 `dragStartX` 仍取当前 Tab 格坐标（已知行为）。

### 尚未开始（详见 docs/migration-status.md）
- 🟡/⬜ 项：热门标签墙封面补齐与 UI、在线标签联想、页面切换动画、连续竖读漫画、动图 ugoira 逐帧播放、关注列表/分组、通知/画师新作提醒、小说导出 TXT、AI 批量翻译/漫画气泡回填/翻译缓存、主题/壁纸取色/模糊顶栏、图片缓存管理、检查更新、多语言 I18n、首次引导、后台下载/断点续传、ECH、系统分享/链接接管、x86_64 模拟器产物

### 最近一次成功编译 / 测试状态（2026-12-21，本机）
- KMP OHOS 链接：`cd shared; JAVA_HOME=jdk-21; .\gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64 --no-daemon --console=plain` → `BUILD SUCCESSFUL`；产出 `harmony/entry/libs/arm64-v8a/libkn.so`（12.95 MB）与 `harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts`
- 单测：`.\gradlew.bat :core:jvmTest :pixiv-api:jvmTest --no-daemon --console=plain` → `BUILD SUCCESSFUL`，11/11 通过（`pixiv-api` 0.127s）
- 鸿蒙 HAP：`cd harmony; ohpm install --all` 成功；`hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon` → `BUILD SUCCESSFUL`；产出 `harmony/entry/build/default/outputs/default/entry-default-unsigned.hap`（15.3 MB；含 `libs/arm64-v8a/libentry.so`、`libs/arm64-v8a/libkn.so`、`libc++_shared.so`、`ets/modules.abc`）
- **2026-12-21 20:54（第三轮，最新）**：
  - 签名构建：`hvigorw assembleHap ...` → `BUILD SUCCESSFUL`，`SignHap` 正常执行，产出 `harmony/entry/build/default/outputs/default/entry-default-signed.hap`（16,234,523 字节 / 15.48 MB，sha256 `0F73139BDC575F038EEBD98BA6DDFBE4353D0466FA84F408829EA8DA8B8599AC`），已复制到 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`；`artifacts/Pexiov-1.6.119-harmony-arm64-debug-unsigned.hap` 同步更新（16,038,719 字节）。
  - 签名的来源：DevEco 26 Project Structure → 签名配置 中「自动生成签名文件」（团队：余航，包名 `com.nexio.pixiv.harmony`），DevEco 生成签名材料并写入 **`harmony/.sign/sign-config.json5`**（含加密后的 keyPassword/storePassword，**已被 `harmony/.gitignore` 忽略，禁止提交/外泄**）；`build-profile.json5` 的 `signingConfigs` 保持 `[]`，hvigor 会自动读取 `.sign/sign-config.json5` 完成签名（本轮已实测）。
  - 模拟器：`Pura 90`（HarmonyOS 6.1.1 `phone_all_x86`，API 26，序列号 `7FE0226305002039`，机型 LMR-AL00）在线运行中；`hdc install -r entry-default-signed.hap` → `install bundle successfully.`；`aa start -a EntryAbility -b com.nexio.pixiv.harmony` → `start ability successfully.`；进程存在（`pidof com.nexio.pixiv.harmony` 有值），`snapshot_display` 截图确认首页渲染正常（深色主题「推荐」页 + 未登录提示卡「登录后可查看个性化推荐…去登录」+ 底部 5 Tab：推荐/排行/搜索/星标/我的）。
  - **2026-12-21 21:15（第四轮，最新）**：
    - 模拟器内需开启 FlClash VPN（`com.follow.clash`，`vpn-tun` 接口存在），否则 `www.pixiv.net` DNS 被污染、请求超时。上机实测通过：ArkWeb 登录（真实账号 `Yun_mua` / UID 85328589；用户手动完成安全设置确认）/ 推荐 / 排行 / 搜索 / 详情 / 图片；重装 HAP 后登录仍保持（Asset Store 持久化）。
    - 修复：排行 404（空白日期）、排行 HTML→JSON（桌面 UA）、排行收藏数 0（`rating_count` 回退）、画师搜索缺鉴权；新增功能见 B 节。
    - 签名 HAP：`harmony/entry/build/default/outputs/default/entry-default-signed.hap`（16,374,210 字节，sha256 `09e40ba729db605ccaef5f45210757cd0bc46d92cd7cecd73cbefeeeef946075`，含标签墙/导出TXT；21:15 版为 16,327,766 字节 / `2e734a85…`），已复制到 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap` 并安装到模拟器（安装后未强制拉起，当时用户在用模拟器）。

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

0. **（2026-12-21 21:15，第四轮，最新状态）上机验证推进到核心浏览链路**：
   - **模拟器网络**：必须在模拟器内开启 FlClash VPN（进程 `com.follow.clash` / `com.follow.clash:vpn`，`ifconfig` 可见 `vpn-tun`）；未开 VPN 时 `www.pixiv.net` 被解析到 Facebook IP（污染），请求超时（NETSTACK `CURLcode result 28`）。宿主机也连不上 pixiv（DNS 同样被污染；FlClashCore 进程在但宿主 curl 仍超时），所以一切真实验证都在模拟器里做。
   - **上机实测通过**：ArkWeb 登录 PKCE 全链路（回调 `pixiv://` 截获 → `tokenExchangeRequest` → `parseResponse('token')` → Asset Store 持久化；重装 HAP 后仍保持登录，账号 `Yun_mua` / UID 85328589）；推荐 Tab（登录后个性化推荐 + 封面/收藏数）；排行 Tab（日排行封面/标题/画师/收藏数）；搜索 Tab（登录态热门搜索 popular-preview、搜索历史、筛选面板显示与门槛选择）；详情页（web 详情、封面、标签、相关推荐）；「收藏设置」弹窗打开并读取 `bookmark_detail`；「收藏」按钮本地星标切换；设置页渲染（内容过滤/外观/下载/AI/关于）。
   - **本轮修复（均有单测或日志证据）**：
     - 排行 HTTP 404：`PixivService.ranking` 传 `date=""`，`PixivUrls.ranking` 用 `date != null` 拼出 `&date=` → 改为 `!date.isNullOrBlank()`（`ranking` 与 `r18Ranking`）。
     - 排行 200 但返回 HTML：`ranking.php?format=json` 只对桌面 UA 返回 JSON → `PixivUrls.USER_AGENT_WEB` 改为上游 `UserAgents.DESKTOP`（Chrome/120 Windows）。
     - 排行收藏数恒 0：2026 版 ranking JSON 已无 `bookmark_count`，只有 `rating_count` → `PixivParsers.parseRankingWeb` 回退 `rating_count`。
     - 画师搜索无鉴权：`PixivRequests.searchUsers(query, accessToken)` app-api 带 Bearer；`PexiovCore.searchUsersRequest(query, accessToken)`；未登录时 ArkTS 提示「画师搜索需要先登录」。
   - **新增功能**：`Http.fetchBytesWithStatus` + `DownloadManager` 原图 jpg→png→gif 候选回退（仅 403/404 换候选）；`DetailPage`「收藏设置」弹窗（公开/私密、`is_registered` 语义的已选标签 + 建议标签、保存写后校验、二次确认删除；收藏按钮不覆盖已有账号收藏、取消本地星标不删公开收藏）；`SettingsPage` 屏蔽管理解除列表（`AppState.removeMute`）；`SearchPage` 筛选面板（收藏 8 档 / 浏览 4 档，持久化 `search.minBookmarks/minViews`）+ `PixivService.searchFiltered`（混合关键词+#标签逐条过滤、最多 10 页预算、游标/页码策略同上游）。
   - **未验证**：见 E 节第 2 步。

1. **模拟器被用户共用**：用户会在模拟器上自己测试/用 QQ/浏览器；自动化点按前先 `snapshot_display` 确认当前是 Pexiov 前台，若不是先不要盲点（`aa start -a EntryAbility -b com.nexio.pixiv.harmony` 可重新拉起）。`hdc install -r` 会杀掉应用进程（数据保留），用户在用模拟器时尽量安装后不自动拉起。
2. **`.sign/sign-config.json5` 是签名关键**：不能删除、不能提交；若误删需按上文在 DevEco 重新生成。
3. **KMP 首次下载 LLVM 卡住（已绕过）**：官方下载器在 `cache-redirector.jetbrains.com` → `maven.eazytec-cloud.com` 回退时长时间 0 字节；已用 curl 分段下载并手动解压到 `.konan` + 追加 `.extracted`。**不要重复尝试**直接等待官方下载器重新下载（除非清空缓存重来）。
4. **`C:\Program Files\Java\jdk-17.0.19+10` 无 `java.exe`**：不要把它设为 `JAVA_HOME`；使用 Adoptium JDK 21。
5. **Gradle CLI 需显式环境**：`JAVA_HOME` 指向 JDK 21；hvigor 需把 `D:\ai\DevEco Studio\tools\node` 与 `...\tools\hvigor\bin` 加入 PATH，并设 `DEVECO_SDK_HOME=D:\ai\DevEco Studio\sdk`。hvigor 的 `cmd /c` 类命令在本 Agent shell 中被安全策略拦截（与构建无关）。
6. **akinterop 仅 arm64**：KSP 只配置 `ohosArm64`；`harmony/entry/build-profile.json5` 的 `abiFilters` 仅 `arm64-v8a`。若需模拟器 x86_64，需先确认 akinterop 对 `ohosX64` 的 KSP/注册支持，不要直接加 abiFilters。
7. **潜在运行时风险（部分已验证，其余仍未验证）**：
   - ~~`PexiovCore` 构造失败/FFI 未注册~~：已验证可用（登录、推荐、排行、搜索、详情、设置均通过 FFI 调用 `PexiovCore`）。注意 FFI 中 Kotlin 可空 `String?` 参数从 ArkTS 传 `''` 时是**非 null 空串**，Kotlin 侧必须用 `isNullOrBlank()` 判断（排行 404 即此坑）。
   - ~~`SecureStore`~~：Asset Store 读写已验证（重装后 token 仍可读出）；别名冲突/不支持设备的回退仍未验证。
   - ~~ArkWeb 回调截获~~：已验证 `pixiv://` 回调可截获并成功换 token；登录页在回调后会立即 `onBack()` 返回上一页。
   - `HiddenPlayerController.attachSubtitle` 使用 `typeof this.player.addSubtitleFromFd === 'function'` 运行期检测；未在播放页提供字幕选择入口。
   - `DownloadManager.exportToAlbum` 的 `photoAccessHelper.createAsset` 编译告警提示可能需要 `ohos.permission.WRITE_IMAGEVIDEO`（当前未声明），失败会回退为「已存沙箱，未能写入相册」。
   - `HiddenMediaHome` 里 `itemRow` 是 @Builder，事件冒泡可能与行点击冲突，界面行为未验证。
   - `ranking.php` 网页 JSON 新格式（2026）字段已变（`bookmark_count` 消失、`rating_count` 保留、`illust_content_type.sexual` 等）；`parseRankingWeb` 已兼容 `rating_count`，如后续再变以模拟器日志为准。
8. **测试范围**：`repository/translation/download` 无测试；`ohosArm64` 原生测试未运行；ArkTS 无自动化 UI 测试；JVM 单测 13 例覆盖 `core`/`pixiv-api` 纯逻辑。
9. **敏感信息**：仓库内无 Token/Cookie/API Key/签名文件；`AuthService` 的 `HASH_SALT` 为上游公开常量；`PixivAuth` 的 `CLIENT_ID/CLIENT_SECRET` 为上游公开 Android 客户端凭据（与上游源码一致）。

## E. 当前任务状态

- 当前正在处理：无进行中的半成品代码；工作区在本轮提交后干净。
- 已完成到哪一步：Phase 1/2、Phase 3/5 编译通过；**签名 HAP 已产出并装在模拟器；登录/推荐/排行/搜索/详情/图片/收藏编辑弹窗打开/设置页 已在模拟器实测通过**（第四轮）；**导航返回统一、原生 Search 搜索栏、深浅主题 已实现并实测**（第五轮，见 `docs/navigation-and-search-rework.md`）。
- 下一步应该做什么（按优先级）：
  1. **补测第五轮未覆盖项**：pixiv 429 限流恢复后复测 小说搜索→阅读页→返回、画师主页→返回（截图为证）；若允许退出登录，再复测登录页返回；条件允许时在真机验证系统返回手势。
  2. 继续上机验证（模拟器需开 FlClash VPN）：看图页下载本页、下载队列（原图候选回退与相册权限 `WRITE_IMAGEVIDEO`）、设置页屏蔽管理解除列表、收藏编辑保存/删除、隐藏媒体（版本号 7 连击解锁 + 播放器内部返回）。
  3. 修复运行期问题并更新 `docs/migration-status.md` 状态与已知问题（发现即记录）。
  4. 补齐高价值缺口：ugoira 逐帧播放、AI 批量翻译与漫画气泡回填、关注列表/分组、图片缓存管理、检查更新、I18n、首次引导。
  5. 每次修改后重新执行：KMP link + `:core:jvmTest :pixiv-api:jvmTest` + `hvigorw assembleHap`；把 signed HAP 复制到 `artifacts/`（旧包按 `-prev` 保留）；提交并更新本文件。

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
- 是否存在未验证代码：**是，仍有不少** —— 看图/画师/小说/下载/隐藏媒体播放器等未上机；JVM 单测只覆盖 `core`/`pixiv-api` 纯逻辑。
- Git Bash 下操作模拟器备忘（本轮实测）：
  - `export OHOS_HDC_SERVER_PORT=8711; HDC="/d/ai/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"`
  - 截图：`MSYS_NO_PATHCONV=1 "$HDC" -t 7FE0226305002039 shell "snapshot_display -f /data/local/tmp/px.jpeg"`，再 `MSYS_NO_PATHCONV=1 "$HDC" -t 7FE0226305002039 file recv "/data/local/tmp/px.jpeg" "D:\\12.21\\.shots\\x.jpeg"`（目标必须反斜杠 Windows 路径，否则 hdc 报 no such file）
  - 点按：`MSYS_NO_PATHCONV=1 "$HDC" ... shell "uitest uiInput click <x> <y>"`（或 `uinput -T -m x y x y 20`）；文字输入：`uitest uiInput inputText <x> <y> miku`；返回键：`uitest uiInput keyEvent Back`。屏幕物理坐标 1276×2848（截图按 920 宽展示时乘 ≈1.387 换算）；底部 5 Tab 中心 y≈2621，x≈153/392/638/881/1123（推荐/排行/搜索/星标/我的）。
  - 日志：`MSYS_NO_PATHCONV=1 "$HDC" ... shell "hilog -x | grep Pexiov\|<pid> | tail -30"`；临时调试可在 ArkTS 用 `hilog.info(0x0000, 'PexiovDbg', ...)`（用完请移除）。

## F. Git 状态

- 当前分支：`harmony`
- 上游/基线：`main` = `origin/main` = `2f335c9`
- 本次提交：
  - `3f6451d` feat(harmony): audit docs, KMP shared layer, ArkUI client and hidden-media HAR
  - `1bfc225` test(shared): add JVM host tests for ported parsers/rules and update docs
  - `065d887` docs: add AGENT_HANDOFF and handoff history record (2026-12-21-01)
- 第三轮提交：`62ca312` handoff: signed HAP built and installed on emulator; record signing/hdc/emulator setup（含 `build-profile.json5` SDK 版本修正、`.gitignore`、signed/unsigned HAP、本文件；不含 `harmony/.sign/`）
- 第四轮提交：`692f296` fix(harmony): runtime fixes for ranking/search auth and add bookmark editor, mute list, search filters, original download fallback
- 第四轮后追加提交：`c867c4a` feat(harmony): add search page trending tag wall and novel TXT export
- 第五轮提交（本文件随该提交更新）：`feat(harmony): unified native back navigation, native Search bar and dark/light themes`（含 `NavManager.ets` 新增、`Index.ets` 重写、`SearchPage.ets` 原生 Search、`Theme` 双色、`AppState`/`SettingsPage`/`DetailPage`/`RecommendPage`/`FavoritesPage`/`ProfilePage`/`NovelReaderPage`/`EntryAbility`/`HiddenMediaHome` 修改、`docs/navigation-and-search-rework.md`、`artifacts/screenshots/01..18`、新旧 HAP（`-signed.hap` 新包 + `-prev.hap` 旧包））
- 未提交修改：无（提交本文件后）
- 未跟踪文件：仓库外临时目录 `d:\12.21\.shots`（截图 + `helper.ps1`）、`d:\12.21\hvigor-*.log`、`d:\12.21\.research`、`d:\12.21\.upstream-audit`、`d:\12.21\pexiv-src.zip`（非仓库内容，可删）；仓库内 `harmony/.sign/sign-config.json5`、`harmony/.clang-tidy`、`harmony/.clangd` 为 DevEco 本机生成/签名相关，已 ignore，**不要提交**
- 是否存在未完成合并：否
- 是否需要先保存或提交现有工作：不需要；新 Agent 开始前请 `git status` 确认干净，然后从 E 节第 1 步继续
- 远程推送：未推送到任何远端（`origin` 是上游仓库，无推送权限/意图）；如需协作请新建远端仓库并 `git remote add`，不要强推上游
