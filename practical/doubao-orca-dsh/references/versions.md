# 实测版本与兼容范围

最后验证日期：2026-12-08。

## 本机实测

| 组件 | 版本 |
|---|---|
| macOS | 27.2.1 |
| Orca | 1.4.295 |
| DSH（`dsh`） | 0.2.2-rc.5 |
| dsh-tui | 0.20.2 |
| `dsh-connect-doubao-plus` | 0.24.1（Release tarball） |
| 登录方式 | 浏览器扫码（Edge） |

## 兼容范围

- DSH：插件支持 `>=0.1.7-rc.1 <0.3.0-0`；Orca 的 dsh agent 要求 `>=0.2.0`。
- Node：插件要求 `^22.19.0 || >=24.0.0`。
- `@earendil-works/pi-ai`：`>=0.85.0 <0.88.0`（以插件 peer 依赖为准）。

## 版本注意

- 插件 Release 可能比 npm 上的版本新，也可能不同步；以 **Release tarball + 你验证过的版本** 为准。
- 截至 2026-12-08，Release 已有 `0.25.0`、`1.0.0`、`1.0.1`；本 Skill **只验证过 0.24.1**。升级前按 `upgrade.md` 预检。
- 模型清单不要硬编码；从 `~/.dsh/doubao-models-http.json` 和插件 catalog 读取。
- Linux/Windows 的 DSH 侧可能可用，但本 Skill 未在 Orca 聊天/插件链路上验证；不要按 macOS 的 Gate 做承诺。

## 升级时更新这张表

每次升级或验证后，更新“本机实测”和“最后验证日期”；没验证的版本不要写成已支持。
