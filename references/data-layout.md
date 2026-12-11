# 数据布局与命令速查

## 便携版完整目录树（Windows）

```
X:\VSCode\                          <- ZIP 解压根目录
├─ Code.exe
├─ data\                            <- 空文件夹存在即激活便携模式
│  ├─ argv.json                     <- 运行时参数（locale 等）
│  ├─ user-data\                    <- 源：%APPDATA%\Code
│  │  └─ User\
│  │     ├─ settings.json
│  │     ├─ keybindings.json
│  │     ├─ snippets\
│  │     ├─ History\                <- 不迁（绑绝对路径，非会话）
│  │     ├─ workspaceStorage\<hash>\
│  │     └─ globalStorage\
│  │        ├─ state.vscdb          <- SQLite，退出 VS Code 才能拷
│  │        └─ tencent-cloud.coding-copilot\
│  │           ├─ genie-history\<base64url 路径>\  <- cb 会话（核心资产）
│  │           │  ├─ current.json   <- 只有 conversationId + lastUpdated
│  │           │  └─ conversations\<conversationId>\
│  │           ├─ message-queue\<md5 前16位>.json
│  │           ├─ file-changes\     <- diff 快照，路径写死，带过去也可能点不开
│  │           ├─ media-index\
│  │           ├─ plans\
│  │           └─ todos\
│  ├─ extensions\                   <- 源：%USERPROFILE%\.vscode\extensions
│  ├─ shared-data\
│  └─ logs\<时间戳>\main.log        <- 验证 storage 路径的权威来源
```

## 编码计算命令

路径编码用于判断 cb 会话目录名和 message-queue 文件名。注意 VS Code 规范化为**小写盘符 + 正斜杠**。

```bash
# 把 <工作区路径> 换成实际路径（小写盘符 + 正斜杠，如 c:/work/project）
# base64url（cb genie-history 目录名）
printf '<工作区路径>' | base64 | tr '+/' '-_' | tr -d '=\n'

# MD5 前 16 位（message-queue 文件名，无扩展名）
printf '<工作区路径>' | md5sum | cut -c1-16
```

**不要套用示例值**——编码值必须对当前工作区路径现算，且盘符大小写规范化行为以实测为准（打开一次新路径看实际生成的目录名）。

`workspaceStorage\<hash>` 的哈希不是简单路径 MD5。**不用管算法**——路径一致时 VS Code 自动对上。

## 验证命令

```bash
# 1. 三类数据是否在位
ls -d "<root>/data/user-data/User/globalStorage/tencent-cloud.coding-copilot/genie-history"
ls "<root>/data/argv.json" | grep locale
find "<root>/data/extensions" -maxdepth 1 -mindepth 1 -type d | wc -l

# 2. 便携版是否真的读 data 目录（main.log 权威）
grep -iE "storage|user-data" "<root>/data/user-data/logs/"*/main.log | head -10

# 3. 源数据没被回退写入
stat -c '%y %n' "$APPDATA/Code/User/globalStorage/state.vscdb"

# 4. VS Code 进程必须为 0 才能拷
#    PowerShell: Get-Process -Name Code -ErrorAction SilentlyContinue
```

## 官方直链与下载校验

- 直链：`https://update.code.visualstudio.com/latest/win32-x64-archive/stable`（302 到 `vscode.download.prss.microsoft.com`）
- 响应头 `Content-Length` 可与本地字节数对照
- `unzip -t <zip>` 验证完整性
- 下载后以响应头 `Content-Length` 与本地字节数对照，不依赖任何固定版本号或大小数字

## junction 速查

```bat
:: 建立（不需管理员权限）：原路径 -> 项目实际路径
mklink /J <原工作区路径> <项目实际路径>

:: 删除（只能这样删，不带 /S）
rmdir <junction 路径>
```

- junction 持久写在 NTFS 里，不同于 subst（重启失效）
- **可以跨盘符**：junction 是 NTFS 重解析点，目标能指向任意本地卷的绝对路径（示例本身就是 E: → F:）。限制不在盘符，在卷类型——目标必须是本地 NTFS 目录，网络共享路径不行（那种情况用 symlink `/D` 或 subst）
- 目标是绝对路径，移动硬盘盘符在那台机器上变了就断链，需重建
- 两台机器各建一次，各指各的盘符
- 删除用 `rmdir` 不带 `/S`；带 `/S` 或资源管理器删除会连带删掉目标真实文件

## 环境注意事项

- 跑 `.ps1` 用 PowerShell 7（`pwsh`）。工具环境里 Bash 禁止调 PowerShell 可执行名，会被安全策略拒。
- .ps1 保持纯 ASCII，中文注释在 ANSI 解码环境会破坏解析。
- `argv.json` 在 `%USERPROFILE%\.vscode\argv.json`，不在 `%APPDATA%\Code` 里——这是最常见的遗漏点。
