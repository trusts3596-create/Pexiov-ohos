# material-probe — Dock 光感/材质等级 SDK 能力探测（2026-12-22，API 26 本机 SDK）

> 探测人：GLM 分工轮（原派给 DS 的产物，DS 未开工，顺手落盘）。SDK 路径 `D:\ai\DevEco Studio\sdk\default`。
> 结论口径：全部为本地 `.d.ts` 实查证据，未硬写任何未验证接口。

## 1. 环境光传感器（已接入，G5 采用）

- `openharmony/ets/api/@ohos.sensor.d.ts`：
  - `SensorId.AMBIENT_LIGHT = 5`（:103）。
  - `function on(type: SensorId.AMBIENT_LIGHT, callback: Callback<LightResponse>, options?: Options): void`（:317，API 9+）。**该重载无 `@permission` 标注**（同文件 ACCELEROMETER/GYROSCOPE/READ_HEALTH_DATA/ACTIVITY_MOTION 重载均显式标注权限，AMBIENT_LIGHT 没有）。
  - `function off(type: SensorId.AMBIENT_LIGHT, callback?: Callback<LightResponse>): void`（:1205）。
  - `interface LightResponse extends Response { intensity: number; colorTemperature?; infraredLuminance? }`（:4826-4849），`intensity` 单位 lux。
  - `interface Options { interval: number }` 单位 ns，默认 200,000,000 ns（:4161-4171）。
  - 错误码：401（参数错误）、14500101（传感器服务异常）→ 运行时 try-catch 静默降级。
- 实现落点：`harmony/entry/src/main/ets/common/AmbientLight.ets`（1s 上报 + 500ms 节流，lux 三档发布 `AppStorage('ambientLevel')`）；`Index.aboutToAppear` 启动 / `aboutToDisappear` 停止；`SettingsPage` 提供「Dock 光感材质」开关，持久化到 `Prefs('ambient_dock')`，`Index.onAmbientDock()` 运行时启停订阅，关闭即恢复固定 `Theme.dockScrim`。
- 状态：**已编译**（API 26 d.ts 符号存在、try-catch 降级）；真机光感回调、传感器缺失分支与视觉对比待补。
- 待真机验证：LMR-AL00 光感上报实际区间、档位阈值手感（150/6000 lux 为常用经验值，可真机回调后调整）。

## 2. 系统亮度读取（未接入，不硬写）

- `openharmony/ets/api/@ohos.window.d.ts`：`Window.brightness` 属性仅为**窗口亮度**，`-1.0` 表示跟随系统（:1220-1231）；无读取系统亮度的公开接口。
- `openharmony/ets/api/@ohos.settings.d.ts`：`getValue(context, name)` / `getValueSync`（:1028-1187）存在，但系统亮度 key 字符串（如 `settings.system.screen.brightness_value`）**未在本机 SDK 文档中找到官方常量/证据**，真机行为未验证 → 按红线不接入。若后续需要，可真机 `hdc shell settings get system ...` 实证后再补。

## 3. 材质等级 API（不存在，不硬写）

- SDK 无 `@kit.UIDesignKit`、无 HdsNavigation/HdsTabs/hdsMaterial（与 `NATIVE_CAPABILITY_AUDIT.md` 结论一致）。
- 模糊「材质等级」的公开档位即 `BlurStyle` 枚举（`NONE/COMPONENT_REGULAR/COMPONENT_THICK/…/COMPONENT_ULTRA_THICK`）；Dock 底座已用 `COMPONENT_ULTRA_THICK`（最高档），无更高系统材质可调。
- 挡光自适应唯一可调自由度 = scrim 半透明底色不透明度（已实现三档）+ `backdropBlur` 附加半径（已有 DockMotion 动态模糊链路，未重复接入）。

## 4. 结论

B5 的合规实现路径 = `sensor.on(AMBIENT_LIGHT)` lux 三档 → dockScrim 透明度插值；NORMAL 档与旧 `Theme.dockScrim` 逐字节一致，设置页开关关闭后固定走旧值。无光感设备/订阅失败自动降级。当前结论为「已编译」，真机对比通过前不删除旧固定路径。
