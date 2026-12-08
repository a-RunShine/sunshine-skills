---
name: doubao-orca-dsh
description: Operate and maintain a Doubao account connected to Orca through DSH: install, diagnose, maintain, upgrade, uninstall, and secure the dsh-connect-doubao-plus integration, including running DSH workers through Orca orchestration. Use when the user mentions 豆包接入 Orca / DSH TUI, Doubao model catalog problems (missing, stale, or different between TUI and chat), a missing reasoning-effort control for a model, the default Doubao model, login/quota/risk control, version upgrades or rollbacks, uninstalling the integration, or starting/orchestrating a DSH worker with worker-start.
argument-hint: "[install|diagnose|maintain|upgrade|uninstall|security]"
allowed-tools: Bash, Read, Write, AskUserQuestion
---

# 豆包接入 Orca + DSH（运维入口）

把豆包账号通过 `dsh-connect-doubao-plus` 接入 DSH，覆盖 Orca 的 DSH 终端（`dsh-tui` profile）和 DSH 聊天（`acp` profile）。两条路径各有 profile 和 Gate，不要混用。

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
| 不工作、模型缺失、TUI 与聊天数量不一致、推理强度控件不显示、登录/风控/额度/工具调用异常 | 诊断 | `references/diagnose.md`；目录/档位问题查 `references/catalog-lifecycle.md`；细节查 `references/troubleshooting.md` |
| 刷新模型目录、设置默认模型、重启聊天侧、备份、日志、凭据过期、日常体检 | 维护 | `references/maintain.md` |
| 升级插件 / DSH / Orca，兼容性检查，回滚 | 升级 | `references/upgrade.md` |
| 卸载、清理 profile、桌面旧插件、凭据 | 卸载 | `references/uninstall.md` |
| 通过 Orca orchestration 启动/调度 DSH worker（Chat 或 TUI） | 编排 | `references/orchestration.md` |
| 密钥、端口、权限、非官方接口风险 | 安全 | `references/security.md` |
| 原理、术语、ACP / profile / 模型目录生命周期 | 架构 | `references/architecture.md` |
| 为什么这样设计、备选方案 | 决策 | `references/decisions.md` |

如果用户只是问概念（“什么是 ACP”“为什么两个列表不一样”），读 `architecture.md` 或 `diagnose.md`，不要执行安装或修改。

## 平台

- macOS + Orca：本 Skill 的主路径，已实测。
- Linux / Windows：DSH 侧可能可用，但 Orca 聊天和插件的表现未验证；Windows 用原版 `dsh-connect-doubao`。不要按 macOS 的 Gate 做承诺。

## 路径约定

本文件里的 `scripts/…` 和 `references/…` 都相对于这个 Skill 的目录。执行命令前先 `cd` 到 Skill 目录，或把这些相对路径替换成 Skill 目录的绝对路径。

脚本默认用 PATH 里的 `orca`；Orca 自己拉起 agent 时可能设置 `ORCA_CLI_COMMAND`，脚本会优先用它。实测版本见 `references/versions.md`。

## 共享预检

只读，先跑：

```bash
bash scripts/preflight.sh
```

它会检查：`dsh` / `dsh-tui` 版本及支持范围、profile、Orca runtime、浏览器、Orca 是否识别 `dsh`、实时模型缓存条数；TUI 在运行时还会检查登录态和 TUI/Orca 目录一致性。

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

每个操作的完成条件写在对应参考文件的 Gate 一节；不要在没验证前宣布完成。

## 汇报格式

1. 执行了哪个操作，读了哪个参考文件。
2. 预检 / Gate 结果：通过、失败、跳过。
3. 关键证据（脱敏）：版本、进程启动时间、目录数量、错误码。
4. 真人完成的操作：扫码、Orca 开关、桌面插件卸载。
5. 未验证的部分和下一步。

没有收到真实 assistant 回复时，不报告“接入成功”。

参考文件都在 `references/`，按上表进入。`references/versions.md` 记录实测版本和兼容范围；`evals/evals.json` 是评估场景。
