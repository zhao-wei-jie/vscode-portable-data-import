# VS Code 便携版数据导入助手

把本地 VS Code 与 CodeBuddy（coding-copilot）插件的配置、会话、扩展整体搬进便携版，实现两台机器之间用移动硬盘自由切换编辑、会话不丢。

本仓库是 WorkBuddy Skill，目录结构符合 Skill 规范。

## 安装

下载本仓库，放到 WorkBuddy 用户级技能目录：

```
~/.workbuddy/skills/vscode-portable-data-import/
```

最终结构：

```
~/.workbuddy/skills/vscode-portable-data-import/
├── SKILL.md
├── README.md
├── references/
│   └── data-layout.md
└── scripts/
    └── migrate-vscode-data.ps1
```

也可直接下载 Releases 里的 zip 解压到上述目录。

## 内容

- `SKILL.md` — 触发条件、三类必迁数据、路径连续性决策树、三个排查分支
- `references/data-layout.md` — 目录树、编码计算命令、验证命令、junction 速查
- `scripts/migrate-vscode-data.ps1` — 迁移脚本（PowerShell 7）

## 快速使用

1. 下载 VS Code **ZIP 版**（便携模式只支持 ZIP，不支持 installer），解压到目标目录。
2. 在解压目录下建空的 `data\` 文件夹。
3. 退出所有 VS Code 进程。
4. 运行迁移脚本：

```powershell
.\scripts\migrate-vscode-data.ps1 -TargetRoot 'X:\VSCode'
```

脚本复制三类数据：

| 源 | 目标 |
|---|---|
| `%APPDATA%\Code` | `<root>\data\user-data` |
| `%USERPROFILE%\.vscode\extensions` | `<root>\data\extensions` |
| `%USERPROFILE%\.vscode\argv.json` | `<root>\data\argv.json` |

`argv.json` 不在前两个目录里，是最常见的遗漏点——丢了界面会变英文。

5. 从 `<root>\Code.exe` 启动即进入便携模式。

## 换机器保持会话

CodeBuddy 会话按工作区路径编码索引。**唯一判断标准：VS Code 打开项目时的工作区路径是否与原路径一致。**

- 一致 → 直接拷项目过去，无需任何额外操作。
- 不一致 → 用 junction 造出原路径：

```bat
mklink /J <原工作区路径> <项目实际路径>
```

junction 可跨盘符，两台机器各建一次。删除用不带 `/S` 的 `rmdir`。

## 验证清单

迁移后逐项确认：

- `data\argv.json` 含 `"locale"`
- `data\user-data\User\globalStorage\tencent-cloud.coding-copilot\genie-history\` 下有会话目录
- `data\extensions\` 扩展数量与源一致
- 日志 `main.log` 中 storage 路径指向 `<root>\data`

## 注意

- 迁移脚本要求 PowerShell 7（`#Requires -Version 7.0`）。
- `state.vscdb` 是 SQLite，拷贝前必须完全退出 VS Code。
- 移动硬盘建议 NTFS；exFAT 下 SQLite 锁机制弱。
- 登录凭据/设备 ID 机器绑定，换机可能触发一次重新登录，属预期。

详细原理与排错见 `SKILL.md` 和 `references/data-layout.md`。
