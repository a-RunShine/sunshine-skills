# 架构与术语

## 连接关系

```
Orca
 ├─ dsh 终端  → dsh-tui .            → profile: dsh-tui
 └─ dsh 聊天  → dsh --profile acp    → profile: acp
                         │
                         └─ dsh-connect-doubao-plus 插件
                                  │
                                  └─ 豆包网页/客户端接口（扫码登录）
```

Orca 本身不认识豆包，它只负责启动 DSH。豆包是 DSH 插件注册进来的 provider。终端和聊天用的是两个不同的 DSH profile，所以插件要各装一次。

## 两条路径

| 路径 | 启动方式 | profile | 模型选择 |
|---|---|---|---|
| Orca 终端 | `dsh-tui .` | `dsh-tui` | TUI 内 `/model`，持久化到 `~/.dsh-tui/model.json` |
| Orca 聊天 | `dsh --profile acp` | `acp` | Orca 的模型选择器或 `agent launch --model` |

`~/.dsh-tui/model.json` 只影响 TUI 终端；Orca 聊天不读它。

## ACP 是什么

ACP（Agent Client Protocol）是客户端和 agent 之间的协议，JSON-RPC 2.0，通常走 stdio。Orca 的聊天界面是客户端，`dsh --profile acp` 是 agent 进程。

关键生命周期：

- 客户端启动 agent 子进程。
- `initialize` 协商版本和能力。
- `session/new` / `session/resume` 建立会话。
- `session/prompt` 发送消息；agent 用 `session/update` 流式返回内容、工具调用、权限请求。
- 客户端可以 `session/cancel`；连接结束后，未完成的请求按失败处理。

实践影响：

- agent 进程是长生命周期的；它在启动时注册模型 provider。
- 模型目录、插件状态、登录态在进程启动时确定；之后改文件不会自动生效。
- 所以 Orca 聊天侧看到旧模型时，要关掉聊天标签/重启 acp 进程，而不是只改缓存文件。

## DSH profile 与 bundle

- **bundle**：一个 npm 包，带 `dsh.bundle.patch`，向 profile 插入/覆盖插件行。
- **profile**：`~/.dsh/profiles/<name>`，`package.json` 里 `dsh.profile.bundles` 是一个有序列表。
- **组合顺序**：base → profile 里的 bundles（按顺序）→ profile 的 `cordis.patch.yml` → `$DSH_HOME/cordis.patch.yml` → `--patch` overlays。
- **诊断**：`dsh --profile <name> --dump-config` 打印最终生效层和来源；`--dump-default-config` 只看 bundle 层。
- **安装**：`dsh plugin --profile <name> add <pkg>` 实际转发给 pnpm，并维护 `dsh.profile.bundles`。
- **desktop profile**：由 DSH 桌面 App 独占，CLI 会拒绝。

## 模型目录生命周期

TUI 的 `/model` 读实时菜单缓存 `~/.dsh/doubao-models-http.json`；Orca 聊天读 `acp` 进程启动时注册的模型列表。进程启动后不自动重读，所以两边可能不一致。

完整原理、证据、修复和“重启后仍过期”的分支见 `catalog-lifecycle.md`；快速对比用 `scripts/catalog-diff.sh`。

## 默认模型优先级

TUI 的启动模型按以下顺序决定：

1. `~/.dsh-tui/model.json` 里 `/model` 的持久选择（最高）。
2. profile 里 `- id: dsh-tui` 的 `provider` + `model` 对（部署默认）。
3. DSH 的 `agentDefaultModel` / 内置默认。

Orca 聊天的默认模型由 `acp` profile 的 `agent-default-model` 决定（未覆盖时是 `deepseek-official/deepseek-flash`；本机已覆盖为 `doubao/person-deepseek-v4-1-flash-261017`）。Orca 的模型选择器或 `agent launch --model` 可以覆盖单个会话。改法见 `catalog-lifecycle.md` 的“默认模型”。它不读 `~/.dsh-tui/model.json`。

## 术语

- **Orca**：管理 agent、终端和工作区的桌面应用。
- **DSH（DeepSeek Harness）**：agent 框架/CLI；`dsh` 是引擎，`dsh-tui` 是终端界面。
- **profile**：DSH 的一套配置和插件集合，放在 `~/.dsh/profiles/<名字>`。
- **bundle**：带 `dsh.bundle.patch` 的 npm 包，向 profile 插入插件行。
- **provider**：DSH 里的模型来源，本方案注册的是 `doubao`。
- **model key**：豆包内部的模型标识，例如 `person-deepseek-v4-1-flash-261017`。
- **推理强度（efforts）**：模型支持的思考档位，例如 Low / Medium / High / Xhigh / Max；TUI 显示中文，聊天显示英文，同一套映射。Orca 聊天按模型逐个确认，未确认时 `effortsKnown:false`，控件不显示。
- **Orchestration worker**：Orca 通过 `worker-start` 启动的受监督 agent；DSH worker 可以是 Chat（ACP，自动提交）或 TUI（terminal，初始 spec 可能需要补 `send`）。
- **ACP**：Agent Client Protocol，Orca 聊天和 DSH 之间的接口。
- **工具模拟**：把工具清单写进提示词，模型输出特定格式，再解析成 `tool_calls`；不是原生 function calling。
- **额度**：豆包账号里的可用积分/次数，按模型倍率扣。
- **反代网关**：在本机把网页/客户端协议包装成 OpenAI/Anthropic 兼容 API 的服务，是另一条路线。

## 为什么用这个 fork

原版 `Wahwayhale/dsh-connect-doubao` 只支持 Windows（登录态用 DPAPI 封存）。macOS 用 `Chsw-CC/dsh-connect-doubao-plus`，它把凭据封存换成 AES-256-GCM（Windows 仍用 DPAPI），并支持 macOS / Linux。

注意：fork 声明支持 macOS/Linux，不等于本 Skill 已在所有平台验证；本 Skill 只在 macOS 上实测。

## 为什么不用另外两条路

见 `decisions.md` 的 ADR-0002：DSH 插件 vs 独立反代网关的取舍。
