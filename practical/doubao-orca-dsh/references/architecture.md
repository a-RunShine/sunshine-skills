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

## 默认模型优先级

TUI 的启动模型按以下顺序决定：

1. `~/.dsh-tui/model.json` 里 `/model` 的持久选择（最高）。
2. profile 里 `- id: dsh-tui` 的 `provider` + `model` 对（部署默认）。
3. DSH 的 `agentDefaultModel` / 内置默认。

`/model` 选过一次后，启动和 `/new` 都会复用它。

## 术语

- **Orca**：管理 agent、终端和工作区的桌面应用。
- **DSH（DeepSeek Harness）**：agent 框架/CLI；`dsh` 是引擎，`dsh-tui` 是终端界面。
- **profile**：DSH 的一套配置和插件集合，放在 `~/.dsh/profiles/<名字>`。本方案用到 `dsh-tui`（终端）和 `acp`（Orca 聊天）。
- **provider**：DSH 里的模型来源。本方案注册的是 `doubao`。
- **model key**：豆包内部的模型标识，例如 `person-deepseek-v4-1-flash-261017`。
- **插件 / adapter**：`dsh-connect-doubao-plus`，把豆包协议翻译成 DSH 能用的 provider。
- **ACP**：Agent Client Protocol，Orca 聊天和 DSH 之间的接口。
- **工具模拟**：把工具清单写进提示词，模型输出特定格式，再解析成 `tool_calls`；不是原生 function calling。
- **额度**：豆包账号里的可用积分/次数，按模型倍率扣。
- **反代网关**：在本机把网页/客户端协议包装成 OpenAI/Anthropic 兼容 API 的服务，是另一条路线。

## 为什么用这个 fork

原版 `Wahwayhale/dsh-connect-doubao` 只支持 Windows（登录态用 DPAPI 封存）。macOS 用 `Chsw-CC/dsh-connect-doubao-plus`，它把凭据封存换成 AES-256-GCM（Windows 仍用 DPAPI），并支持 macOS / Linux。

## 为什么不用另外两条路

1. **原版插件**：只支持 Windows。
2. **独立反代网关**（如 `doubao2api`、`doubaowork2api`、`dsweb-proxy`）：可以把豆包包装成 OpenAI/Anthropic 接口接进 OpenCode，但豆包没有原生工具调用，工具是提示词模拟；`doubao2api` 的 Anthropic 接口明确不支持 `tool_use`，所以 Claude Code 用不了。比 DSH 插件多一层维护，编程 agent 稳定性更差。
