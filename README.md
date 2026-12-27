# Pexiov · HarmonyOS NEXT 原生移植版（OHOS）

非官方 HarmonyOS NEXT（API 26 / ArkTS / ArkUI）pixiv 客户端，基于上游 [Rinrroy/Pexiov](https://github.com/Rinrroy/Pexiov) 移植（壳层与安全区参考 [dev4harmony/PiliNara](https://github.com/dev4harmony/PiliNara)，业务与媒体契约对齐上游，不改上游工程）。

- **许可与归属**：维护者 `trusts3596-create`；上游 Android 实现版权归原作者与贡献者所有（AGPL-3.0，见 [LICENSE](LICENSE) / [NOTICE](NOTICE)）。与 pixiv 官方无关，数据来自公开接口，请遵守服务条款并控制请求频率。
- **差异说明**：与 Android 原版差异及当前已知限制见 [DIFFERENCES.md](DIFFERENCES.md)。

## 下载与构建

- 最新包见 [Releases](https://github.com/trusts3596-create/Pexiov-ohos/releases)（仅 `arm64-v8a` Debug 签名，可侧载调试，不可上架）。
- 安装：`hdc install -r <包名>.hap`
