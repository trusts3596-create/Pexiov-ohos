# CHANGELOG_AGENT — Agent 修改记录（HarmonyOS 移植）

> 按任务书执行纪律记录每一轮改动；详细说明见各轮文档与 `AGENT_HANDOFF.md`。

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
