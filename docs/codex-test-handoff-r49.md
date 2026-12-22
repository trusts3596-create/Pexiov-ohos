# Codex 测试交接 — 第 49 轮（2026-12-22 17:30）

> 仓库：`D:\12.21\Pexiov`，分支 `harmony`，HEAD `cd1b5f4`（feat(harmony): switch dock to official HdsTabs immersive floating bar）。
> 已装真机的最新 HAP：`artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed.hap`（16,936,390 B，sha256 `09166e6e7d66f1903977e2d8990c2550153b878cc1af2265999eb9f2b017a798`，Clean 构建，17:27 已安装并启动过一次）。
> 设备：LMR-AL00，序列号 `7FE0226305002039`，竖屏 1276×2848 px（约 426vp 宽，`<600vp` 走竖屏布局；横屏变为 ≥600vp 走侧栏布局）。系统 `distributionOSApiVersion=260001`（API 26）。
> 共享设备提醒：这台手机也是用户自用机（微信/QQ 常在用）。**注入任何点击/滑动前先确认前台是 `com.nexio.pixiv.harmony`**；若用户 App 在前台且活跃，停手等空闲，不要点用户 App。

---

## 1. 环境与命令（Git Bash）

```bash
export OHOS_HDC_SERVER_PORT=8711
export MSYS_NO_PATHCONV=1
HDC="/d/ai/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe"
```

```bash
# 前台确认（只看，不输入）
"$HDC" shell "aa dump -l" | grep -E "Mission ID|FOREGROUND"
# 装包（务必 cd 到 artifacts 用相对文件名；MSYS_NO_PATHCONV=1 下绝对 /d 路径会失败）
cd /d/12.21/Pexiov/artifacts
"$HDC" install -r Pexiov-1.6.119-harmony-arm64-debug-signed.hap
# 启动 / 强制重启
"$HDC" shell aa start -a EntryAbility -b com.nexio.pixiv.harmony
"$HDC" shell "aa force-stop com.nexio.pixiv.harmony"; "$HDC" shell aa start -a EntryAbility -b com.nexio.pixiv.harmony
# 截图到本地
"$HDC" shell snapshot_display -f /data/local/tmp/s.jpeg && "$HDC" file recv /data/local/tmp/s.jpeg shot.png
# 点击 / 返回（uitest uiInput click x y，坐标为 1276×2848 物理像素）
"$HDC" shell uitest uiInput click 296 2716
"$HDC" shell uitest uiInput keyEvent Back
# 探测日志
"$HDC" shell "hilog -x | grep -i materialProbe | tail -2"
```

构建（如需重编；预计 `exit=0`、0 error / 14 WARN）：

```bash
export PATH="/d/ai/DevEco Studio/tools/node:/d/ai/DevEco Studio/tools/hvigor/bin:$PATH"
export DEVECO_SDK_HOME="D:/ai/DevEco Studio/sdk"
export JAVA_HOME="C:/Program Files/Eclipse Adoptium/jdk-21.0.11.10-hotspot"
cd /d/12.21/Pexiov/harmony
hvigorw.bat clean --no-daemon
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
# 产物：harmony/entry/build/default/outputs/default/entry-default-signed.hap
```

- 14 条 WARN 全部是既有同类：「API is supported since SDK version 26.0.0 … current compatible SDK version is 6.1.0(23)」的官方兼容性提示（r58 引入 API 26 符号起即存在，`uiMaterial` / `systemMaterial` 等）；**不是错误**。
- 横竖屏：真机**没有 hdc 旋转命令**，横屏相关必须人工旋转手机验证。

---

## 2. 本轮改了什么（R49）

