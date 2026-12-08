> 这是给人看的长文教程，可能滞后；操作以 `SKILL.md` 和 `references/` 为准。

# 把豆包接入 Orca + DSH TUI（对外版）

> 写给想在自己的 Mac 上复现的人。
> 这是非官方接入，走豆包网页/客户端协议，不是火山方舟 API；会消耗你豆包账号里的真实额度。

## 这套方案能做什么

- 在 Orca 的 DSH 终端（`dsh-tui`）里选豆包模型。
- 在 Orca 的 dsh 聊天里选豆包模型。
- 豆包模型会作为一个叫 `doubao` 的 provider 出现，和 DeepSeek、WorkBuddy 等并列。
- 登录只需要扫码一次，登录态封存在本机，默认约 30 天。

## 适合谁

适合：

- 已经在用 Orca，想把豆包接进来当模型用。
- 有豆包账号和可用额度，接受非官方接入的风险。
- 主要做聊天、问答、读文件，不要求原生 function calling。

不适合：

- 需要稳定商用 API 或 SLA 的场景。
- 需要和 Claude Code 一样可靠的工具调用、自动改代码。
- Windows 用户：请用原版 `Wahwayhale/dsh-connect-doubao`，不要用本文的 fork。

## 原理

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

## 你需要准备

- 一台 Mac。
- Orca，且设置里能启用 DeepSeek Harness。
- DSH 已安装：`dsh --version` 有输出。插件支持 0.1.7-rc.1 到 0.3.0 之前的版本。
- 本机有 Chrome 或 Edge。
- 豆包账号能正常登录，且有可用额度。
- 能访问 GitHub Releases。

## 第一步：确认版本

```bash
dsh --version
dsh-tui --version
ls ~/.dsh/profiles
```

应该能看到 `dsh-tui`。`acp` 可以稍后由安装命令自动创建。

## 第二步：下载插件

用 macOS 支持的 fork：`Chsw-CC/dsh-connect-doubao-plus`。

从 Releases 下载 tarball（示例版本 0.24.1），放到固定目录：

```bash
mkdir -p ~/.dsh/vendor
gh release download v0.24.1 \
  -R Chsw-CC/dsh-connect-doubao-plus \
  -p 'dsh-connect-doubao-plus-0.24.1.tgz' \
  -D ~/.dsh/vendor
```

校验：

```bash
shasum -a 256 ~/.dsh/vendor/dsh-connect-doubao-plus-0.24.1.tgz
# f1146cbe2511c31f59e0e7b68b40e28d8876c33ef7f3a842ec309157b833f161
```

建议用 Release 的 tarball；npm 与 Release 可能不同步，以 Release 和你验证过的版本为准。

## 第三步：装进终端 profile

先备份：

```bash
mkdir -p ~/.dsh/backup
cp ~/.dsh/profiles/dsh-tui/package.json ~/.dsh/backup/dsh-tui-package.pre-doubao.json
cp ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml ~/.dsh/backup/dsh-tui-pnpm-lock.pre-doubao.yaml
```

安装：

```bash
dsh plugin --profile dsh-tui add ~/.dsh/vendor/dsh-connect-doubao-plus-0.24.1.tgz
```

检查 `~/.dsh/profiles/dsh-tui/package.json`：`dependencies` 和 `dsh.profile.bundles` 里都应该有 `dsh-connect-doubao-plus`。

## 第四步：重启 TUI 并登录

如果要用 Edge，先设环境变量：

```bash
export DSH_DOUBAO_CHROME="/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
```

然后重启 DSH TUI：

```bash
dsh-tui .
```

TUI 已经在跑的话，先 `/exit` 退出再重开；插件是启动时加载的。

找到这次 TUI 的 host 进程和端口：

```bash
ps -axo pid,command | grep "dsh-adapter/host-entry.js" | grep -v grep
lsof -nP -iTCP -sTCP:LISTEN -a -p <上面的 PID>
```

逐个端口探测，返回 `200` 且 JSON 里有 `signedIn` 的就是插件端口：

