# ChillEast CLI — AI Agent 下载、安装与使用指南

本文档专门写给需要自主下载、安装、配置并调用 `chilleast` 的 **AI Agent**（如 Claude Code、Antigravity、Codex、OpenClaw 等）阅读。

---

## 1. 先检查是否已安装

在下载前，先检查环境中是否已经有可用的 `chilleast`：

```bash
command -v chilleast && chilleast doctor
```

如果 `chilleast doctor` 返回退出码 `0` 且输出 `{"ok": true, ...}`，可直接跳到 [第 3 节（非交互认证）](#3-非交互认证)。

---

## 2. 下载与安装

### 方式 A：直接下载预编译原生二进制（推荐，无需 Dart SDK）

每个 Release 都会在 GitHub Releases（`https://github.com/SoilZhu/chilleast-cli/releases/latest`）发布三端单文件可执行程序，下载解压即可运行：

#### Linux (`x86_64`)

```bash
mkdir -p ~/.local/bin /tmp/chilleast-dl
curl -fsSL https://github.com/SoilZhu/chilleast-cli/releases/latest/download/chilleast-linux-x64.tar.gz \
  -o /tmp/chilleast-dl/chilleast.tar.gz
tar -xzf /tmp/chilleast-dl/chilleast.tar.gz -C /tmp/chilleast-dl
install -m 755 /tmp/chilleast-dl/chilleast ~/.local/bin/chilleast
rm -rf /tmp/chilleast-dl
```

#### macOS (`arm64` / Apple Silicon)

```bash
mkdir -p ~/.local/bin /tmp/chilleast-dl
curl -fsSL https://github.com/SoilZhu/chilleast-cli/releases/latest/download/chilleast-macos-arm64.tar.gz \
  -o /tmp/chilleast-dl/chilleast.tar.gz
tar -xzf /tmp/chilleast-dl/chilleast.tar.gz -C /tmp/chilleast-dl
install -m 755 /tmp/chilleast-dl/chilleast ~/.local/bin/chilleast
rm -rf /tmp/chilleast-dl
```

#### Windows (`x86_64`, PowerShell)

```powershell
New-Item -ItemType Directory -Force -Path "$env:LOCALAPPDATA\chilleast\bin" | Out-Null
Invoke-WebRequest -Uri "https://github.com/SoilZhu/chilleast-cli/releases/latest/download/chilleast-windows-x64.zip" `
  -OutFile "$env:TEMP\chilleast.zip"
Expand-Archive -Force "$env:TEMP\chilleast.zip" "$env:LOCALAPPDATA\chilleast\bin"
Remove-Item "$env:TEMP\chilleast.zip"
```

请确保 `~/.local/bin`（Linux/macOS）或 `%LOCALAPPDATA%\chilleast\bin`（Windows）在 `PATH` 中，或者直接使用二进制的完整路径调用。

### 方式 B：从源码编译（需 Dart SDK >= 3.6.0）

```bash
git clone https://github.com/SoilZhu/chilleast-cli.git
cd chilleast-cli
dart pub get
mkdir -p build
dart compile exe bin/chilleast.dart -o build/chilleast
```

### 验证安装

```bash
chilleast doctor
```

---

## 3. 非交互认证

`chilleast` 全程非交互运行，**绝不会**在 `stdin` 上阻塞等待输入密码。凭据按以下优先级自动解析：

1. **命令行参数**：`--username <学号> --password <密码>`（密码含 `!` 等特殊字符时请在 shell 中用单引号包裹）。
2. **环境变量**（推荐给 Agent 使用）：
   ```bash
   export CHILLEAST_USERNAME="<学号>"
   export CHILLEAST_PASSWORD="<密码>"
   ```
3. **系统 Keyring**：
   - Linux（`secret-tool`）：`service=chilleast`，`key=username` / `key=password`
   - macOS（`security`）：`-s chilleast.user` / `-s chilleast.password`，`-a default`

登录后的会话 Cookie 会自动持久化到 `~/.chilleast/session.json`（权限 `0600`），密码绝不会落盘。

常用认证检查命令：

```bash
chilleast auth status   # 仅检查本地会话与凭据状态，不发网络请求
chilleast auth whoami   # 向门户验证当前会话并返回身份信息
chilleast auth login    # 强制重新走 CAS / 门户登录
```

---

## 4. 命令发现（`schema`）

不要盲猜子命令或参数名。首次使用请先读取内置的机器可读 Schema：

```bash
chilleast schema            # 导出完整 Schema：全局参数、退出码与全部命令
chilleast schema library    # 按命令前缀过滤
```

`data.commands` 中的每一项都包含：
- `command`：完整调用路径（如 `scores list`）
- `risk`：`read` | `writeSafe` | `writeSensitive`
- `requiresConfirm`：为 `true` 时表示必须显式传入 `--confirm`
- `params`：带类型的参数列表

---

## 5. 输出契约与上下文节省

所有命令默认将单一 JSON 信封写入 `stdout`（诊断日志写入 `stderr`）：

- **成功**：`{"ok": true, "data": ..., "meta": {...}}`
- **失败**：`{"ok": false, "error": {"code": "...", "message": "...", "retryable": false, "hint": "..."}}`

查询列表类数据时，请优先使用裁剪与分页参数以节省上下文窗口：

```bash
chilleast --fields courseName,score,credit scores list
chilleast --limit 10 --offset 0 card transactions --begin 2026-12-01 --end 2026-12-07
```

---

## 6. 敏感写操作安全护栏

标记为 `risk = "writeSensitive"` 的命令（如 `electricity recharge`、`card recharge-*`、`leave submit`、`leave delete`、`repair cancel`、`library cancel`、`library sign-back`、`cloudisk delete`）在未传 `--confirm` 时会**拒绝执行**：

1. **先用 `--dry-run` 预览**（返回退出码 `0` 及 `data.dryRun = true`）：
   ```bash
   chilleast --dry-run electricity recharge --area 东区 --building 1栋 --room 101 --amount 20
   ```
2. **向用户确认意图后，再传 `--confirm` 真正执行**：
   ```bash
   chilleast --confirm electricity recharge --area 东区 --building 1栋 --room 101 --amount 20
   ```

---

## 7. 确定性退出码规范

| 退出码 | `error.code` | 含义与 Agent 处理建议 |
| --- | --- | --- |
| `0` | — | 成功，直接解析 `data`。 |
| `64` | `bad_request` / `confirm_required` | 参数错误或缺少 `--confirm`。修正参数或先向用户确认。 |
| `65` | `upstream_changed` | 上游学校页面或接口结构变更，通知用户，不要盲目重试。 |
| `69` | `network_failure` | 请求超时或校园网/VPN 不可达（`retryable: true`），可安全重试。 |
| `70` | `campus_error` / `internal_error` | 上游业务报错或内部异常。 |
| `77` | `unauthorized` | 账号密码错误、会话失效或触发验证码风控。 |
| `78` | `missing_credentials` | 未在参数、环境变量或 Keyring 中找到凭据，请提示用户提供。 |
