# 评估说明

测试用例在 `evals.json`，格式遵循仓库 `skill-creator` 的约定（`skill_name` + `evals[]`）。

## 负例（不应触发这个 Skill）

| 请求 | 应该去哪 |
|---|---|
| 豆包 App 怎么登录/充值 | 豆包官方帮助 |
| WorkBuddy 接入 DSH | `dsh-connect-workbuddy` 的文档/插件 |
| 火山方舟官方 API 怎么配 | 火山方舟文档 |
| Claude Code 怎么用第三方模型 | Claude Code / 反代网关文档 |
| Orca 本身怎么安装/升级 | Orca 文档 |

## 触发检查

应触发：

- “把豆包接入 Orca / DSH TUI”
- “Orca 里没有豆包模型”
- “TUI 和聊天模型数量不一样”
- “豆包默认模型怎么设”
- “刷新豆包模型目录”
- “升级/卸载 dsh-connect-doubao-plus”

不应触发：

- 只问豆包 App 的账号问题。
- 只问 WorkBuddy、火山方舟、Claude Code 的其他接入。
- 只问 Orca 本身的安装。

## 通过标准

每个场景都要有可观察证据：预检结果、Gate 通过/失败、真实回复或明确的失败分支。没有真实回复时不能报成功。
