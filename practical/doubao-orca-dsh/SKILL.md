---
name: doubao-orca-dsh
description: Operate and maintain a Doubao account connected to Orca through DSH. Use when the user asks to install or reinstall dsh-connect-doubao-plus, diagnose missing or stale Doubao models in Orca or the DSH TUI, explain why the TUI and chat model lists differ, set the default Doubao model, refresh the chat model catalog, check login/quota/risk control, upgrade or roll back versions, uninstall the integration, or review its security boundaries.
argument-hint: "[install|diagnose|maintain|upgrade|uninstall|security]"
allowed-tools: Bash, Read, Write, AskUserQuestion
---

# 豆包接入 Orca + DSH（运维入口）

把豆包账号通过 `dsh-connect-doubao-plus` 接入 DSH，覆盖 Orca 的 DSH 终端（`dsh-tui` profile）和 DSH 聊天（`acp` profile）。这个 Skill 同时负责安装、诊断、维护、升级、卸载和安全边界。

## 先确认

这是非官方接入，走豆包网页/客户端协议，不是火山方舟 API。会消耗用户账号的真实额度，可能触发限流、风控或封号。

开始安装、升级、卸载或删除凭据前，向用户确认：

1. 只做个人自用。
2. 接受账号风险。
3. 遇到验证码会人工处理，不绕过。

诊断默认只读；没有用户明确要求时，不改配置、不重启进程、不删文件。

## 操作路由

先判断用户要做哪件事，再读对应的参考文件。不要把所有分支都加载进来。

| 用户意图 | 操作 | 读这个 |
|---|---|---|
| 首次安装、重装、把豆包接进 Orca / DSH TUI | 安装 | `references/install.md` |
| 不工作、模型缺失、TUI 与聊天数量不一致、登录/风控/额度/工具调用异常 | 诊断 | `references/diagnose.md`；细节查 `references/troubleshooting.md` |
| 刷新模型目录、重启聊天侧、备份、日志、凭据过期、日常体检 | 维护 | `references/maintain.md` |
| 升级插件 / DSH / Orca，兼容性检查，回滚 | 升级 | `references/upgrade.md` |
| 卸载、清理 profile、桌面旧插件、凭据 | 卸载 | `references/uninstall.md` |
| 密钥、端口、权限、非官方接口风险 | 安全 | `references/security.md` |
| 原理、术语、ACP / profile / 模型目录生命周期 | 架构 | `references/architecture.md` |
| 为什么这样设计、备选方案 | 决策 | `references/decisions.md` |

如果用户只是问概念（“什么是 ACP”“为什么两个列表不一样”），读 `architecture.md` 或 `diagnose.md`，不要执行安装或修改。

## 平台

- macOS + Orca：本 Skill 的主路径，已实测。
- Linux / Windows：DSH 侧可能可用，但 Orca 聊天和插件的表现未验证；Windows 用原版 `dsh-connect-doubao`。不要按 macOS 的 Gate 做承诺。

## 路径约定

本文件里的 `scripts/…` 和 `references/…` 都相对于这个 Skill 的目录。执行命令前先 `cd` 到 Skill 目录，或把这些相对路径替换成 Skill 目录的绝对路径。

## 共享预检

只读，先跑：

```bash
bash scripts/preflight.sh
```

它会检查：`dsh` / `dsh-tui` 版本、`dsh-tui` profile、Orca runtime、浏览器、Orca 是否识别 `dsh`、实时模型缓存条数。

需要对比 TUI 与聊天目录时：

```bash
bash scripts/catalog-diff.sh
```

它会打印 TUI 插件目录数量、Orca 聊天目录数量，并指出聊天侧是否过期。

预检失败时，先按失败项诊断，不要继续安装或升级。

## 硬约束

- 诊断先收集证据，再做修改；修改前向用户确认，并用 `scripts/backup-profile.sh` 备份。
- 所有 HTTP 只走 `127.0.0.1`；不把插件端口暴露到公网。
- Cookie、登录态、API Key 只留在本机；不写进日志、文档、聊天记录。
- 遇到验证码或 `710022004` 时停下，请人处理；不尝试绕过。
- 不直接改 Orca 的设置文件或数据库；dsh 开关由人在界面里点。
- 不执行 `dsh plugin --profile desktop ...`；`desktop` profile 由 DSH 桌面 App 独占。
- 不在验证到真实回复之前报告成功；每个操作的 Gate 写在对应参考文件里。
- 工具调用是提示词模拟，不按原生 function calling 做承诺。

## 操作摘要与 Gate

| 操作 | 完成条件（Gate） |
|---|---|
| 安装 | `dsh-tui` 的 `/model` 能看到豆包并收到真实回复；`orca agent models --agent dsh` 有 `["doubao", ...]`；Orca 聊天收到真实回复 |
| 诊断 | 找到根因，附证据（进程启动时间、目录数量、日志、错误码）；给出修复方案；未确认前不改配置 |
| 维护 | 预检通过；登录 `signedIn:true`；TUI 与 Orca 目录数量符合预期；必要时 `probe` 返回 `ok:true` |
| 升级 | 新版本在 TUI 和 Orca 聊天各收到真实回复；旧版本回滚路径已验证 |
| 卸载 | 两个 profile 都没有插件；没有残留 acp 进程；桌面旧插件由人卸载；用户确认后再清凭据 |
| 安全 | 无密钥/端口暴露；权限最小化；用户已知悉非官方接口风险 |

## 汇报格式

1. 执行了哪个操作，读了哪个参考文件。
2. 预检 / Gate 结果：通过、失败、跳过。
3. 关键证据（脱敏）：版本、进程启动时间、目录数量、错误码。
4. 真人完成的操作：扫码、Orca 开关、桌面插件卸载。
5. 未验证的部分和下一步。

没有收到真实 assistant 回复时，不报告“接入成功”。

## 参考文件

- `references/install.md`：首次安装/重装，含两个 profile 和默认模型。
- `references/diagnose.md`：症状 → 证据 → 根因 → 修复，含 TUI/聊天目录不一致。
- `references/troubleshooting.md`：详细失败分支、错误码、恢复步骤。
- `references/maintain.md`：刷新、重启、备份、日志、额度、凭据、清理。
- `references/upgrade.md`：插件/DSH/Orca 升级、兼容性、回滚。
- `references/uninstall.md`：两个 profile、桌面旧插件、凭据清理。
- `references/security.md`：密钥、端口、权限、ToS、工具模拟。
- `references/architecture.md`：ACP、profile、bundle、模型目录生命周期、术语。
- `references/decisions.md`：单 Skill + 分支参考的取舍，ACP 与独立反代的取舍。
- `references/full-tutorial.md`：完整中文教程，适合给人看。
- `scripts/`：只读检查、端口查找、目录对比、profile 备份。
- `evals/scenarios.md`：触发与流程评估场景。
