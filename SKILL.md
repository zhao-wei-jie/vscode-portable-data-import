---
name: vscode-portable-data-import
description: "VS Code 便携版数据导入助手。把本地 VS Code + CodeBuddy(coding-copilot) 插件的配置、会话、扩展搬到移动硬盘的便携版，实现两台机器间带着项目自由切换编辑。当用户要求：把 VS Code 做成便携版/绿色版、迁移 VS Code 用户数据和扩展到 U 盘或移动硬盘、让 CodeBuddy 会话跟着项目走、双机切换 VS Code 环境、排查换机器后配置或 cb 会话丢失，或询问 VS Code 数据/会话存储位置时加载。纯 VS Code 使用技巧（改快捷键、装插件）不触发。"
target: workbuddy
agent_created: true
version: 1.0.0
---

# VS Code 便携版数据导入助手

## 目的

把 VS Code 的安装与全部状态（配置、扩展、CodeBuddy 插件会话）收拢到便携版目录，配合路径连续性策略，实现两台机器之间用移动硬盘自由切换编辑、会话不丢。

## 触发纪律

- 命中场景见 description。**先判断用户要的是"数据搬迁"还是一般 VS Code 使用问题**——后者不进本流程。
- 涉及下载、解压、拷贝、建 junction 等写操作，**先确认目标路径和当前进程状态**，不得擅自替换用户指定的盘符/目录。
- 全程只读检查可随时做；写操作前必须说明将做什么。

## 核心概念：三类数据 + 一个路径变量

迁移成败取决于搞清楚"数据在哪"和"会话按什么索引"。

### 必须迁移的三类数据

