# Portable Use: Codex, WorkBuddy, CodeBuddy, and Other Agents

## 兼容性

| 内容 | 可移植性 | 说明 |
|---|---|---|
| `SKILL.md` | 高 | 标准 Agent Skill 入口 |
| `references/` | 高 | 纯 Markdown，无外部依赖 |
| `agents/openai.yaml` | Codex | 其他 Agent 可忽略 |
| `scripts/*.ps1` | Windows | 需要 PowerShell 5.1+ |
| `scripts/install_workbuddy.py` | 跨平台 | 仅复制 Skill 目录，不写 MCP |

本 Skill 是“指令 + 本地脚本”包，不是 MCP Server，也不会自行连接控制器。

## 通用安装路径

```text
%USERPROFILE%\.codex\skills\syntec-ehmi       Codex
%USERPROFILE%\.workbuddy\skills\syntec-ehmi   WorkBuddy
%USERPROFILE%\.codebuddy\skills\syntec-ehmi   CodeBuddy
```

目录名建议保持 `syntec-ehmi`，且 `SKILL.md` 必须直接在目录根层：

```text
syntec-ehmi/
├─ SKILL.md
├─ references/
└─ scripts/
```

## Codex

Codex 会自动发现 skills 目录中的 `SKILL.md`。复制后重启客户端，或在新对话中显式引用：

```text
使用 $syntec-ehmi 检查当前 DiskC 工程。
```

## WorkBuddy

```powershell
python .\scripts\install_workbuddy.py
```

安装器行为：

1. 校验 `SKILL.md`、`references/`、`scripts/` 是否存在；
2. 检查 `SKILL.md` frontmatter 名称；
3. 把旧目录备份到 `~/.workbuddy/skills-backups/`；
4. 复制当前 Skill 到 `~/.workbuddy/skills/syntec-ehmi/`；
5. 不修改 `mcp.json`，因为本 Skill 不提供 MCP Server。

自定义目标：

```powershell
python .\scripts\install_workbuddy.py --skills-dir 'D:\AgentSkills\syntec-ehmi'
```

只检查、不写入：

```powershell
python .\scripts\install_workbuddy.py --check
```

## CodeBuddy 与其他 Agent Skill 客户端

把整个目录复制到该客户端的 skills 目录即可。若客户端支持显式调用，使用：

```text
syntec-ehmi
```

不同客户端可能使用 `$skill`、`/skill` 或自然语言选择技能；以客户端说明为准。

## 不支持 Agent Skills 的客户端

如果客户端只能加载一段系统提示或知识文档：

1. 加载 `SKILL.md` 作为主工作流。
2. 按任务附加 `references/architecture.md`、`customization.md`、`advanced.md`、
   `recipes.md` 或 `verification.md`。
3. 不要求模型执行 PowerShell 脚本时，仍可把脚本内容当作校验清单和实现参考。

## 安全与权限

- 安装器只写自己的 skills 目录和备份目录。
- 不写入 MCP、环境变量或系统级配置。
- 不下载或执行第三方二进制。
- 运行 `Invoke-CncMonCheck.ps1` 前确认目标可执行文件属于当前 `DiskC`。

## 发布打包

在仓库根目录：

```powershell
python .\scripts\package_release.py
```

会生成：

```text
downloads/syntec-ehmi-skill-<version>.zip
downloads/syntec-ehmi-skill-<version>.zip.sha256
```

压缩包内顶层目录为 `syntec-ehmi/`，下载解压后可直接复制到目标 Agent。
