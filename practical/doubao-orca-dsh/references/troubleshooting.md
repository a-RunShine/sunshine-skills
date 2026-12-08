# 失败分支与排错

本文件是 `diagnose.md` 的详细错误目录。先按 `diagnose.md` 的循环定位，再在这里查具体分支。

速查表见 `diagnose.md`；这里只列具体错误分支。

## 模型目录不一致

完整原理、证据和修复见 `catalog-lifecycle.md`；快速对比用 `scripts/catalog-diff.sh`。这里不再重复步骤。

## 登录窗口很快关闭

触发登录的 HTTP 请求一旦超时断开，插件会关掉浏览器窗口。重新发 POST，并让请求一直挂着；不要用 `curl -m 300` 这类短超时。

## 登录后仍是 `signedIn:false`

- 确认浏览器里真的完成了豆包登录（不是停在登录页）。
- 重新点「重新登录」再扫一次。
- 登录态默认约 30 天；过期后要重扫。
- 如果浏览器配置被清过，`~/.dsh/doubao-browser-profile` 可能需要重新走一次登录。

## Orca 里没有 dsh

Orca 设置 → Agent 列表 → 启用 DeepSeek Harness。命令行没有这个开关。

启用后：

```bash
orca agent installed --json
```

列表里应出现 `dsh`。

## Orca 模型列表没有豆包

按顺序检查：

1. `dsh --dump-config --profile acp | grep -i doubao` 是否有插件。
2. `~/.dsh/profiles/acp/package.json` 的 bundles 里是否有 `dsh-connect-doubao-plus`。
3. 新开一个 dsh 会话，让 Orca 重新探测。
4. 仍没有就报告；不要改 Orca 内部设置或数据库。

## TUI 里 `/models` 被当成聊天

命令是 `/model`（单数）。`/models` 不是 dsh-tui 的命令，会被当成提示词发给模型。

## 风控 `710022004`

插件会尝试改走官方页面；仍不行就请人在浏览器里完成滑块/验证码，再重新触发登录。不要尝试绕过验证码。

## 额度

`doctor` 和 `probe` 都会产生真实调用，消耗账号额度。`doctor` 会做一次连通性请求，不是纯只读。

汇报时说明已经消耗，不要写具体额度数字到公开文档。

## 工具调用

豆包没有原生 function calling。插件把工具清单写进提示词，再解析模型输出里的约定格式，转成 `tool_calls`。

- 聊天、问答、读文件相对稳。
- 自动改代码可能出现重复调用、格式漂移、绕过工具直接用自带搜索。
- 先拿小任务试；不要按 Claude Code 的稳定性预期。
- 危险操作要人工确认。

## 安装包路径

不要把 `file:` 依赖指向 `/tmp`。重启后 `/tmp` 可能被清掉，profile 的 `package.json` 会失效。把 tarball 放到固定目录，例如 `~/.dsh/vendor/`，再安装。

## npm 与 Release 不同步

npm 上的 `dsh-connect-doubao-plus` 与 GitHub Releases 可能不同步（可能落后也可能超前）。优先用 Release 的 tarball，并校验 SHA-256；以你验证过的版本为准。

## desktop profile

`desktop` profile 由 DSH 桌面 App 独占：

```bash
dsh plugin --profile desktop list
# error: profile "desktop" is managed exclusively by the Electron application
```

原版 `dsh-connect-doubao` 的卸载只能在 DSH 桌面 App 的插件管理里做。不要用 CLI 改 desktop profile。

## Profile / 启动失败

```bash
dsh --profile dsh-tui --dump-config > /tmp/dsh-tui-effective.yml
dsh --profile acp --dump-config > /tmp/acp-effective.yml
ls -la ~/.dsh/logs/
```

先看 `--dump-config` 里哪一层报错，再看 `~/.dsh/logs/startup-*.log`。修复前备份；不要直接删整个 `~/.dsh`。

## 安全边界

- 插件本地路由只监听 `127.0.0.1`；不要把端口转发到公网。
- 不要把 Cookie、登录态文件、API Key 发给别人或写进文档。
- 不要把 `~/.dsh/doubao-browser-profile` 或凭据文件提交到 Git。
- 登录态和浏览器配置只在本机使用。

## 回滚

```bash
dsh plugin --profile dsh-tui remove dsh-connect-doubao-plus
dsh plugin --profile acp remove dsh-connect-doubao-plus
```

依赖被改坏时，用安装前备份恢复：

```bash
cp ~/.dsh/backup/<时间>/dsh-tui/package.json ~/.dsh/profiles/dsh-tui/package.json
cp ~/.dsh/backup/<时间>/dsh-tui/pnpm-lock.yaml ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml
```
