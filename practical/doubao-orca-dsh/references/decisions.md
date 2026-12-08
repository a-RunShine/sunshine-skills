# 决策记录

## ADR-0001：一个运维 Skill + 分支参考

- 状态：已采纳
- 日期：2026-12-08

### 背景

豆包接入 Orca/DSH 涉及安装、诊断、维护、升级、卸载和安全。它们属于同一个域，触发词高度重叠（“豆包”“Orca”“DSH”“模型不对”“登录失败”）。如果拆成多个 Skill，描述会互相竞争，模型在“安装”和“诊断”之间容易选错；维护两个入口也更容易漂移。

### 决策

做一个 model-invoked 的 `doubao-orca-dsh` Skill：

- `SKILL.md` 只放操作路由、共享预检、硬约束、Gate 和汇报格式，控制在 500 行以内。
- 具体流程放一层 `references/`：install、diagnose、maintain、upgrade、uninstall、security、architecture、troubleshooting、decisions。
- 只读检查放 `scripts/`；破坏性操作仍然用明确命令 + 人工确认，不写成自动脚本。
- `evals/evals.json` 覆盖触发和流程。

### 备选方案

1. **拆成多个 Skill**（install、diagnose、maintain……）：触发词重叠，模型选错半边的成本高；每个入口都要维护版本和兼容性。拒绝。
2. **Router + 多个 worker Skill**：路由器只做分类，worker 各自执行。当前只有一个域，拆 worker 的收益小于维护成本。拒绝；以后触发词真的打架再拆。
3. **单个超长 SKILL.md**：超过 500 行后注意力下降，维护困难。拒绝。

### 后果

- 一个入口，用户只需要记住 `/doubao-orca-dsh`。
- 参考文件必须保持一层深度，SKILL.md 要明确“什么时候读哪个”。
- 新增操作时，先判断它是不是同一个域；不是就另开 Skill。

## ADR-0002：用 DSH 插件，而不是独立反代网关

- 状态：已采纳
- 日期：2026-12-08

### 背景

要把豆包接进 Orca，有三条路：

1. DSH 插件（`dsh-connect-doubao-plus`）注册成 provider。
2. 本机跑一个 OpenAI/Anthropic 兼容反代，再接到 OpenCode/Claude Code。
3. 直接改 Orca 本体。

### 决策

用 DSH 插件。原因是：

- Orca 原生支持把 DSH 当 agent 启动，终端和聊天都能用，不需要改 Orca。
- 插件已经处理了豆包登录、模型目录、额度、账号池和提示词级工具桥接。
- 反代路线没有原生工具调用；`doubao2api` 的 Anthropic 接口明确不支持 `tool_use`，Claude Code 用不了；OpenCode 只能吃提示词模拟的工具调用，稳定性更差。
- 改 Orca 本体成本高，且升级会覆盖。

### 备选方案

1. **独立反代**：适合“只要聊天/问答”，不适合可靠的编程 agent。保留为备选，不放进这个 Skill 的主路径。
2. **原版 `dsh-connect-doubao`**：只支持 Windows；macOS 用 plus fork。
3. **改 Orca 本体**：不做。

### 后果

- 接入依赖 DSH profile 和 ACP 进程生命周期；升级/重启要按 `maintain.md` 做。
- 工具调用是提示词模拟，不承诺原生 function calling。
- 豆包菜单或协议变化时，插件可能失效；需要跟踪上游 Release。

## 范围外

- 第三方诊断工具（`dsh-doctor`、`dsh-composition-doctor`）不在本 Skill 范围。用户明确要求时，先读源码/说明，单独评估，不默认执行。
- 从零写一个 provider、ACP 客户端或反代网关，不在本 Skill 范围；只在 ADR-0002 里作为备选方案说明。

## ADR-0003：orchestration 用 Chat，TUI 保留手动

- 状态：已采纳
- 日期：2026-12-08

### 背景

`orca orchestration worker-start --agent dsh` 跟随 DSH agent 的「聊天 / CLI」设置：

- **TUI（terminal）**：初始 spec 会贴进 TUI 输入框，但不自动提交；需要补一条 `orchestration send` 或手动回车。
- **Chat（structured）**：自动提交，且 `worker-start --model ... --effort medium` 会把 effort 写进会话选择和请求头。

两者各有短板，不能同时默认满足“自动提交 + 固定 effort”。

### 决策

- Orchestration worker 默认走 **Chat**：`worker-start --agent dsh --model ... --effort medium`。
- TUI 保留给人手动交互；需要 TUI worker 时用 `scripts/start-dsh-worker.sh` 或手动 `worker-start + send` 兜底。
- 不本地修改 Orca 的终端注入逻辑；把 TUI 初始 spec 不提交、Chat 偶尔不发 `worker_done` 作为上游问题报告。

### 备选方案

1. **TUI + send**：能满足 effort，但每个 worker 多一步；作为兜底保留。
2. **Chat 但接受默认 effort**：自动但 effort 不可控；拒绝。
3. **本地改 Orca 安装包**：升级会覆盖，维护成本高；拒绝。

### 后果

- DSH agent 设置切到 Chat 会影响手动新开的 DSH 标签；需要 TUI 时切回 CLI 或在终端里跑 `dsh-tui`。
- Chat worker 仍可能不发 `worker_done`；需要补一条消息，任务输出本身仍有效。
- 上游报告需要覆盖两个现象：TUI 初始 spec 不提交、Chat worker 偶发不回报。