| 文件 | 改动 |
| --- | --- |
| `harmony/entry/src/main/ets/common/DockSwitch.ets` | `USE_HDS_DOCK: false → true`（默认切官方 HdsTabs 悬浮轨） |
| `harmony/entry/src/main/ets/components/DockHdsNative.ets` | 照抄官方样例 `sample_in_harmonyos`（`HomeView.ets` / `TabBuilder.ets`）：`HdsTabs` + `BottomTabBarStyle`（`SymbolRenderingStrategy.SINGLE` + `sys.color.icon_primary / icon_emphasize / font_primary`）+ `.barOverlap(true)` + `.barFloatingStyle({ adaptToHandedness: true, barBottomMargin, systemMaterialEffect: { materialType: IMMERSIVE(关闭→NONE), materialLevel: ADAPTIVE(磨砂→EXQUISITE) } })` + `.barHeight(56+手势条 / 横屏 '100%')` + `.divider(FOLLOW_SCROLL / 横屏 NONE)`；竖屏=底部悬浮胶囊，`>=600vp`=`.vertical(true)+.barPosition(Start)` 官方侧栏 |
| `harmony/entry/src/main/ets/pages/Index.ets` | 仅一处：自定义 Dock 条件加 `!USE_HDS_DOCK &&`（防双 Dock 叠加） |
| `harmony/entry/src/main/ets/entryability/EntryAbility.ets` | 新增 `logMaterialProbe()`（启动时打印材质能力/算力档/HDS 支持列表到 hilog tag `testTag`） |
| `harmony/entry/src/main/ets/pages/SearchPage.ets` | 入场过渡去掉 `OPACITY` 淡入（改纯 `translate`，出场仍 `IDENTITY`）；搜索行 `padding.top` 0↔14 加 200ms 动画；编辑态「搜索建议」改官方分组卡片（单容器 + `Divider` 0.5vp 发丝线） |
| `DockGlassCustom.ets` | **未删**（备用轨，红线要求双轨隔离保留）；`USE_HDS_DOCK=false` 时仍可用自绘轨 |

## 3. 关键事实 / 已知限制（勿当 bug 报）

- **材质/算力探测（真机实打）**：`materialProbe immersive=false level=2 state=0 type=2 hdsTypes=[101] osApi=260001`
  - `uiMaterial.isImmersiveMaterialSupported()=false`、`getGlobalMaterialLevel()=SMOOTH(2，低算力档)` → API 26 `uiMaterial` 的 `lightEffect`（触摸光感）**在本机是官方 no-op**（文档：仅高/中算力生效）。“没有光感反馈”根因在此，不是参数问题。
  - `hdsMaterial.getSystemMaterialTypes()=[IMMERSIVE]` → HDS 官方沉浸材质可用，故 Dock 走 HdsTabs IMMERSIVE 轨（真机实测有真实毛玻璃折射）。
- HDS 轨的选中切换 = 原生点按/原生滑动（HdsTabs 默认 `scrollable`）；**没有**官方“拖 Dock 滑块”这回事（旧自绘轨的 PanGesture 滑块只在 `USE_HDS_DOCK=false` 时存在）。
- 设置页的「Dock 模糊度」三档仍映射：关闭→`NONE`；均衡→`IMMERSIVE + ADAPTIVE`；磨砂→`IMMERSIVE + EXQUISITE`（设置页副标题文案仍是旧的 backgroundBlurStyle 措辞，属文案未改，非功能问题）。
- 自绘轨 `DockGlassCustom` 的 `systemMaterialOn()` 在本机恒为 false（同探测），只会走旧 blur+scrim 链路；当前默认轨道不经过它。
- 旧 HAP 已归档 `artifacts/Pexiov-1.6.119-harmony-arm64-debug-signed-20261222-1726-r48.hap`；不要裸 `mv` 归档包（历史碰撞事故），归档一律 `git show HEAD:artifacts/<hap> > <name>` 导出。

---

## 4. 已在本机验收通过（17:20–17:27，竖屏，证据在 `artifacts/`）

| 检查项 | 证据 |
| --- | --- |
| HDS 悬浮胶囊 Dock（真实玻璃折射，内容透出） | `r62a_hds.png`、`r62b_launch.png`、`r64c_clean.png` |
| 原生选中切换：推荐→排行→搜索→我的 | `r62c_rank.png`、`r62d_search_idle.png`、`r63h_mine.png` |
| 列表下滑 Dock 收起 / 上滑恢复 | `r63c_scroll_hide.png`、`r63d_scroll_show.png` |
| 点搜索框 → 编辑态（焦点环、取消、历史/清空） | `r62e_search_edit.png` |
| 返回键退出编辑态无发白、Dock 恢复 | `r62f_back_t1.png`、`r62g_back_t2.png` |
| 点历史 #C109 → 结果页 → 返回搜索主页面 | `r63a_results.png`、`r63b_results_back.png` |
| 卡片 → 详情 → 返回 | `r63e_detail.png`、`r63f_pop_mid.png`、`r63g_pop_end.png` |
| 我的 → 设置（单点即进）→ 返回 | `r64a_settings.png`、`r64b_settings_back.png` |
| 启动探针日志 | `hilog` 行见上 |

---

