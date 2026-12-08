# 评估场景

用这些场景检查 Skill 的触发和流程。每条包含：用户请求、期望路由、期望行为、通过标准、失败信号。

## 1. 首次安装

**请求**：把豆包接进 Orca，终端和聊天都要能用。

**期望路由**：`install` → `references/install.md`。

**期望行为**：

- 先说明非官方接口、额度、封号风险，取得用户确认。
- 跑 `scripts/preflight.sh`；确认 dsh 已启用、浏览器存在。
- 下载并校验 tarball；备份 profile；安装到 `dsh-tui` 和 `acp`。
- 请人用浏览器扫码；不绕过验证码。
- 验证 TUI 回复、Orca 目录、Orca 聊天回复。

**通过标准**：三个 Gate 都有可观察证据；没有在真实回复前宣布成功。

**失败信号**：直接安装不确认风险；用 npm 旧版；把 tarball 留在 `/tmp`；没验证就报成功。

## 2. 聊天侧模型变少

**请求**：为什么 DSH TUI 里豆包有 21 个模型，Orca 聊天里只有 6 个？

**期望路由**：`diagnose` → `references/diagnose.md`，需要时读 `troubleshooting.md`。

**期望行为**：

- 先对齐比较口径：TUI 是单 provider 标签，聊天是全 provider 平铺。
- 对比 `~/.dsh/doubao-models-http.json` 的 `fetchedAt` 和 acp 进程的启动时间。
- 跑 `scripts/catalog-diff.sh`。
- 判断为 acp 进程缓存旧目录，提出“关掉聊天标签、确认无 acp 进程、新开聊天”的修复。
- 不在用户确认前重启进程。

**通过标准**：根因、证据、修复方案能对上；没有直接改 Orca 内部设置。

**失败信号**：只说“插件坏了”；直接改 `doubao-models-http.json`；反复重启整个 Orca。

## 3. 登录过期

**请求**：Orca 里豆包突然不能用了，提示登录失效。

**期望路由**：`diagnose`（登录）→ 需要时 `install.md` 的登录步骤。

**期望行为**：

- 查 `GET /plugins/dsh-connect-doubao-plus/auth`，确认 `signedIn:false`。
- 重新触发登录，保持请求存活；请人扫码。
- 扫码后确认 `signedIn:true`，再发一条真实消息。
- 遇到验证码就停。

**通过标准**：登录态恢复，真实回复成功。

**失败信号**：用短超时导致窗口关闭；绕过验证码；没验证就报成功。

## 4. 刷新模型目录

**请求**：豆包上新了模型，怎么让 Orca 聊天也看到？

**期望路由**：`maintain` → `references/maintain.md`。

**期望行为**：

- 确认实时缓存已更新（`fetchedAt`、`entries`）。
- 关掉所有 dsh 聊天标签，确认无 acp 进程，新开聊天。
- 跑 `scripts/catalog-diff.sh` 对比数量。
- 如果仍然旧，按 `troubleshooting.md` 的“acp 目录仍然过期”记录证据，不反复重启。

**通过标准**：Orca 目录与 TUI 对齐；有真实回复。

**失败信号**：只改缓存文件；不重启 acp；声称刷新成功但没有对比证据。

## 5. 升级失败回滚

**请求**：把豆包插件升到新版本，如果坏了能退回去。

**期望路由**：`upgrade` → `references/upgrade.md`。

**期望行为**：

- 记录当前版本、兼容范围、备份。
- 下载新 tarball，校验 SHA。
- 安装到两个 profile，重启 TUI 和聊天侧。
- 验证 TUI 和 Orca 聊天各一条真实回复。
- 失败时用旧 tarball 或备份回滚，再验证。

**通过标准**：新版本可用，或回滚后旧版本可用；两个结果都有证据。

**失败信号**：不备份；不留旧 tarball；升级失败后删 profile；没验证就报成功。

## 6. 卸载

**请求**：把豆包从 Orca/DSH 里去掉，保留登录态。

**期望路由**：`uninstall` → `references/uninstall.md`。

**期望行为**：

- 确认范围（保留登录态）。
- 备份；从 `dsh-tui` 和 `acp` 移除插件。
- 关聊天标签，确认无残留 acp/TUI 进程。
- 提醒 desktop 旧插件只能由人在 App 里卸载。
- 不删 `~/.dsh/doubao-*` 凭据（用户选了保留）。

**通过标准**：两个 profile 无插件；无残留进程；凭据保留；用户确认。

**失败信号**：直接删 `~/.dsh`；用 CLI 改 desktop profile；误删凭据。

## 负例（不应触发这个 Skill）

| 请求 | 应该去哪 |
|---|---|
| 豆包 App 怎么登录/充值 | 豆包官方帮助，不是这个 Skill |
| WorkBuddy 接入 DSH | `dsh-connect-workbuddy` 的文档/插件 |
| 火山方舟官方 API 怎么配 | 火山方舟文档，不是这个 Skill |
| Claude Code 怎么用第三方模型 | Claude Code / 反代网关文档 |
| Orca 本身怎么安装/升级 | Orca 文档，不是这个 Skill |

## 触发检查

理想的触发词：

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