```bash
curl -s http://127.0.0.1:<端口>/plugins/dsh-connect-doubao-plus/auth
```

触发登录：

```bash
curl -s -X POST \
  -H 'Content-Type: application/json' \
  -H 'x-dsh-doubao-write: 1' \
  -d '{"action":"login"}' \
  http://127.0.0.1:<端口>/plugins/dsh-connect-doubao-plus/auth
```

这条命令会一直挂着等扫码，不要让它超时；超时后 Edge 窗口会关掉。去新开的 Edge 窗口用手机豆包 App 扫码。登录成功后命令返回：

```json
{"ok":true,"signedIn":true,"daysLeft":30}
```

如果你用的是 DSH 桌面版或网页版，也可以直接在豆包设置卡片里点「重新登录」，效果一样。

## 第五步：验证终端

先跑体检。注意：它会做一次真实请求，消耗少量额度：

```bash
dsh plugin --profile dsh-tui exec dsh-connect-doubao-plus doctor
```

再用 DeepSeek V4.1 Flash 做一次真实调用：

```bash
dsh plugin --profile dsh-tui exec dsh-connect-doubao-plus probe \
  --model person-deepseek-v4-1-flash-261017 \
  --thinking low \
  --prompt "用一句话确认你能正常回复" \
  --json
```

看到 `"ok": true` 并有 `text` 就说明链路通了。

在 TUI 里选模型：

1. 输入 `/model`，回车。
2. 用 `Tab` / `Shift+Tab` 切到「豆包（Doubao）」。
3. 用 `↑` / `↓` 选 **DeepSeek V4.1 Flash**，回车。
4. 底栏显示 `person-deepseek-v4-1-flash-261017`。
5. 发一句话，确认能收到回复。

### 怎么让它默认就用这个模型

在 TUI 里用 `/model` 选一次就行。选择会写进：

`~/.dsh-tui/model.json`

以后每次启动 TUI 和 `/new` 都会复用它，而且这个选择比 profile 里写的默认模型优先。所以 Orca 的 dsh 终端配置里，「参数」留空即可，不要填 `--model`——那是 `dsh-tui run`（无界面单次运行）的参数，不是 TUI 启动器的参数。

Orca 的 dsh **聊天**不走这个文件；聊天按 Orca 的模型选择器或启动参数选模型。

## 第六步：装进 Orca 聊天

Orca 的 dsh 聊天启动时用的是 `acp` profile：

```bash
dsh plugin --profile acp add ~/.dsh/vendor/dsh-connect-doubao-plus-0.24.1.tgz
```

确认插件已经进入配置：

```bash
dsh --dump-config --profile acp | grep -i doubao
```

然后在 Orca 设置里启用 **DeepSeek Harness**。这个开关只能在界面里点，命令行没有。

验证：

```bash
orca agent installed --json
orca agent models --agent dsh --json
```

`agent models` 里应该出现类似：

```json
{"id": "[\"doubao\",\"person-deepseek-v4-1-flash-261017\"]", "label": "DeepSeek V4.1 Flash"}
```

启动一个 Orca dsh 聊天：

```bash
orca agent launch --agent dsh --surface chat \
  --model '["doubao","person-deepseek-v4-1-flash-261017"]' \
  --prompt "用一句话确认你能在 Orca 聊天里正常回复" --json
```

用返回的 session ID 读取回复：

```bash
orca agent read <session-id> --json
```

看到 assistant 的回复就成功了。

## 常见问题

**扫码窗口几分钟就关了**
触发登录的请求超时了。重新触发，并让请求一直挂着；不要用 `curl -m 300` 这类短超时。

**登录后还是 `signedIn: false`**
确认 Edge 里真的登录成功；必要时重新点「重新登录」再扫一次。登录态过期后要重扫。

**Orca 里没有 dsh**
设置里的 DeepSeek Harness 开关没开。

**Orca 模型列表没有豆包**
插件没装进 `acp` profile，或 Orca 没重新探测。确认 `dsh --dump-config --profile acp | grep doubao`，再新开一个 dsh 会话。