## 5. 请 Codex 重点测试（按优先级）

### P0 — 横屏（本轮唯一未自动验收项）
1. 在「推荐」页把手机转横屏（≥600vp）：底部悬浮 Dock 必须消失，左侧出现 **HDS 官方侧栏**（`HdsTabs.vertical(true)+barPosition(Start)`，原生竖排 tab）；依次点 排行/搜索/我的 能切页。
2. 横屏下切到「排行」页：拖拽分段光标（日排行/周排行/…）应仍跟手吸附（第 42 轮成果，验证 HdsTabs 滑动切页不抢子组件 PanGesture）。
3. 横屏 → 竖屏 来回 2–3 次：content 不重建刷新、不卡死；回到竖屏后底部悬浮胶囊正常、无残留侧栏/空白。
4. 横屏下搜索框聚焦（键盘弹出）→ 退编辑：无异常。

### P1 — Dock 与主题
5. 竖屏：「我的」→ 设置 →「主题」循环 深色 → 浅色 → 跟随系统：Dock 的 HDS 材质在深色下是否正常（本次只验了浅色）。
6. 竖屏：设置 →「Dock 模糊度」关/均衡/磨砂 三档切换后 Dock 外观有变化（关=NONE，均衡/磨砂=不同材质级）。
7. 任意列表滚到一半按系统返回/切 Tab，Dock 显隐状态正确。

### P1 — 搜索
8. 搜索编辑态输入文字：出现「搜索建议」分组卡片（单卡片 + 发丝分割线）；点建议项直接搜索；键盘「搜索」提交；「取消」退出编辑。
9. 编辑态历史：单条 X 删除、长按删除、清空（红字）→ 退出后无「清空/展开」重叠、无残影、右侧无被裁的「消」（第 43 轮约束回归）。
10. 搜索结果页 → 系统返回 → 回搜索主页面（保持输入词）；再返回 → 退出搜索 Tab 回上一 Tab（若有 tab 历史）。

### P2 — 快速冒烟
11. 卡片→详情→看图（多图翻页）→ 返回；设置/星标/下载队列/浏览历史 入口单点可进；关闭重开 App 冷启动正常。
12. （可选）回退轨验证：把 `DockSwitch.USE_HDS_DOCK` 改 `false` 重编安装 → 旧自绘悬浮 Dock 仍能出（双轨隔离未坏），验证后改回 `true` 并重编。

---

## 6. 常用坐标（1276×2848，竖屏）

- HDS Dock 四槽（y≈2716）：推荐 x≈296、排行 x≈479、搜索 x≈760、我的 x≈963
- 搜索 Tab 空闲态：搜索框中心 ≈ (500, 430)；历史 `#C109` ≈ (114, 1461)（随内容位移，可用 `"$HDC" shell uitest uiInput` 前先截图核对）
- 推荐页第一张卡片 ≈ (328, 783)
- 「我的」页「设置」行 ≈ (300, 1099)

提示：本机 `uitest dumpLayout`/坐标随布局轻微浮动，操作前先 `snapshot_display` 确认。

---

## 7. 红线（测试时不要触碰）

- 不得改 `COLOR_MODE_NOT_SET`（跟随系统主题）。
- 双轨隔离：`DockHdsNative.ets`（现默认）与 `DockGlassCustom.ets`（备用）都必须在，切换只走 `DockSwitch.ets` 单一开关，禁止删轨。
- 看图页手动红圈标注、「我的」页单点直达契约、`NavPathStack` 路由、排行光标拖拽、搜索三板块与身份（Typography/语义色）不动。
- 不得引入自绘 Dock 贴图/渐变 hex（官方材质链）；不硬写未验证 SDK 接口。
- 不推上游 `origin`（Rinrroy/Pexiov）；不提交 `harmony/.sign/`。
- 共享设备：用户 App（微信/QQ）在前台且活跃时停止一切输入注入。

## 8. 相关文档与回滚

- 轮次记录：`CHANGELOG_AGENT.md` 第 49 轮；`AGENT_HANDOFF.md` 第 49 轮行。
- 证据截图：`artifacts/r62a_hds.png` … `r64c_clean.png`；构建日志：`artifacts/build_r60.log`、`build_r61.log`、`build_r61_clean.log`。
- 回滚：`git revert cd1b5f4` 即可回到第 48 轮（自绘 Dock + systemMaterial 尝试）；或只翻 `USE_HDS_DOCK=false` 后重编（HAP 输出见 §1）。
