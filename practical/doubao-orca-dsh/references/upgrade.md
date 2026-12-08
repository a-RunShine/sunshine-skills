# 升级与回滚

升级分三类：插件升级、DSH 升级、Orca 升级。三类都要先备份、先预检，再改；改完按 Gate 验证，失败就回滚。实测版本和兼容范围见 `versions.md`；npm 与 Release 可能不同步，以 Release 和你验证过的版本为准。

## 升级前预检

```bash
bash scripts/preflight.sh
bash scripts/backup-profile.sh
```

记录当前版本：

```bash
dsh --version
dsh-tui --version
dsh plugin --profile dsh-tui list
dsh plugin --profile acp list
```

记录当前模型目录：

```bash
bash scripts/catalog-diff.sh
orca agent models --agent dsh --json
```

**Gate：** 预检通过，备份存在，当前版本和目录数量已记录。

## 插件升级

### 1. 看兼容范围

在 Release / npm 页面确认：

- 插件版本。
- DSH 兼容范围（peer 依赖，通常 `>=0.1.7-rc.1 <0.3.0-0`）。
- 是否要求新的 DSH / Orca。

不满足兼容范围就停，不要硬装。跨越主版本（例如 0.24.1 → 1.x）时，本 Skill 没有验证过，先按预检和小范围试用。

### 2. 下载并校验

```bash
gh release download v<NEW_VERSION> \
  -R Chsw-CC/dsh-connect-doubao-plus \
  -p "dsh-connect-doubao-plus-<NEW_VERSION>.tgz" \
  -D ~/.dsh/vendor
shasum -a 256 ~/.dsh/vendor/dsh-connect-doubao-plus-<NEW_VERSION>.tgz
```

**Gate：** SHA-256 与 Release digest 一致。

### 3. 安装到两个 profile

```bash
dsh plugin --profile dsh-tui add ~/.dsh/vendor/dsh-connect-doubao-plus-<NEW_VERSION>.tgz
dsh plugin --profile acp add ~/.dsh/vendor/dsh-connect-doubao-plus-<NEW_VERSION>.tgz
```

**Gate：**

- 两个 profile 的 `package.json` 里版本都是新版本。
- `dsh --dump-config --profile acp | grep doubao` 仍然能看到插件。

### 4. 重启并验证

- TUI：`/exit` 后重开 `dsh-tui .`；`/model` 选豆包并收到回复。
- Orca 聊天：按 `catalog-lifecycle.md` 关掉所有 dsh 聊天标签、确认没有 acp 进程，再新开聊天。

```bash
bash scripts/catalog-diff.sh
orca agent models --agent dsh --json
orca agent launch --agent dsh --surface chat \
  --model '["doubao","person-deepseek-v4-1-flash-261017"]' \
  --prompt "升级后确认你能回复" --json
orca agent read <session-id> --json
```

**Gate：** TUI 和 Orca 聊天各收到一次真实回复；目录数量与预期一致。

### 5. 回滚

保留旧版本 tarball 在 `~/.dsh/vendor/`。回滚：

```bash
dsh plugin --profile dsh-tui add ~/.dsh/vendor/dsh-connect-doubao-plus-<OLD_VERSION>.tgz
dsh plugin --profile acp add ~/.dsh/vendor/dsh-connect-doubao-plus-<OLD_VERSION>.tgz
```

或者恢复备份：

```bash
cp ~/.dsh/backup/<时间>/dsh-tui/package.json ~/.dsh/profiles/dsh-tui/package.json
cp ~/.dsh/backup/<时间>/dsh-tui/pnpm-lock.yaml ~/.dsh/profiles/dsh-tui/pnpm-lock.yaml
cp ~/.dsh/backup/<时间>/acp/package.json ~/.dsh/profiles/acp/package.json
cp ~/.dsh/backup/<时间>/acp/pnpm-lock.yaml ~/.dsh/profiles/acp/pnpm-lock.yaml
```

恢复后重启两个 profile，按 Gate 验证。**Gate：** 旧版本能回复，登录态仍然有效。

## DSH 升级

1. 记录当前 DSH 版本和插件 peer 范围。
2. 看插件 Release 是否声明支持新 DSH。
3. 升级 DSH。
4. `dsh --profile dsh-tui --dump-config` 和 `dsh --profile acp --dump-config` 是否还能组成。
5. 重启 TUI 和聊天侧，按 Gate 验证。
6. 不兼容就回滚 DSH，或回滚插件到兼容版本。

注意：DSH 升级可能重写 profile 的依赖解析；升级前备份。

## Orca 升级

1. 确认新版本仍然支持 DSH agent（`orca agent installed` 里有 `dsh`）。
2. 确认 ACP 聊天仍能启动。
3. 升级后重新启用/确认 DeepSeek Harness 开关。
4. 关掉旧聊天标签，新开聊天，验证目录和回复。
5. 如果 Orca 不再支持 dsh，保留 TUI 侧，报告聊天侧不可用。

## 回滚原则

- 先回滚最近一次变更，不要同时回滚多个层。
- 插件回滚优先用旧 tarball；profile 坏了再用备份。
- 回滚后必须验证：登录态、目录数量、真实回复。
- 不在没有备份的情况下删 profile 或 `~/.dsh`。

## Gate

升级完成必须满足：

- 新版本在两个 profile 里都安装成功。
- TUI 和 Orca 聊天各收到真实回复。
- 旧版本回滚路径存在且已验证（至少确认旧 tarball/备份还在）。
- 汇报里写明新版本、验证结果、回滚位置。
