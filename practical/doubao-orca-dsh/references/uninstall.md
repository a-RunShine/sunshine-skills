# 卸载与清理

卸载分层次，先确认范围，再逐层做。不要一上来删 `~/.dsh`。

## 先确认

向用户确认要删到哪一层：

1. **只从 Orca/DSH 移除**：删两个 profile 的插件，保留登录态和备份。
2. **连登录态一起清**：删插件 + `~/.dsh/doubao-*` 凭据 + 浏览器配置。
3. **连旧插件/备份一起清**：再加上桌面 App 里的原版豆包插件、过期的 vendor tarball、旧备份。

默认建议选 1；只有用户明确要求时才做 2 或 3。清理凭据和浏览器配置不可逆。

## Step 1：备份

```bash
bash scripts/backup-profile.sh
```

**Gate：** 备份目录存在；如果用户以后可能重装，保留这份备份。

## Step 2：从两个 profile 移除

```bash
dsh plugin --profile dsh-tui remove dsh-connect-doubao-plus
dsh plugin --profile acp remove dsh-connect-doubao-plus
```

**Gate：**

- 两个 `package.json` 的 `dsh.profile.bundles` 里都没有 `dsh-connect-doubao-plus`。
- `dsh plugin --profile dsh-tui list` 和 `dsh plugin --profile acp list` 都不再显示它。

如果命令报错，先看 `dsh --dump-config --profile <name>` 和备份，不要手改 `package.json` 后直接删目录。

## Step 3：停止相关进程

- TUI：在终端里 `/exit`。
- Orca 聊天：关掉所有 DeepSeek Harness Chat 标签页。
- 确认没有残留：

```bash
ps -axo pid,command | grep -- "--profile acp" | grep -v grep
ps -axo pid,command | grep "dsh-adapter/host-entry.js" | grep -v grep
```

**Gate：** 没有因这次卸载残留的 acp/TUI 进程。

## Step 4：桌面 App 里的原版插件

`desktop` profile 由 DSH 桌面 App 独占，命令行会拒绝：

```bash
dsh plugin --profile desktop list
# error: profile "desktop" is managed exclusively by the Electron application
```

原版 `dsh-connect-doubao`（Windows-only）如果还在，需要人在 **DSH 桌面 App 的插件管理**里卸载。不要用 CLI 改 desktop profile。

**Gate：** 人确认已经卸载，或明确说保留。

## Step 5：清理凭据（可选，不可逆）

只有用户明确要求才做：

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

**Gate：** 用户明确确认要删；删之前说明这些文件删了要重新扫码登录，且聊天记录/额度不会恢复。

## Step 6：清理安装包和备份（可选）

```bash
rm ~/.dsh/vendor/dsh-connect-doubao-plus-<VERSION>.tgz
# 旧备份按需清理，保留最近一份也可以
```

不要删 `~/.dsh/profiles/` 里其他插件的配置。

## Step 7：Orca 设置

如果不再使用 dsh，可以在 Orca 设置 → Agent 列表里关闭 DeepSeek Harness。不要改 Orca 的设置数据库。

**Gate：** 用户确认是关闭还是保留。

## 完成

按 `SKILL.md` 的汇报格式输出：

- 移除了哪些 profile 的插件。
- 是否有残留进程。
- 桌面旧插件是否由人卸载。
- 是否清理了凭据/安装包/备份。
- 哪些操作不可逆。
