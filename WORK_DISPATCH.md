# WORK_DISPATCH（2026-12-22）

依据 `docs/handoff-round-2026-12-22.md` 执行。每段只改对应范围，完成后增量编译并保存窄日志；不提交 git，不改上游 `app/`，不改 `shared/` FFI/平台边界，不动签名配置。

## G1：旋转保活与推荐重复刷新（B1）

- 文件：`harmony/entry/src/main/ets/pages/Index.ets`，必要时仅限 `RecommendPage.ets`。
- 保持 `tabContent` 的唯一组件身份，避免 `useRail()` 两套分支在旋转时销毁/重建页签；不得移除 ≥600vp Side Rail、竖屏 Dock、浅色底板。
- 推荐页仅在明确需要时加载；旋转不得清空 items、游标或发起第二次首屏 reload。不要为掩盖问题禁用旋转或响应式网格。
- 状态：已实现 / 已编译（`artifacts/build_r27_final.log`）；真机待补。

## G2：看图异步竞态与重复加载（B2）

- 文件：`ViewerPage.ets`，确有必要才改 `ImageLoader.ets`。
- 为翻页/重试请求加当前页令牌，旧请求的成功、失败、finally 不得覆盖新页；修正恢复页码与快速翻页竞态。
- 缓存命中直接复用；同 URL inflight 复用保持。避免无必要地销毁旧 PixelMap/Image 节点，但不得让旧图被误当新页加载完成。
- 不重做转场，不修改用户标注的顶栏红圈区域。
- 状态：已实现 / 已编译（`artifacts/build_r27_final.log`）；真机待补。

## G3：Dock 旋转/拖拽状态归位（B3）

- 文件：`Index.ets`、`DockMotion.ets`（仅必要时）。
- 尺寸变化、拖拽取消、切到 Rail 时结束旧拖拽并重算 cell/sliderX/sliderScale/dockBlur；不能残留旧坐标或运动态。
- 保留底座 `backgroundBlurStyle` 与独立动态 `backdropBlur` 分层及旧路径；材质形态变更必须有可切换开关，本轮无真机对比不得删旧实现。
- B5 仅按 `docs/material-probe.md` 的公开 SDK 证据处理；没有公开环境光/材质等级能力就记录“不实现”，不得硬写私有 API。
- 状态：已实现 / 已编译（`artifacts/build_r27_final.log`）；真机待补。

## G4：仅修外溢为功能故障的 Hero/路由问题（B4）

- 文件：`Index.ets`、`ViewerPage.ets`、`DetailPage.ets`、`Hero.ets` 中与故障直接相关处。
- 仅处理可证实的点击被吞、返回空飞、状态锁未清理；不启动动画大重构，不改变现有视觉方向。
- 260ms 防连点不得吞掉正常首次点击；异步返回/定时器需防止旧路由回调污染新页面。
- 状态：仅 open 连点锁 260→150ms，未重构动画；已编译，真机待补。

## G5：整体验证与交付

- 全量增量编译，检查 `shared/` 无平台 kit import、Kotlin 可空字符串使用 `isNullOrBlank/isNullOrEmpty`，未改 FFI 注册符号。
- 更新 `CHANGELOG_AGENT.md`、`AGENT_HANDOFF.md`、`NATIVE_CAPABILITY_AUDIT.md`；严格区分已实现/已编译/模拟器实测/真机实测/待补。
- 新签名 HAP 放 `artifacts/`，记录字节数和 SHA-256；旧包按时间戳归档，成功后刷新 `C:\Users\muzi\Downloads\` 副本。不要推送或发布。
- 真机截图使用 `artifacts/screenshots/round27_<feature>_<step>.jpeg`，hilog 只保留相关 tag/关键字。

## 验收重点

1. 推荐页横竖连续旋转 5 次：列表与滚动位置保持，无二次首屏请求，无截图错位。
2. 多图快速前后翻页、缓存重进、弱网/失败重试：旧图不覆盖新页，无异常重复请求和卡死。
3. Dock 拖拽中旋转、快速切 Tab、竖屏滚动停止：滑块归位，底座材质保持，Rail 阈值不变。
4. 首次打开、快速返回、锚点失效返回：不吞首次点击，不向空坐标飞行。
5. Cookie 域隔离、主题保持（含 `COLOR_MODE_NOT_SET`）、浅色沉浸/卡片底板回归。
