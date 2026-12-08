# 模型目录生命周期

这是「TUI 和 Orca 聊天模型数量不一致」的唯一权威说明。其他参考文件只指向这里，不重复整套排错步骤。

## 两类模型

1. **内置模型**：约 6 个基础项（快速、2.1 Turbo、2.1 Lite、2.1 Pro、自动、生图）。
2. **实时菜单**：豆包客户端的线上菜单，包含 `person-*` 第三方模型（DeepSeek、GLM、Kimi、Qwen、MiMo、MiniMax、Step 等）。

实时菜单缓存在：

`~/.dsh/doubao-models-http.json`

结构大致是 `{ fetchedAt, entries: [...] }`。

## 两个界面读的不是同一份

| 界面 | 读什么 | 什么时候读 |
|---|---|---|
| DSH TUI 的 `/model` | 插件自己的实时目录 | 打开选择器/触发刷新时 |
| Orca 聊天 | `dsh --profile acp` 进程启动时注册的模型列表 | 进程启动时；之后不自动重读 |

所以 TUI 可能有 21 个豆包模型（20 条实时菜单 + 生图别名），Orca 聊天只有 6 个（acp 进程启动早，缓存了内置列表）。

## 先对齐比较口径

- TUI 的 `/model` 有 provider 标签；截图往往停在「豆包 (Doubao)」单个标签。
- Orca 聊天是**所有 provider 平铺**，会混合 DeepSeek、豆包等。

只比豆包的 provider 数量，不要把 TUI 的豆包数量和聊天的总数比。

## 证据

```bash
bash scripts/catalog-diff.sh
```

它会打印两边的豆包模型集合差异。需要手工看缓存时间时：

```bash
python3 - <<'PY'
import json, datetime, os
p = os.path.expanduser('~/.dsh/doubao-models-http.json')
d = json.load(open(p))
print('entries', len(d.get('entries', [])))
print('fetchedAt', datetime.datetime.fromtimestamp(d.get('fetchedAt', 0) / 1000))
PY

ps -axo pid,lstart,command | grep -- "--profile acp" | grep -v grep
```

判据：`fetchedAt` 晚于 acp 进程的 `lstart`，说明 acp 启动时读的是旧目录，之后没有重读。

## 修复：让聊天侧重新加载

1. 关掉所有 DeepSeek Harness Chat 标签页（包括其他工作区的 dsh 聊天）。
2. 确认没有 `--profile acp` 进程：

```bash
ps -axo pid,command | grep -- "--profile acp" | grep -v grep
```

3. 新开一个 dsh 聊天；它会启动新的 acp 进程并重新读缓存。
4. 验证：

```bash
bash scripts/catalog-diff.sh
orca agent models --agent dsh --json
```

预期：两边的豆包模型集合一致（TUI 可能多一个生图别名；`catalog-diff.sh` 会按模型 key 比较，不会把别名算成缺失）。

## 重启后仍然过期

可能原因：

- acp profile 的插件没有读实时目录（例如没有 host webserver / 设置卡片，插件只在启动时注册内置列表）。
- `~/.dsh/doubao-models-http.json` 不是最新，或抓取失败。
- Orca 缓存了旧的模型目录（`origin live-session`），没有触发新探测。

处理顺序：

1. 确认 TUI 插件的 catalog 有实时模型（`scripts/catalog-diff.sh` 的 TUI 一侧）。
2. 确认缓存文件的 `entries` 数量。
3. 如果 TUI 有、acp 没有，且重启 acp 后仍然没有，记录证据并报告；这已经超出配置层，需要看插件在 acp 下的加载逻辑，不要继续反复重启。
4. 不要直接改 Orca 内部设置或数据库。

## 默认模型

TUI 的默认模型由 `~/.dsh-tui/model.json` 决定（`/model` 的持久选择），优先于 profile 里的 `provider`/`model` 对。Orca 聊天不读这个文件；聊天模型由 Orca 的模型选择器或 `agent launch --model` 决定。

## 维护建议

- 豆包菜单更新后：先确认缓存 `fetchedAt`，再重启聊天侧，不要只改文件。
- 只重启相关聊天标签；不要为了刷新目录重启整个 Orca。
- 如果 `catalog-diff.sh` 显示缺失，先看 acp 进程启动时间；不要直接判断“插件坏了”。
