# round-readout（2026-12-22）

只读取证 + Kimi 复核结论；源码行号对应本轮修正后工作区。状态严格区分：**已编译**仅代表 `hvigorw assembleHap` 成功；**真机实测**本轮未执行。

## B1 横竖切换推荐页刷新/丢状态

- 证据：`Index.ets:1020` 起单一 `Row` 承载 `tabContent()`，Side Rail 通过 `if (this.useRail())` 条件插入；此前 rail/dock 两个分支各调用一次 `tabContent()`，跨 600vp 会切换组件分支。
- 证据：`RecommendPage.ets:30` 首次出现与 `:201` `onAppear` 均调用 `refreshIfNeeded()`；`:45` 以 `!loadedOnce && !loading` 防止首次挂载并发重复 `reload()`。
- 结论：根因高度吻合，已实现并编译；旋转连续 5 次、列表/滚动位置保持与首屏请求次数待真机验证。

## B2 看图卡顿/重复加载/吞点击

- 证据：`ViewerPage.ets:159` `loadPage` 递增 `errorToken`；`:64` `restoreAndLoad` 的 Prefs 异步返回和 `:188` 成功/失败分支均核对令牌；`:57` `aboutToDisappear` 递增令牌并解除 pin，防销毁后回写。
- 证据：`:145` `switchPin` 仅在应用新图后切换 pin，旧图保持 pinned 直到替换完成；`:211` 成功后预取下一页。`DetailPage.ets:64-77,194-228` 同样使用 token + 引用计数 pin，防旧请求覆盖。
- 证据：`ImageLoader.ets:14-30` `pinned` 改为引用计数；`:43` `trim()` 跳过 pinned 并循环淘汰到 90 上限；`:101` 先入缓存再裁剪；`:70` inflight 复用保持不变。
- 结论：已实现并编译；弱网乱序、多图快速翻页、缓存重进与失败重试待真机验证。

## B3 Dock 材质失效/拖拽滑块残留

- 证据：`Index.ets:392` `onDockAreaChange` 宽度变化时重算格宽，拖拽中调用 `resetDockTransient()`；`:455` Pan 取消改为复位而非提交吸附；`:476` 清理 `dragging/dragHover`、`DockMotion.release()`、重算 `sliderX` 并归零 `dockBlur/sliderScale`；`:1059-1071` 根尺寸变化跨 Rail 断点时也复位。
- 证据：`:997` Dock 底座仍保留 `backgroundBlurStyle` + 独立 `backdropBlur` 层；默认 scrim 仍为 `Theme.dockScrim`，旧路径未删除。
- 结论：已实现并编译；拖拽中旋转、快速切 Tab、停止滚动后的滑块与材质待真机验证。

## B4 动画/一镜到底功能故障

- 证据：`Index.ets:505` `open()` 保留 `routeIdentity` 去重，连点锁由 260ms 降为 150ms；`fallbackPop`/`HeroAnchor` 视口门控与 `systemTransition` 结构未改。
- 结论：只做低风险锁时长调整，未做动画重构；首次点击、快速返回、锚点失效返回待真机验证。

## B5 Dock 光感/材质等级

- 证据：`docs/material-probe.md`；本机 SDK `@ohos.sensor.d.ts:317,1205,4826,4833` 确认 `AMBIENT_LIGHT` 订阅/退订与 `LightResponse.intensity` 公开存在；未找到公开系统“材质等级/环境光材质”档位 API。
- 实现：`AmbientLight.ets:15-51` 采样 1s、500ms 节流，lux 三档发布 `ambientLevel`，订阅异常降级 NORMAL；`Index.ets:121,140-149,383-390,489-501` 读取持久化开关并驱动 scrim；`SettingsPage.ets:354` 提供「Dock 光感材质」开关，`Prefs('ambient_dock')` 持久化。
- 结论：已实现并编译；LMR-AL00 实际光感回调、阈值（150/6000 lux）与视觉对比待真机验证。

## B6 历史回归清单

- Cookie 域隔离、看图返回飞空坐标、连续旋转 5 次、主题保持（含 `COLOR_MODE_NOT_SET`）、浅色沉浸/卡片底板：**待补真机证据**。本轮检查设备时前台为 DeepSeek（用户在用），按共享设备红线未抢占前台、未安装、未截图。

## 编译证据

- `artifacts/build_r27_final.log`：`BUILD SUCCESSFUL`，告警/错误匹配数 0。
- `shared/` 与上游 `app/` 本轮无改动；未改 FFI 注册符号；`harmony/.sign/` 未提交。

## 真机实测补记（2026-12-22 12:45–12:52，LMR-AL00 / 7FE0226305002039）

- 安装：`artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,723,402 B / `f70134bf…`）`hdc install -r` 成功；`aa start -a EntryAbility -b com.nexio.pixiv.harmony` 启动成功。证据截图/布局树 `artifacts/screenshots/round27_*`。
- 已验证（真机）：
  - 首页默认搜索页正常；点推荐 Tab 切换成功，推荐页加载出插画卡片（标题/页码/作者/收藏数）。
  - 推荐卡片 → 作品详情（作品详情、封面、标题、标签、看图/多图、收藏、下载、相关推荐正常显示）。
  - 详情 → 看图页：显示 `1 / 6`、图片、下载本页、分享悬浮胶囊、上一页/双指可缩放/下一页，顶栏布局与改动前一致（未触碰红圈区域）。
  - B2 快速翻页：连续点击下一页 ×3（间隔 250ms）→ 稳定到 `4 / 6` 且图片正常显示，无错误提示（乱序覆盖未复现）。
  - 看图下滑退场：注入下滑手势后回到详情页（`作品详情` 布局恢复）。
  - 返回推荐页后列表项保持（Tab 往返未清空）。
  - B5 设置项：我的 → 设置存在「Dock 光感材质」开关，点按关闭/重新开启生效（Toggle checked false→true），AppStorage/Prefs 链路运行。
  - 主题循环：深色/浅色/跟随系统切换正常；像素采样深色背景 (0,0,0)、浅色 (255,255,255)，顶部状态栏像素与背景同色（沉浸无白条）；Dock 采样浅色 (230,230,230)/深色 (67,68,72)。
  - 本次入口点击时的触感调用产生 hilog `PlayPrimitiveEffect ... ret:14600101`（预设震动效果不支持），无崩溃。
- 未完成/待补（真机 12:51:36、12:51:42 检测到真实触屏输入，判定用户正在使用手机，按共享设备红线立即停止一切 UI 自动化、未再抢前台）：
  - B1 横竖连续旋转 5 次（真机无 hdc 旋转指令，`uitest uiInput` 不支持旋转；需人工旋转或折叠屏/模拟器）。
  - B2 弱网乱序、缓存重进、失败重试。
  - B3 拖拽中旋转、快速切 Tab、停止滚动后滑块与材质。
  - B4 首次点击/快速返回/锚点失效返回（本轮未复现吞点击或空飞）。
  - B6 Cookie 域隔离、主题保持（仅主题切换已测）、浅色页整体观感。
  - 测试中一次 `uitest dumpLayout` 抓到推荐页卡片 bounds 横跨 ~2850px（屏幕快照仍 1276×2848 竖屏），随后界面已变化未能复现，疑似与用户同时操作/过渡帧重叠，待空闲时复测确认。
