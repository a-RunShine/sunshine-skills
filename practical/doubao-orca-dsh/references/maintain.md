# 维护

日常维护的目标：登录态有效、模型目录新鲜、两个 profile 一致、额度可见、出问题能回滚。维护动作分“只读检查”和“需要确认的变更”两类。

本文件是 macOS 路径；Linux/Windows 的 DSH 侧未验证。

## 维护节奏

| 频率 | 做什么 |
|---|---|
| 每次用完/出问题 | 跑 `scripts/preflight.sh`；看 `scripts/catalog-diff.sh` |
| 每周或感觉模型变少时 | 刷新 TUI 目录；重启聊天侧；对比数量 |
| 每 30 天左右 | 检查登录态；过期就重扫 |
| 升级插件/DSH/Orca 前 | 备份 profile；按 `upgrade.md` 预检 |
| 额度快用完时 | 查 `doctor` 的 quota；换账号或等重置 |

## 只读体检

```bash
bash scripts/preflight.sh
bash scripts/catalog-diff.sh
```

预检通过的标准：

- `dsh` / `dsh-tui` 版本在支持范围。
- `dsh-tui` 和 `acp` profile 里都有 `dsh-connect-doubao-plus`。
- Orca 识别 `dsh`。
- 登录态 `signedIn:true`。
- TUI 与 Orca 的豆包目录数量符合预期。

## 刷新模型目录

完整原理、证据和验证见 `catalog-lifecycle.md`。日常操作：

- TUI：打开 `/model`，切到「豆包 (Doubao)」，重新打开选择器或触发插件刷新。
- Orca 聊天：关掉所有 dsh 聊天标签 → 确认没有 `--profile acp` 进程 → 新开聊天 → 用 `scripts/catalog-diff.sh` 对比。
- 只在需要时重启相关聊天标签；缓存文件本身不会让聊天侧自动更新。

### 新模型首次使用

目录刷新后，新的 `person-*` 模型可能是 `effortsKnown:false`，聊天不显示推理强度控件。让用户在已有聊天里切走再切回、新开该模型聊天，或确认后用 `--effort` 启动；不要批量自动确认。细节见 `catalog-lifecycle.md` 的“推理强度档位发现”。

### 设置聊天默认模型

Orca 聊天的默认模型在 `~/.dsh/profiles/acp/cordis.patch.yml` 的 `agent-default-model`。改法、验证和注意事项见 `catalog-lifecycle.md` 的“默认模型 → Orca 聊天（acp）”。改前备份，改后关掉所有 dsh 聊天标签再新开。

### 通过 Orca orchestration 调度

Chat worker 会自动提交，并支持 `worker-start --model ... --effort medium`；TUI worker 的初始 spec 可能需要补一条 `send`，可用 `scripts/start-dsh-worker.sh` 兜底。完整步骤、证据和 Gate 见 `orchestration.md`。

## 登录态

```bash
curl -s http://127.0.0.1:<PORT>/plugins/dsh-connect-doubao-plus/auth
```

- `signedIn:true`：有效期见 `expiresAt` / `daysLeft`。
- 过期或 `false`：按 `install.md` 的 Step 5 重新扫码。
- 扫码窗口关闭：登录请求超时；重新触发并保持请求存活。
- 风控/验证码：请人处理，不绕过。

登录态和浏览器配置在 `~/.dsh/doubao-*` 和 `~/.dsh/doubao-browser-profile`。完整凭据清单和清理命令见 `security.md`；这些文件不要提交、不要分享。

## 额度与账号

```bash
dsh plugin --profile dsh-tui exec dsh-connect-doubao-plus doctor
```

- 看 `quota`：额度、重置时间、是否耗尽。
- 插件支持多账号和账号池；换号按插件设置卡片来。
- `doctor` 会做一次真实请求；不要把它当纯只读命令频繁跑。
- 额度耗尽时换账号或等重置，避免高频重试。

### 签到

签到领取真实奖励，先向用户确认。TUI 在运行时：

```bash
PORT=$(bash scripts/find-plugin-port.sh | head -1)
curl -s -X POST -H 'x-dsh-doubao-write: 1' -H 'accept: application/json' \
  "http://127.0.0.1:$PORT/plugins/dsh-connect-doubao-plus/checkin"
```

看返回的 `outcome`：

- `claimed`：今天领取成功。
- `already`：今天已领。
- `needs_login`：先重新扫码。

没有 TUI 时在插件的豆包设置卡片里点签到。签到只在用户明确要求时执行，不做自动批量签到。

## 备份

每次改 profile、升级、重装前：

```bash
bash scripts/backup-profile.sh
```

输出目录包含 `dsh-tui` / `acp` 的 `package.json`、`pnpm-lock.yaml`、`cordis.patch.yml`。备份不包含凭据和聊天记录。

恢复：

```bash
cp ~/.dsh/backup/<时间>/dsh-tui/package.json ~/.dsh/profiles/dsh-tui/package.json
cp ~/.dsh/backup/<时间>/dsh-tui/pnpm-lock.yaml ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml
# 需要时再恢复 cordis.patch.yml
```

恢复后重启对应 profile，并按 `diagnose.md` 验证。

## 日志与诊断

- DSH 启动失败：`~/.dsh/logs/startup-*.log`。
- TUI 重启记录：`~/.dsh-tui/restart.log`。
- 插件活动/额度：`~/.dsh/doubao-activity.json` 等。

分享日志前先脱敏：可能包含路径、插件错误、配置片段；不要直接发原始日志。

## 版本与升级节奏

- 插件用固定版本 tarball，放在 `~/.dsh/vendor/`；npm 与 Release 可能不同步，以 Release 和你验证过的版本为准。
- 升级前看 Release 的兼容范围；插件 peer 范围大致是 DSH `0.1.7-rc.1` 到 `<0.3.0`。
- DSH / Orca 升级后，先跑预检和 `catalog-diff.sh`，确认模型目录和登录态。
- 具体升级/回滚步骤见 `upgrade.md`。
- 实测版本与兼容范围见 `versions.md`。

## 清理

可以清理：

- `~/.dsh/vendor/` 里过期的 tarball。
- 不再使用的旧备份（保留最近几次）。
- 已经退出的 acp 进程（正常关闭聊天标签即可）。

不要清理：

- `~/.dsh/profiles/` 里正在用的 profile。
- 登录态/凭据文件，除非用户明确要求卸载。
- `~/.dsh/logs/` 里正在排查故障的日志。

## Gate

维护完成必须满足：

- `preflight.sh` 通过。
- 登录 `signedIn:true`。
- TUI 与 Orca 的豆包目录数量符合预期。
- 如果改了 profile，备份存在且回滚路径清楚。
- 汇报里说明哪些操作消耗了额度。
