# 安装 / 重装

适用：macOS，Orca 已安装，DSH 已安装，豆包账号有可用额度。非官方接入，先按 `SKILL.md` 的“先确认”取得用户同意。

本文件是 macOS + Orca 的实测路径；Linux/Windows 的 DSH 侧可能可用，但 Orca 聊天和插件行为未验证。实测版本见 `versions.md`。

## 目标

- `dsh-tui` profile 出现「豆包（Doubao）」provider。
- `acp` profile 也装上同一插件，Orca 聊天能选豆包。
- 两处各收到一次真实回复。

## 占位符

- `<ORCA>`：`orca` CLI，或 `/Applications/Orca.app/Contents/Resources/bin/orca`。
- `<VERSION>`：插件版本，示例 `0.24.1`。
- `<MODEL_KEY>`：豆包模型 key，示例 `person-deepseek-v4-1-flash-261017`。
- `<PORT>`：插件 host webserver 端口。
- `<BROWSER_BIN>`：Edge 或 Chrome 的可执行文件路径。

## 预检

```bash
bash scripts/preflight.sh
```

**Gate：**

- `dsh --version` 在 `0.2.0` 到 `0.3.0` 之前（插件支持 `0.1.7-rc.1` 起，Orca 要求 `0.2.0` 起）。
- `~/.dsh/profiles` 里有 `dsh-tui`。
- Orca runtime 已运行。
- 至少有一个 Chromium 浏览器。
- `orca agent installed` 列表里有 `dsh`。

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

下载失败就报告；不要退回到 npm 上的未验证版本。npm 与 GitHub Release 可能不同步（可能落后也可能超前），以 Release tarball 和你验证过的版本为准。

## Step 2：备份 profile

```bash
bash scripts/backup-profile.sh
```

**Gate：** `dsh-tui` 的备份文件必须存在；`acp` 存在则一并备份（首次安装时 `acp` 可能还没初始化）。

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

或者直接：

```bash
bash scripts/find-plugin-port.sh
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

注意：第一次启动的 acp 进程只加载当时能读到的模型目录。实时菜单更新后，需要重启聊天侧才能看到新模型，见 `catalog-lifecycle.md`。

## Step 11：在 Orca 聊天里验证

```bash
<ORCA> agent launch --agent dsh --surface chat \
  --model '["doubao","<MODEL_KEY>"]' \
  --prompt "用一句话确认你能在 Orca 聊天里正常回复" --json
<ORCA> agent read <session-id> --json
```

**Gate：** `agent read` 里有 assistant 的回复文本，且 `state` 为 `done`。

model id 是 JSON 数组字符串，必须原样引用。

## 重装

已经装过、但依赖或 profile 状态乱了时，走一次干净重装：

1. 记录当前版本并备份：

```bash
dsh plugin --profile dsh-tui list
dsh plugin --profile acp list
bash scripts/backup-profile.sh
```

2. 关掉 TUI 和所有 dsh 聊天标签，确认没有 `--profile acp` 进程。
3. 从两个 profile 移除：

```bash
dsh plugin --profile dsh-tui remove dsh-connect-doubao-plus
dsh plugin --profile acp remove dsh-connect-doubao-plus
```

4. 确认两个 `package.json` 的 `dsh.profile.bundles` 里都没有插件。
5. 按 Step 3 / Step 8 重新安装；然后重启 TUI 和聊天侧。
6. 按 Step 10 / Step 11 验证目录和真实回复。

只换版本、依赖没有坏时，也可以直接 `add` 新 tarball 覆盖；但先备份。不要删除 `~/.dsh/doubao-*` 登录态，除非用户明确要求重新登录。

## 完成

按 `SKILL.md` 的汇报格式输出。没有收到真实 assistant 回复时，不报告安装成功。