| 数据 | 源路径（Windows） | 便携版目标 | 说明 |
|---|---|---|---|
| 用户数据（含 cb 会话） | `%APPDATA%\Code` | `<root>\data\user-data` | **是整个 Code 目录，不是 `Code\User`**。cb 会话在 `user-data\User\globalStorage\tencent-cloud.coding-copilot\` |
| 扩展 | `%USERPROFILE%\.vscode\extensions` | `<root>\data\extensions` | 约 1G，平台相关 |
| 运行时参数 | `%USERPROFILE%\.vscode\argv.json` | `<root>\data\argv.json` | **不在前两个目录里**，最易漏；含 `locale`、`disable-color-correct-rendering` |

`argv.json` 遗漏症状：便携版首次启动自动生成默认版（只有 crash-reporter 两项），界面变英文、颜色渲染异常。便携版会自动生成这个文件**掩盖遗漏**，必须显式复制。

### 会话编码规则（决定路径连续性的关键）

CodeBuddy 插件的 `genie-history\<编码>\` 目录名 = **工作区路径的 base64url**，`message-queue` 文件名 = **路径 MD5 前 16 位**。VS Code 的 `workspaceStorage\<hash>` 是另一套哈希（未验证为简单 MD5），但路径一致时自动对上。

编码值必须对**当前工作区的实际路径**现算，不要套用任何示例值。盘符大小写规范化行为以实测为准：让 VS Code 打开一次新路径，看实际生成什么目录名，再做迁移。计算命令见 `references/data-layout.md`。

**唯一判断标准：VS Code 打开项目时的工作区路径是否一致。** 一致则会话天然可用，不一致才需要造出原路径。

## 工作流决策树

| 用户诉求 | 分支 |
|---|---|
| 首次搭建便携版 + 迁移数据 | → 分支 A 完整迁移 |
| 换机器后配置/扩展没跟过来 | → 分支 B 排查配置 |
| 换机器后 cb 会话空白 | → 分支 C 路径连续性 |
| 问数据存哪、编码怎么算、可行性咨询 | → 用"核心概念"直接答，不写文件 |

拿不准就问，不要默认动手。

## 分支 A：完整迁移

### 前置硬约束

1. **ZIP 版限定**：便携模式只支持 VS Code ZIP 发行版，installer 安装版不能用。ZIP 版不自动更新。
2. **进程必须退出**：`state.vscdb` 是 SQLite，VS Code 运行时拷贝会损坏。跑脚本前 `Get-Process -Name Code` 必须为 0。
3. **目录名纯英文**：中文项目名在 .bat / junction 命令里会踩编码坑，建议改成英文。
4. **NTFS**：exFAT 下 SQLite 锁机制弱，双机切换易损坏数据库。
5. **`data\` 存在即激活**便携模式，且会覆盖 `--user-data-dir` / `--extensions-dir` 命令行参数。不需要也不应该再传这两个参数。

### 步骤

1. 下载 ZIP（官方直链 `https://update.code.visualstudio.com/latest/win32-x64-archive/stable`，会 302 到 prss.microsoft.com），校验字节数与 `unzip -t`。
2. 解压到目标目录。**ZIP 是扁平结构**（`Code.exe` 在顶层），必须解压进子目录，不能直接散到盘根。
3. 在解压目录下建空 `data\`。
4. 运行 `scripts/migrate-vscode-data.ps1 -TargetRoot '<解压目录>'`。脚本做三件事：robocopy 用户数据（排除 History）、robocopy 扩展、复制 argv.json。
5. 验证清单（缺一不可）：
   - `data\argv.json` 含 `"locale"`（最容易漏）
   - `data\user-data\User\globalStorage\tencent-cloud.coding-copilot\genie-history\` 下有会话目录
   - `data\extensions\` 下扩展数量与源一致
   - 日志 `data\user-data\logs\<时间戳>\main.log` 中 storage 路径指向 `<root>\data`
   - 源 `%APPDATA%\Code\User\globalStorage\state.vscdb` 修改时间未变（没回退到旧数据）

### 体积口径（别误判为复制出错）

- `Code` 整个目录通常远大于 `Code\User`（大头：WebStorage、CachedExtensionVSIXs、Crashpad）
- `extensions` 通常上 G
- 体积因机器而异，不要拿具体数字当校验依据；以 robocopy 无报错 + 验证清单为准

## 分支 B：配置没跟过来

按概率排查：

1. **界面变英文 / 颜色渲染异常** → `argv.json` 遗漏，见核心概念。补 `"locale": "zh-cn"` 和 `"disable-color-correct-rendering": true`，**重启生效**。
2. **settings 没生效** → 确认便携版 `data\user-data\User\settings.json` 与源一致；查 `main.log` 的 storage 路径确认没读旧目录。
3. **扩展缺失** → 数 `data\extensions\` 目录数；注意扩展平台相关，两台机器架构不同则不能通用。
4. **误判** → 对照验证清单逐项打勾，不要凭界面感觉下结论。

## 分支 C：cb 会话空白

1. 查当前工作区路径（VS Code 打开的是哪个目录）。
2. 查 `genie-history\` 下现有目录名，对照"会话编码规则"算出当前路径应有的编码。
3. 两条路：
   - **路径能保持一致**（新机器上项目就在原路径）→ 什么都不用做，直接拷项目过去。**junction 是按需兜底不是必做**。
   - **路径不一致**（移动硬盘盘符变了）→ 用 junction 造出原路径：
     ```bat
     mklink /J <原工作区路径> <项目实际路径>
     ```
     两台机器各建一次，各指各的盘符。判断标准只有一个：VS Code 打开的工作区路径是否为原路径。
4. 若不能用 junction（例如项目在网络共享上，junction 只支持本地 NTFS 目录），才做会话迁移：把旧 `genie-history\<旧编码>\` 里的 `conversations\` 和 `current.json` 拷进新编码目录，并改 `message-queue` 文件名前缀（MD5 前 16 位）。**先让 VS Code 打开一次新路径，看实际生成什么编码名，不要提前硬编码**——盘符大小写规范化行为以实测为准。

junction 删除只能用不带 `/S` 的 `rmdir <junction 路径>`；带 `/S` 或在资源管理器里删会连带删掉目标真实文件。

## 排除项说明

- **`History`**（本地文件编辑历史）：不迁。它不是会话数据，且索引 `entries.json` 的 `resource` 字段绑绝对路径，换机器读不出来。真要迁需批量改 resource 的 URI（`%3A` 是冒号，非 ASCII 路径走 UTF-8 百分号编码），收益低。
- **`file-changes`**（cb 的 diff 快照）：脚本会带过去，但多数文件的 `filePath` 和 `diff` 写死旧绝对路径，换机器点开可能提示文件不存在。数据不丢，不用管。它跟"对话里改了哪些文件"是两回事——后者在会话里，已随 `genie-history` 迁移。
- **凭据/device-id**：机器绑定，换机器可能触发一次重新登录，属预期。

## Resources

### scripts/
- `migrate-vscode-data.ps1` — 主迁移脚本（robocopy 三类数据，含 argv.json 复制与进程检测）。PowerShell 7 专用（`#Requires -Version 7.0`），不要用 Windows PowerShell 5.1 跑。

### references/
- `data-layout.md` — 详细目录结构、编码计算命令、验证命令速查。遇到具体路径或编码计算时读取。