**TUI 里 `/models` 被当成聊天内容**
命令是 `/model`（单数），`/models` 不是 TUI 命令。

**怎么让它默认就用这个模型**
在 TUI 里用 `/model` 选一次，选择会写进 `~/.dsh-tui/model.json`，以后启动和 `/new` 都用它。Orca 的 dsh 终端「参数」留空即可，不要填 `--model`；Orca 聊天不走这个文件。

**Orca 聊天的默认模型怎么改**
聊天默认在 `~/.dsh/profiles/acp/cordis.patch.yml` 的 `agent-default-model`。写入 `provider: doubao` / `model: person-deepseek-v4-1-flash-261017`，关掉所有 dsh 聊天标签、新开聊天。验证用 `dsh --profile acp --dump-config | grep -A4 agent-default-model`。如果 Orca 界面记住了上次选择，以 picker 为准。

**聊天里没有推理强度控件**
新模型（`person-*`）的 `effortsKnown` 可能是 `false`，表示 Orca 还没确认档位，不是模型不支持。在已有聊天里把模型切走再切回、新开该模型聊天，或确认后用 `--effort` 启动；不保证零消耗，以实际用量为准。

**工具调用稳不稳**
豆包没有原生 function calling，插件用提示词模拟：把工具清单写进提示词，再解析回 `tool_calls`。聊天、问答、读文件相对稳；自动改代码可能重复调用或格式漂移，先拿小任务试。

**遇到风控 `710022004`**
插件会尝试改走官方页面；仍不行就在浏览器里人工过滑块。不要尝试绕过验证码。

## 风险

- 非官方接口，违反豆包用户协议，可能限流、风控或封号；仅个人自用。
- 每次调用消耗你账号的真实额度，按上游倍率扣费。
- macOS 支持来自 fork，验证只到扫码、鉴权、额度、真实对话，不代表长期稳定。
- 登录态和浏览器配置在本机；不要把 Cookie、密钥、登录态文件发给别人。
- 插件本地路由只监听 `127.0.0.1`；不要把端口暴露到公网。
- 工具模拟不是原生 function calling，复杂编码任务不要指望和 Claude Code 一样稳。

## 卸载

从两个 profile 移除：

```bash
dsh plugin --profile dsh-tui remove dsh-connect-doubao-plus
dsh plugin --profile acp remove dsh-connect-doubao-plus
```

如果依赖被改坏，用备份恢复：

```bash
cp ~/.dsh/backup/dsh-tui-package.pre-doubao.json ~/.dsh/profiles/dsh-tui/package.json
cp ~/.dsh/backup/dsh-tui-pnpm-lock.pre-doubao.yaml ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml
```

原版 `dsh-connect-doubao`（Windows-only）在 `desktop` profile 里。命令行删不了，需要在 DSH 桌面 App 的插件管理里卸载；注意别和 Plus 版搞混。

## 术语

- **Orca**：管理 agent、终端和工作区的桌面应用。
- **DSH（DeepSeek Harness）**：agent 框架/CLI；`dsh` 是引擎，`dsh-tui` 是终端界面。
- **profile**：DSH 的一套配置和插件集合，放在 `~/.dsh/profiles/<名字>`。
- **provider**：DSH 里的模型来源，本方案注册的是 `doubao`。
- **model key**：豆包内部的模型标识，例如 `person-deepseek-v4-1-flash-261017`。
- **ACP**：Agent Client Protocol，Orca 聊天和 DSH 之间的接口。
- **工具模拟**：把工具清单写进提示词，模型输出特定格式，再解析成 `tool_calls`；不是原生 function calling。

## 验证说明

本文的步骤在一台 macOS 机器上实际跑通过：安装、扫码登录、`doctor`、`probe`、DSH TUI 选模型并收到回复、Orca 识别 dsh、Orca 聊天收到回复。

没有验证：工具调用的长期稳定性、长任务、额度耗尽/自动换号、Windows 与 Linux、原版插件的卸载。
