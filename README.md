# 自在东湖 CLI

> **自在东湖** CLI ，基于纯 Dart 协议层 [`chilleast_core`](https://github.com/SoilZhu/chilleast_core) 构建。

---

# 下载

每个版本发布时会自动构建二进制，无需安装 Dart 环境，下载解压即用：

| 系统 | Release | 说明 |
| --- | --- | --- |
| Linux (x64) | [GitHub Release](https://github.com/SoilZhu/chilleast-cli/releases/latest) | `chilleast-linux-x64.tar.gz` |
| macOS (Apple Silicon) | [GitHub Release](https://github.com/SoilZhu/chilleast-cli/releases/latest) | `chilleast-macos-arm64.tar.gz` |
| Windows (x64) | [GitHub Release](https://github.com/SoilZhu/chilleast-cli/releases/latest) | `chilleast-windows-x64.zip` |

从源码编译：

```bash
dart pub get
dart compile exe bin/chilleast.dart -o build/chilleast
```

---

### 已支持能力：

- **认证与自检**：CAS / 信息门户登录、状态查看、环境自检（`doctor`）、全量命令自描述（`schema`）
- **教务与学习**：课程表（学期全量 / 单周原始数据）、课表调课规则同步、成绩与学期查询、考试安排、空教室查询与借用、作业列表、校园通知
- **图书馆**：座位预约（选座、快速匹配、签到、退座、取消）与 OPAC 馆藏检索、借阅查询、一键续借
- **校园生活**：校园卡信息与付款码、消费流水查询、微信/支付宝充值下单、宿舍信息、宿舍电费查询与充值
- **校务服务**：阳光服务（统计、列表、详情、提交）、后勤/网络报修、学工请假、学工问卷
- **云盘与同步**：超星云盘读写与双轨备份同步

---

# 快速上手

> **给 Agent 用？** 把 [docs/AGENT_GUIDE.md](docs/AGENT_GUIDE.md) 复制（或发链接）给你的 AI Agent（如 Claude Code、Antigravity、Codex、WorkBuddy 等），让它自己完成下载、安装、配置与调用。

### 1. 配好学号密码

```bash
# 方式一：环境变量
export CHILLEAST_USERNAME="你的学号"
export CHILLEAST_PASSWORD="你的密码"

# 方式二：存进系统 Keyring（Linux secret-tool / macOS security）
secret-tool store --label="ChillEast Username" service chilleast key username
secret-tool store --label="ChillEast Password" service chilleast key password
```

### 2. 日常使用示例

```bash
# 检查环境与登录状态
chilleast doctor
chilleast auth login
chilleast auth whoami

# 查课表 / 成绩 / 宿舍 / 空教室（加 --human 更适合人类使用）
chilleast --human timetable get
chilleast --fields courseName,score,credit scores list
chilleast dorm info
chilleast classrooms query --date 2026-12-07 --node 0102

# 查电费与图书馆
chilleast electricity balance --area 东区 --building 1栋 --room 101
chilleast library status

# 高风险操作先预览再确认
chilleast --dry-run electricity recharge --area 东区 --building 1栋 --room 101 --amount 20
chilleast --confirm electricity recharge --area 东区 --building 1栋 --room 101 --amount 20
```

---

# 本地开发与测试

```bash
dart pub get
dart analyze --fatal-infos
dart test
```

---

# 寻求帮助

- 邮件反馈：soilzhu80@gmail.com
- Telegram 上联系：@mintrainy
- Issue 反馈

---

# 开源协议与商标声明

- **源代码协议**：采用 [MIT License](LICENSE) 开源。
- **商标与名称限制**：MIT 协议仅授权源代码本身，**不授予**使用 **ChillEast**、**自在东湖** 等项目名称、Logo、标识或相关域名的权利。详见 [TRADEMARK.md](TRADEMARK.md)。
