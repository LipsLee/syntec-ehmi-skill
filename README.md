# Syntec eHMI Agent Skill

一个可移植的 **Agent Skill**，用于 SYNTEC / Syntec eHMI（SyntecIDE）`DiskC` 工作区：
区分 `CustomXml` 与 `ScreenTemplate`、定位画面和 Fenu、编辑元件与 Action、
处理多语言字符串、K/L/Q/J 变量、XMLDB、客制小键盘、开机画面、扩充参数和横屏背景，
并按照“盘点 → 备份 → 最小修改 → 静态校验 → CncMon32 验收”的流程安全交付。

适用于 Codex、WorkBuddy、CodeBuddy，以及支持 `SKILL.md` / Agent Skills 目录结构的其他 AI Agent。

> 这是非官方社区项目，不隶属于 SYNTEC。仓库不包含 SYNTEC 软件、DLL、固件、
> 厂商手册原文、客户工程或内部知识库链接。

## 主要能力

- **画面模型判定**：明确 `CustomXml`（`OCRes\Common\AppData`）和
  `ScreenTemplate`（`.scr` + `Scr_*.xml`）的路径、入口与 Action 差异。
- **Action 兼容性**：区分 `CUSTOMXML_*`、`POPUPXML_*`、`ShowScreen`、
  `PushAnchorScreen`、`TriggerEvent` 等动作的适用模型与版本门禁。
- **Fenu 客制**：标准 Fenu、`ModifyFenu`、`AttachFenu`、5/8/10 键形态、
  标题、多语言、连接与按钮动作。
- **常用与进阶元件**：Button、Input、Display、Lamp、ListInput、Meter、
  FileList、OCText、OCSimu、CycleTable、CoordBox、Group、R5998 等。
- **进阶客制**：XMLDB、K/L/Q/J 变量、客制小键盘、开机画面、扩充参数、横屏背景、
  机械坐标教导和 eHMI Agent 边界。
- **安全验证脚本**：工作区盘点、文件备份、XML/Fenu/Action 静态检查、
  `CncMon32` 重启与截图验收。

## 安装

### 方式一：下载发布包

1. 打开本仓库的 **Releases** 页面，下载最新 `syntec-ehmi-skill-<version>.zip`。
2. 解压后把目录命名为 `syntec-ehmi`。
3. 将整个目录放入目标 Agent 的 skills 目录。

仓库内也保留同一份分发包：

```text
downloads/syntec-ehmi-skill-1.0.0.zip
downloads/syntec-ehmi-skill-1.0.0.zip.sha256
```

### Codex

```powershell
$target = Join-Path $HOME '.codex\skills\syntec-ehmi'
New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
Copy-Item -Recurse -Force '.\syntec-ehmi' $target
```

重新打开 Codex 后，可显式写 `$syntec-ehmi`。

### WorkBuddy

推荐使用自带安装器：

```powershell
python .\scripts\install_workbuddy.py
```

或双击：

```text
scripts\install_workbuddy.bat
```

默认安装到：

```text
%USERPROFILE%\.workbuddy\skills\syntec-ehmi
```

安装器会先检查包结构，并在覆盖旧版本前备份原目录。安装完成后，请完全退出并重开 WorkBuddy。

也可以手动复制：

```powershell
$target = Join-Path $HOME '.workbuddy\skills\syntec-ehmi'
New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
Copy-Item -Recurse -Force '.\syntec-ehmi' $target
```

### CodeBuddy

```powershell
$target = Join-Path $HOME '.codebuddy\skills\syntec-ehmi'
New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
Copy-Item -Recurse -Force '.\syntec-ehmi' $target
```

### 其他 Agent

支持 Agent Skills / `SKILL.md` 的客户端：把整个目录放入其 skills 目录，并确保
`SKILL.md` 位于目录根层。

不支持 Skill 目录，但可以加载长文本的客户端：把 `SKILL.md` 作为工作流说明加载，
再按需附加 `references/` 中相关文档。详细说明见 [PORTABLE.md](PORTABLE.md)。

