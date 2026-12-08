# 通过 Orca orchestration 调度 DSH

适用：用 `/orchestration` 或 `orca orchestration worker-start` 启动 DSH worker。DSH 有 Chat 和 TUI 两种 surface，行为不同。

## 选哪种

| Surface | 自动提交初始 spec | 能否控制 effort | 适合 |
|---|---|---|---|
| Chat（`structured`） | 能 | 能，用 `--model` + `--effort` | 编排 worker 首选 |
| TUI（`terminal`） | 初始 spec 可能需要补一条 `send` 或手动回车 | 用 TUI 默认（`~/.dsh-tui` 的 medium） | 需要看终端/手动交互 |

`worker-start` 跟随 Orca 里 DSH agent 的「聊天 / CLI」设置，没有 `--surface`。

## Chat 模式（推荐）

先把 Orca 的 DSH agent 设成「聊天」，然后：

```bash
orca orchestration worker-start --environment local --worktree current --agent dsh \
  --model '["doubao","person-deepseek-v4-1-flash-261017"]' --effort medium \
  --task-title "pwd 验证" \
  --spec "运行 pwd 并报告当前目录。只执行只读命令，不要修改任何文件；把输出原样贴回来。" --json
```

回执应包含：

```json
{"mode":"structured","model":"[\"doubao\",\"person-deepseek-v4-1-flash-261017\"]","effort":"medium"}
```

验证 effort 是否真正生效：

```bash
# 最新会话日志里应同时有 provider/model 和 reasoningEffort
zstd -dc ~/.dsh/sessions/<workspace>/<session>/session.v4.jsonl.zstd \
  | grep -a '"type":"model/selection"'
```

预期能看到：

```json
{"data":{"provider":"doubao","model":"person-deepseek-v4-1-flash-261017","reasoningEffort":"medium"}}
```

`request/header` 里的 `config` 也应包含 `reasoningEffort:"medium"`。

注意：

- Chat 模式会自动提交 spec，不需要额外 `send`。
- 如果 worker 执行完但没有发 `worker_done`，补一条：

```bash
orca orchestration send --to dispatch:<dispatch_id> --subject "补发 worker_done" \
  --body "任务结果已收到。请补发 worker_done，报告完成；不要再执行其他命令。"
```

这属于回执可靠性问题；任务输出本身仍然有效。

## TUI 模式（兜底）

如果必须用 TUI：

```bash
orca orchestration worker-start --environment local --worktree current --agent dsh \
  --task-title "pwd 验证" \
  --spec "运行 pwd 并报告当前目录。只执行只读命令，不要修改任何文件；把输出原样贴回来。" --json
```

观察到的行为：初始 spec 可能只贴进 TUI 输入框、不提交；TUI 会停在首页。补一条：

```bash
orca orchestration send --to dispatch:<dispatch_id> --subject "start" \
  --body "开始执行上面的任务。"
```

或者用脚本：

```bash
bash scripts/start-dsh-worker.sh --task-title "pwd 验证" \
  --spec "运行 pwd 并报告当前目录。只执行只读命令，不要修改任何文件；把输出原样贴回来。"
```

脚本会启动 worker，等待 TUI 就绪后再补一条“开始执行”；如果 4 秒后 worker 仍是 idle，会再按一次 Enter。Chat 模式不补。

如果 Orca 报 `start-unconfirmed`，说明 start 在 TUI 就绪前就发出去了；在 worker 终端按 Enter：

```bash
orca terminal send --terminal <worker_terminal_handle> --enter
```

或直接重跑脚本。看到 `DSH 还在启动——就绪后按 Enter 发送` 时，不要急着发送，先等它就绪。

TUI 的 effort 用 `~/.dsh-tui` 的设置（当前 `effortDefault: medium`），不能用 `worker-start --effort` 控制（该参数只适用于 Chat 模式）。

## Agent 设置的影响

把 DSH agent 切成「聊天」会影响之后手动新开的 DSH 标签；需要 TUI 时，切回 CLI，或直接在终端里跑 `dsh-tui`。orchestration 用 Chat、手动用 TUI 是推荐组合。

## Gate

- Chat：`worker-start` 单独执行后，worker 自动提交、执行 `pwd`，并收到 `worker_done`；会话日志有 `reasoningEffort: medium`。
- TUI：`worker-start` + `send` 后，worker 到达 `worker_done`，无手动回车。
- 没有收到真实回执时，不报告成功；任务输出可作为“已执行”的证据，但 Task 仍算未结算。

## 上游问题

两个现象属于 Orca 侧，不是豆包插件：

1. TUI terminal worker 的初始 spec 不自动提交，需要 `send`/回车。
2. Chat worker 偶尔执行完不发 `worker_done`，需要补一条消息。

最小复现和期望行为见 `references/decisions.md` 的 ADR-0003；不要本地改 Orca 安装包。
