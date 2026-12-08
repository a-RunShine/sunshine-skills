# 诊断

诊断默认只读。先收集证据，再提出修复；没有用户确认，不改配置、不重启进程、不删文件。

## 诊断循环

1. 确认症状：哪个界面、什么操作、什么时候开始、是否刚改过东西。
2. 找最小可区分证据：进程启动时间、目录数量、登录态、日志、错误码。
3. 提出假设，用一个检查区分它。
4. 找到根因，给出修复方案和回滚方式。
5. 用户确认后再执行；执行后按 Gate 验证。

## 速查表

| 症状 | 先查 | 常见根因 | 修复 |
|---|---|---|---|
| Orca 里没有 dsh | `orca agent installed` | Agent 开关没开 | 人在 Orca 设置里启用 DeepSeek Harness |
| 有 dsh 但没有豆包 | `dsh --dump-config --profile acp \| grep doubao` | 插件没装进 acp profile | 按 `install.md` 装进 acp |
| TUI 有豆包，Orca 聊天没有 | `scripts/catalog-diff.sh` | acp 进程启动早，缓存旧目录 | 重启聊天侧，见下文 |
| TUI 和聊天数量不一样 | 同上 | 可能是单 provider 标签 vs 全 provider 平铺；也可能是目录过期 | 先对齐比较口径，再查进程启动时间 |
| 登录失败 / `signedIn:false` | `curl .../auth` | 登录态过期、浏览器没登录成功 | 重新扫码 |
| 扫码窗口很快关闭 | 登录请求的 curl | 请求超时导致窗口关闭 | 重新触发，保持请求存活 |
| `710022004` | 登录/对话响应 | 风控或验证码 | 停下，请人处理；不绕过 |
| 额度不可用 / 429 | `doctor` 的 quota | 额度耗尽、账号被限 | 换账号/等重置；不要高频重试 |
| 工具调用重复、格式漂移 | 对话记录 | 提示词模拟工具调用 | 缩小任务、设步数上限；不要按原生 tool calling 预期 |
| profile 启动失败 | `dsh --dump-config`，`~/.dsh/logs/` | 插件依赖/补丁/版本不兼容 | 备份后修复或回滚，见 `upgrade.md` |
| 插件端口 401/404 | 端口是否正确 | 探到了别的 host 端口 | 用 `scripts/find-plugin-port.sh` |
| Orca 聊天断开 | `ps` 看 acp 进程 | 进程被停/崩溃 | 新开聊天，必要时重启 |

## 重点：TUI 与 Orca 聊天的豆包模型数量不一致

这是最常见、也最容易误判的一类。先分清两层：

1. **比较口径**：TUI 的截图往往是「豆包 (Doubao)」单个 provider 标签；Orca 聊天是**所有 provider 平铺**。先只比豆包 provider 的数量，不要把 TUI 的豆包数量直接和聊天的总数比。
2. **目录来源**：
   - TUI 的 `/model` 是插件自己的选择器，读实时菜单缓存 `~/.dsh/doubao-models-http.json`。
   - Orca 聊天读的是 `dsh --profile acp` 进程启动时注册的模型列表。这个进程是长生命周期的，启动后不会自动重读文件。

### 证据

```bash
# 实时菜单缓存有几条，什么时候抓的
python3 - <<'PY'
import json, datetime, os
p = os.path.expanduser('~/.dsh/doubao-models-http.json')
d=json.load(open(p))
print('entries', len(d.get('entries', [])))
print('fetchedAt', datetime.datetime.fromtimestamp(d.get('fetchedAt',0)/1000))
PY

# acp 进程什么时候启动
ps -axo pid,lstart,command | grep -- "--profile acp" | grep -v grep

# TUI 插件目录与 Orca 聊天目录对比
bash scripts/catalog-diff.sh

# Orca 的目录元数据
orca agent models --agent dsh --json
```

判据：

- 如果 `fetchedAt` 晚于 acp 进程的 `lstart`，acp 很可能只加载了旧目录。
- 如果 `catalog-diff.sh` 显示 TUI 数量明显大于 Orca，且 acp 进程启动早于缓存刷新，基本可以确认是进程缓存问题。

### 修复

让 acp 进程重新加载目录：

1. 关掉所有 DeepSeek Harness Chat 标签页（包括其他工作区里的 dsh 聊天）。
2. 确认没有 `--profile acp` 进程：

```bash
ps -axo pid,command | grep -- "--profile acp" | grep -v grep
```

3. 新开一个 dsh 聊天；它会启动新的 acp 进程并重新读缓存。
4. 验证：

```bash
orca agent models --agent dsh --json
bash scripts/catalog-diff.sh
```

预期：豆包模型数量变成实时缓存的条数 + 生图别名；Orca 聊天的模型选择器能看到 `person-*` 模型。

如果重启后仍然是旧数量，说明 acp profile 里的插件没有读实时目录，按 `troubleshooting.md` 的“acp 目录仍然过期”继续查，不要反复重启。

## 其他常见问题

### 登录态

```bash
curl -s http://127.0.0.1:<PORT>/plugins/dsh-connect-doubao-plus/auth
```

- `signedIn:true`：登录有效。
- `signedIn:false`：重新扫码；确认浏览器真的完成了登录。
- 登录态默认约 30 天；过期后重扫。

### 风控

`710022004` 或验证码：插件可能自动改走官方页面；仍不行就请人处理。不要尝试绕过。

### 额度

`doctor` 会显示额度；`probe` 和 `doctor` 都会产生真实调用。额度耗尽时换账号或等重置，不要高频重试。

### 工具调用

豆包没有原生 function calling，插件用提示词模拟。重复调用、格式漂移是已知失败模式；先缩小任务，不要按 Claude Code 的稳定性预期。

### Profile / 启动失败

```bash
dsh --profile dsh-tui --dump-config > /tmp/dsh-tui-effective.yml
dsh --profile acp --dump-config > /tmp/acp-effective.yml
ls -la ~/.dsh/logs/
```

先看 `--dump-config` 里哪一层报错，再看 `~/.dsh/logs/startup-*.log`。修复前备份；不要直接删整个 `~/.dsh`。

## Gate

诊断完成必须满足：

- 症状、证据、根因三件事能对上。
- 给出修复方案和回滚方式。
- 明确哪些是已实测、哪些是推断。
- 没有用户确认时，没有执行修改。

详细失败分支见 `troubleshooting.md`。
