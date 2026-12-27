# Pexiov · HarmonyOS NEXT 原生移植版

> 说明：本仓库源码会持续更新；预编译安装包（HAP）及部分配套内容暂不随仓库同步提供，后续视情况更新。

## 下载源码

```bash
git clone https://github.com/trusts3596-create/Pexiov-ohos.git
cd Pexiov-ohos
```

## 编译

环境：DevEco Studio / HarmonyOS SDK（API 26）、JDK 21、hvigorw。

### 1. 编译共享层

```bash
cd shared
./gradlew :ohos-bridge:linkDebugSharedOhosArm64
# Windows:
# gradlew.bat :ohos-bridge:linkDebugSharedOhosArm64
```

### 2. 编译 HAP

```bash
cd ../harmony
export DEVECO_SDK_HOME="<DevEco SDK 路径>"
export JAVA_HOME="<JDK 路径>"
hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

产物：`harmony/entry/build/default/outputs/default/entry-default-signed.hap`

签名配置在 `harmony/.sign/` 本地生成，不提交仓库。
