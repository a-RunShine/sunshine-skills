---
name: doubao-orca-dsh
description: Connect a Doubao account to Orca through DSH (the dsh-tui and acp profiles), or troubleshoot an existing setup. Use when the user asks to 把豆包接入 Orca / DSH TUI, install or debug dsh-connect-doubao-plus, set the default Doubao model, or fix "Orca 里没有豆包模型".
argument-hint: "[install|verify|troubleshoot]"
allowed-tools: Bash, Read, Write, AskUserQuestion
---

# 豆包接入 Orca + DSH

把豆包账号通过 `dsh-connect-doubao-plus` 插件接入 DSH，让 Orca 的 DSH 终端（`dsh-tui` profile）和 DSH 聊天（`acp` profile）都能选豆包模型。

## 先确认

这是非官方接入，走豆包网页/客户端协议，不是火山方舟 API。会消耗用户账号的真实额度，可能触发限流、风控或封号。

开始安装前，向用户确认三件事：

1. 只做个人自用。
2. 接受账号风险。
3. 遇到验证码会人工处理，不绕过。

用户没有明确要求安装时，只做诊断，不改配置。

## 目标与非目标

目标：

- `dsh-tui` profile 里出现「豆包（Doubao）」provider。
- `acp` profile 里也装上同一插件，Orca 聊天能选豆包。
- 两处各收到一次真实回复，才算完成。

非目标：

- 不接 Claude Code / OpenCode（那是独立反代网关的路线）。
- 不支持 Windows；Windows 用原版 `Wahwayhale/dsh-connect-doubao`。
- 不承诺原生 tool calling；插件是提示词模拟工具调用。

## 占位符

- `<ORCA>`：`orca` CLI，或 `/Applications/Orca.app/Contents/Resources/bin/orca`。
- `<VERSION>`：插件版本，示例 `0.24.1`。
- `<PLUGIN_TGZ>`：`~/.dsh/vendor/dsh-connect-doubao-plus-<VERSION>.tgz`。
- `<MODEL_KEY>`：豆包模型 key，示例 `person-deepseek-v4-1-flash-261017`。
- `<PORT>`：插件 host webserver 端口。
- `<BROWSER_BIN>`：Edge 或 Chrome 的可执行文件路径。

## 硬约束

- 所有 HTTP 只走 `127.0.0.1`；不把端口暴露到公网。
- Cookie、登录态、API Key 只留在本机；不写进日志、文档、聊天记录。
- 遇到验证码或 `710022004` 时停下，请人处理；不尝试绕过。
- 不直接改 Orca 的设置文件或数据库；dsh 开关由人在界面里点。
- 不执行 `dsh plugin --profile desktop ...`；`desktop` profile 由 DSH 桌面 App 独占。
- 不在验证到真实回复之前报告成功。
- 工具调用按提示词模拟处理；不按原生 function calling 做承诺。

## 预检

逐条执行，全部满足再动手：

```bash
dsh --version
dsh-tui --version
ls ~/.dsh/profiles
<ORCA> status --json
ls /Applications | grep -iE "Chrome|Edge"
<ORCA> agent installed --json
```

**Gate：**

- `dsh --version` 在 `0.2.0` 到 `0.3.0` 之前（插件支持 `0.1.7-rc.1` 起，Orca 要求 `0.2.0` 起）。
- `~/.dsh/profiles` 里有 `dsh-tui`。
- Orca runtime 已运行。
- 至少有一个 Chromium 浏览器。
- `agent installed` 的列表里有 `dsh`。

如果 dsh 不在列表里：停下来，请人在 Orca 设置 → Agent 列表里启用 DeepSeek Harness；不要改设置数据库。

## Step 1：下载并校验插件

```bash
mkdir -p ~/.dsh/vendor
gh release download v<VERSION> \
  -R Chsw-CC/dsh-connect-doubao-plus \
  -p "dsh-connect-doubao-plus-<VERSION>.tgz" \
  -D ~/.dsh/vendor
shasum -a 256 ~/.dsh/vendor/dsh-connect-doubao-plus-<VERSION>.tgz
```

**Gate：** SHA-256 与 Release 资产页的 digest 一致。

下载失败就报告；不要退回到 npm 的旧版本。

## Step 2：备份 profile

```bash
mkdir -p ~/.dsh/backup
cp ~/.dsh/profiles/dsh-tui/package.json ~/.dsh/backup/dsh-tui-package.pre-doubao.json
cp ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml ~/.dsh/backup/dsh-tui-pnpm-lock.pre-doubao.yaml
```

**Gate：** 两个备份文件存在且非空。

## Step 3：安装到 dsh-tui

```bash
dsh plugin --profile dsh-tui add ~/.dsh/vendor/dsh-connect-doubao-plus-<VERSION>.tgz
dsh plugin --profile dsh-tui list
```

**Gate：**

- `list` 里有 `dsh-connect-doubao-plus@<VERSION>`。
- `~/.dsh/profiles/dsh-tui/package.json` 的 `dsh.profile.bundles` 里有 `dsh-connect-doubao-plus`。

peer dependency 警告是正常的；不要通过降级 DSH 或删插件来“修”它。

## Step 4：用指定浏览器重启 TUI

如果 TUI 正在运行，先发 `/exit` 退出。

```bash
export DSH_DOUBAO_CHROME="<BROWSER_BIN>"
dsh-tui .
```

找 host 进程和端口：

```bash
ps -axo pid,command | grep "dsh-adapter/host-entry.js" | grep -v grep
lsof -nP -iTCP -sTCP:LISTEN -a -p <PID>
```

逐个端口探测，返回 `200` 且 JSON 含 `signedIn` 的就是插件端口：

