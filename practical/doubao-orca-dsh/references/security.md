# 安全边界

这个接入走豆包网页/客户端协议，不是官方开放 API。技术可用不等于官方授权；先把风险说清楚，再决定装不装。

## 账号与服务条款

- 非官方接口，可能违反豆包用户协议。
- 可能导致限流、风控、功能受限或账号封禁。
- 每次调用消耗账号真实额度，按上游倍率扣费。
- 仅个人自用；不要对外提供服务、不要商用、不要大规模并发。

## 验证码与风控

- 遇到 `710022004`、滑块、验证码：停下，请人处理。
- 不尝试绕过、不伪造签名、不批量换 IP。
- 插件自动降级到官方页面是容错路径，不是绕过授权。

## 凭据

本机凭据包括（这里是权威清单，其他文件只引用）：

- `~/.dsh/doubao-credentials-browser.dpapi`
- `~/.dsh/doubao-credentials.key`
- `~/.dsh/doubao-browser-profile/`
- `~/.dsh/doubao-accounts.json`（账号信息）
- `~/.dsh/doubao-activity.json`
- `~/.dsh/doubao-models-http.json`
- `~/.dsh/doubao-browser-fingerprint.json`
- `~/.dsh/doubao-conversation-bindings.json`

清理凭据（仅卸载时，不可逆；先向用户确认）：

```bash
rm ~/.dsh/doubao-credentials-browser.dpapi
rm ~/.dsh/doubao-credentials.key
rm -rf ~/.dsh/doubao-browser-profile
rm ~/.dsh/doubao-accounts.json
rm ~/.dsh/doubao-activity.json
rm ~/.dsh/doubao-models-http.json
rm ~/.dsh/doubao-browser-fingerprint.json
rm ~/.dsh/doubao-conversation-bindings.json
```

删了要重新扫码登录；聊天记录和额度不会恢复。

规则：

- 不把 Cookie、登录态、API Key 写进日志、文档、聊天记录、Git。
- 不把上述文件发给别人；不提交到仓库。
- 分享日志前脱敏；插件错误可能带配置片段。
- 文件权限保持仅本人可读（`0600` / `0700`）。

## 本地端口

- 插件 host webserver 只监听 `127.0.0.1`。
- 不要把端口转发到公网，不要用 `0.0.0.0` 暴露。
- 不要把 `curl` 命令里的端口发给别人当“共享 API”。

## 权限

- Orca 里 dsh 的权限模式可能是 `danger-full-access`；这会给 agent 很大的本机权限。
- 日常使用建议最小权限；执行危险命令前要有人确认。
- 插件自带的 MCP/工具（如果有）也可能执行本机命令；确认作用域和令牌。
- 不要把 `desktop` profile 的插件权限和 `acp`/`dsh-tui` 混在一起。

## 工具调用

- 豆包没有原生 function calling；插件用提示词模拟工具调用。
- 模拟不是强约束：可能重复调用、格式漂移、绕过工具直接用自带搜索。
- 不要用这套模拟去执行不可逆的破坏性操作；危险动作要人工确认。
- 不要把“能调用工具”当成“和 Claude Code 一样可靠”。

## 供应链

- 插件从 GitHub Release 下载，校验 SHA-256。
- 固定版本，不用 `latest`；npm 版本可能落后或被覆盖。
- 安装包放 `~/.dsh/vendor/`，不要从 `/tmp` 直接挂 `file:` 依赖。
- 升级前读 Release 说明和兼容范围；不兼容就不装。

## 浏览器配置

- 登录用独立的 `~/.dsh/doubao-browser-profile`，不要复用日常浏览器的全部数据。
- 登录窗口只用于扫码；完成后关闭。
- 不要把日常浏览器的 Cookie 导入进来。

## Gate

安全审查完成必须满足：

- 用户已知悉非官方接口、额度和封号风险。
- 没有密钥/凭据进入文档或仓库。
- 没有端口暴露到公网。
- 权限模式已确认；危险操作需要人工确认。
- 升级/安装包已校验。