## 使用示例

Codex：

```text
Use $syntec-ehmi to inspect this DiskC workspace, identify whether the target is
CustomXml or ScreenTemplate, modify F4 safely, then validate in CncMon32.
```

WorkBuddy / 通用 Agent：

```text
使用 syntec-ehmi skill 检查这个 DiskC 工程。
先判断画面是 CustomXml 还是 ScreenTemplate，再修改 F4 标题与导航，
修改前备份，完成后做静态校验和模拟器截图验收。
```

## 环境要求

- Windows 10/11 x64。
- PowerShell 5.1+，用于工作区盘点、备份、静态校验与模拟器验收。
- Python 3.10+，仅 WorkBuddy 安装器和发布脚本需要。
- SyntecIDE / eHMI、目标 `DiskC` 工作区和 `CncMon32.exe` 由使用者自行准备并授权。

## 目录结构

```text
SKILL.md                       Agent Skill 入口
README.md                      安装、使用与项目说明
PORTABLE.md                    跨 Agent 使用说明
CHANGELOG.md                   版本记录
VERSION                        当前版本
NOTICE.md                      非官方声明与使用边界
agents/openai.yaml             Codex UI 元数据
references/                    架构、客制、进阶、配方与验证文档
scripts/Get-EhmiWorkspace.ps1  工作区盘点
scripts/Backup-EhmiFiles.ps1   备份与 SHA-256 清单
scripts/Test-EhmiFiles.ps1     XML/Fenu/Action/XMLDB 静态校验
scripts/Invoke-CncMonCheck.ps1 CncMon32 重启、按键与截图
scripts/install_workbuddy.py   WorkBuddy 安装器
scripts/package_release.py     生成发布 zip 与 SHA256
downloads/                     版本分发包
```

## 验证

```powershell
$SkillRoot = '.\syntec-ehmi'

# 结构检查
python .\scripts\install_workbuddy.py --check

# 工作区盘点
& "$SkillRoot\scripts\Get-EhmiWorkspace.ps1" -DiskCPath 'D:\path\to\DiskC' -AsJson

# 静态校验
& "$SkillRoot\scripts\Test-EhmiFiles.ps1" `
  -DiskCPath 'D:\path\to\DiskC' `
  -RelativePath 'OpenCnc Shared\OCRes\Common\AppData\Example.xml'
```

运行态验收：

```powershell
& "$SkillRoot\scripts\Invoke-CncMonCheck.ps1" `
  -DiskCPath 'D:\path\to\DiskC' `
  -Restart `
  -Keys 'F4' `
  -CapturePath '.\ehmi-f4.png'
```

没有截图或等效运行证据时，只能报告“静态修改完成，运行态未验证”。

## 更新

```powershell
git pull
python .\scripts\install_workbuddy.py
```

安装器会备份旧目录，不会直接删除可回退版本。

## 卸载

删除对应 Agent 的 `skills/syntec-ehmi` 目录即可。WorkBuddy 安装器不会修改 MCP 配置，
因此无需清理 MCP 条目。

## 使用边界

- 不修改 `StdMMIRes`；标准画面只读，需要改动时先客制到 `OCRes`。
- 不把“XML 可解析”“文件已保存”或“模拟器能启动”当成界面验收。
- 不对不同版本 DLL 复用补丁，不盲改二进制。
- 不上传 CNC、不操作产线设备、不修改控制器，除非使用者明确授权。
- 不把客户宏、备份、解密数据或专有工程上传到外部服务。

## 许可与再分发

当前仓库未声明开源许可证，版权归作者所有。公开下载不等于自动授予修改后再分发或商业
再许可权利；如需采用 MIT/Apache-2.0 等许可证，请由仓库作者补充明确 LICENSE。

## 版本

当前版本：`1.0.0`，变更见 [CHANGELOG.md](CHANGELOG.md)。