```bash
curl -s http://127.0.0.1:<PORT>/plugins/dsh-connect-doubao-plus/auth
```

**Gate：** 路由返回 `200`，JSON 里有 `signedIn`。

## Step 5：扫码登录

```bash
curl -s -X POST \
  -H 'Content-Type: application/json' \
  -H 'x-dsh-doubao-write: 1' \
  -d '{"action":"login"}' \
  http://127.0.0.1:<PORT>/plugins/dsh-connect-doubao-plus/auth
```

这条请求会一直挂到扫码完成。不要加短超时；超时会让浏览器窗口关掉。

请人在新开的浏览器窗口用豆包 App 扫码。

**Gate：** 返回 `{"ok":true,"signedIn":true,...}`。

失败分支：

- 请求超时、窗口关闭：重新触发 Step 5。
- 出现滑块/验证码：停下，请人完成验证，再重新触发。
- 登录后仍 `signedIn:false`：重新扫码；确认浏览器真的登录成功。

## Step 6：doctor + probe

```bash
dsh plugin --profile dsh-tui exec dsh-connect-doubao-plus doctor
dsh plugin --profile dsh-tui exec dsh-connect-doubao-plus probe \
  --model <MODEL_KEY> \
  --thinking low \
  --prompt "用一句话确认你能正常回复" \
  --json
```

**Gate：**

- doctor 显示已登录、凭据和额度可读。
- probe 返回 `"ok": true` 且 `text` 非空。

注意：doctor 和 probe 都会产生真实调用，消耗账号额度。汇报时说明已经消耗。

## Step 7：在 TUI 里选模型

1. 输入 `/model`，回车。
2. `Tab` / `Shift+Tab` 切到「豆包（Doubao）」。
3. `↑` / `↓` 选目标模型，回车。
4. 底栏应显示 `<MODEL_KEY>`。
5. 发一句话，等回复。

**Gate：** 底栏显示正确的 model key，并收到一条真实回复。

陷阱：`/models` 不是 TUI 命令，会被当成聊天内容；命令是 `/model`。

## Step 7b：确认默认模型持久化

```bash
cat ~/.dsh-tui/model.json
```

**Gate：** 输出 `{"provider":"doubao","model":"<MODEL_KEY>"}`。

`/model` 的选择保存在这个文件，启动 TUI 和 `/new` 时复用；它优先于 profile 里的 `provider`/`model` 对。Orca 的 dsh 终端「参数」留空；不要把 `--provider` / `--model` 传给 `dsh-tui`，那是 `dst run` 的参数。

Orca 的 dsh 聊天（`acp` profile）不读这个文件；聊天模型由 Orca 的模型选择器或 `agent launch --model` 决定。

## Step 8：安装到 acp（Orca 聊天）

```bash
dsh plugin --profile acp add ~/.dsh/vendor/dsh-connect-doubao-plus-<VERSION>.tgz
dsh --dump-config --profile acp | grep -i doubao
```

**Gate：** 配置里出现 `dsh-connect-doubao-plus`。

acp profile 没有 Web 设置卡片；只要求 provider 注册成功，不要求卡片可见。

## Step 9：请人启用 Orca 的 dsh

请人在 Orca 设置 → Agent 列表里打开 DeepSeek Harness。

```bash
<ORCA> agent installed --json
```

**Gate：** 列表里有 `dsh`。

## Step 10：确认 Orca 模型目录

```bash
<ORCA> agent models --agent dsh --json
```

**Gate：** 出现 `id` 以 `["doubao"` 开头的条目，且包含 `<MODEL_KEY>`。

如果目录里没有豆包：

1. 确认 Step 8 的 acp profile 里有插件。
2. 新开一个 dsh 会话，让 Orca 重新探测。
3. 仍没有就报告，不要改 Orca 内部设置。

## Step 11：在 Orca 聊天里验证

```bash
<ORCA> agent launch --agent dsh --surface chat \
  --model '["doubao","<MODEL_KEY>"]' \
  --prompt "用一句话确认你能在 Orca 聊天里正常回复" --json
<ORCA> agent read <session-id> --json
```

**Gate：** `agent read` 里有 assistant 的回复文本，且 `state` 为 `done`。

model id 是 JSON 数组字符串，必须原样引用。

## 回滚

```bash
dsh plugin --profile dsh-tui remove dsh-connect-doubao-plus
dsh plugin --profile acp remove dsh-connect-doubao-plus
```

依赖被改坏时：

```bash
cp ~/.dsh/backup/dsh-tui-package.pre-doubao.json ~/.dsh/profiles/dsh-tui/package.json
cp ~/.dsh/backup/dsh-tui-pnpm-lock.pre-doubao.yaml ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml
```

原版 `dsh-connect-doubao` 在 `desktop` profile 里，只能由人在 DSH 桌面 App 的插件管理里卸载；不要用 CLI 动 desktop profile。

## 汇报格式

完成后按以下格式汇报：

1. 通过的 gate：Step 1–11 中哪些完成。
2. 实际命令和关键输出（脱敏）。
3. 真人完成的操作：扫码、Orca 开关、旧插件卸载。
4. 未验证的部分：工具调用稳定性、长任务、额度耗尽换号等。
5. 未通过或跳过的步骤，附原始错误。

没有收到真实 assistant 回复时，不报告“接入成功”。

## 参考

- `references/architecture.md`：Orca / DSH / profile / provider / ACP / 工具模拟的关系与术语。
- `references/troubleshooting.md`：失败分支、风控、额度、旧插件、安全边界。
- `references/full-tutorial.md`：完整的中文步骤版，适合给人看。
