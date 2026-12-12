---
name: syntec-ehmi
description: "Use for SYNTEC/Syntec eHMI (SyntecIDE) DiskC workspaces: distinguish CustomXml from ScreenTemplate SCR/Scr_* screens; edit Fenu, components, model-compatible Actions, strings, K/L/Q/J variables, XMLDB, keyboards, boot logos, extended parameters, and version-gated Monitor32 changes; safely validate SCR/XML in CncMon32. Not for PLC ladder (.lad), generic XML work, or CNC upload."
metadata:
  short-description: "安全客制、验证并复现新代 eHMI 画面、Fenu、元件、Action 与进阶功能"
---

# Syntec eHMI 客制与验证

SyntecIDE 的 eHMI 工作区本质上是一份 **控制器 `DiskC` 盘目录**，不是普通源码工程。画面、Fenu、语言字符串、变量、XMLDB 和运行行为分散在标准层、客制层及可选 DLL 中；编辑器保存成功不等于运行态已生效。

本技能合并了三类资料：

1. 培训材料：`6.EHMI` 的 7 份课程 PPT 与 `TechManual-eHMI 3 使用手册`。
2. SYNTEC eHMI 公开手册主题：eHMI 3 使用手册、画面档/画面样板、Action 分类、客制动作、客制小键盘、K/L 变量、XMLDB、机械坐标教导与横屏客制。
3. 现有工程实践：本技能的反编译、运行态验证和 DLL 补丁门禁。

目标始终是：**先定位真正被加载的文件，再修改；只改客制层；修改前备份；静态校验后在 `CncMon32` 中做可见验收；失败可回退。**

## 术语与画面模型

| 术语 | 含义 | 最容易混淆的地方 |
|---|---|---|
| HMI / eHMI | HMI 是控制器人机界面；eHMI 是编辑其画面、Fenu、元件与行为的工具 | eHMI 不是 PLC/Macro 编辑器 |
| `DiskC` / 专案 | 一个模拟器或控制器的系统盘；eHMI 专案以 `DiskC` 为单位 | SyntecIDE 1.44+ 中 eHMI 只能使用当前专案，不能自行新增/切换专案 |
| 画面档 / `CustomXml` | 单一个 XML 画面，常放 `OCRes\Common\AppData\<Name>.xml` | 不是所有“客制画面”都属于这种模型 |
| 画面样板 / `ScreenTemplate` | 新版客制画面；`OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`，可另有 `Brw_*.xml` 布局/资源 | `Brw_*.xml` 单独存在不能证明它一定是画面样板 |
| Browser | 被画面入口载入的 XML 布局档 | 画面样板通常由 `.scr` 的 `<Browser Name="...">` 指向 `Scr_*.xml` |
| Fenu / Fenubar | 画面下方 F1–F10 的按键列；由标准层、`ModifyFenu`、`AttachFenu` 或旧版总档组成 | 文件名不等于 Fenu 名，真正依据是 `<Fenu name>` 与 `Position` |
| Action | 由按钮、输入框、Fenu、背景触发，交给标准人机执行的动作 | 旧式纯文本与 `Name + Arg` 两种写法并存；还要匹配画面模型 |
| String / ResMap | 多语言字符串与资源映射 | 画面保存成功不代表字符串已同步 |
| XMLDB | XML Schema 定义字段、`.cyc` 保存多组值的配方机制 | 不是普通 XML 配置缓存，也不能手工编辑 `.cyc` |
| `CncMon32` | 最常见的控制器模拟器运行程序 | 启动目录必须属于当前 `DiskC`，否则截图无效 |
| `Shift+F12` | 模拟器页面信息工具，显示当前画面/Fenu 与路径 | 修改前先用它确认实际加载对象 |

### 两套客制画面模型

| 模型 | 典型结构 | 识别方式 | 切页 Action |
|---|---|---|---|
| `CustomXml`（画面档） | `OCRes\Common\AppData\<Name>.xml` | 文件在 `AppData`，无同名 `.scr` / `Scr_*.xml` | `CUSTOMXML_<Name>.xml`；弹窗用 `POPUPXML_*` |
| `ScreenTemplate`（画面样板） | `OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`，可有 `Brw_*.xml` | `.scr` 的 `ScreenInfo/Name` 为画面名，`Browser Name` 指向 `Scr_*.xml` | `ShowScreen`，Arg1 使用画面名；画面队列用 `PushAnchorScreen` / `PopAnchorScreen` |

判定规则：

- `ScreenTemplate` 不是“`Brw_*` 文件模型”；真正的入口是 `.scr`，布局通常由 `Scr_*.xml` 承载。
- `CustomXml` 与 `ScreenTemplate` 都是正式模型，不按“旧版/新版”简单替换；按当前工程实际结构选择。
- 画面样板一、二最低 `10.118.39`，样板三最低 `10.118.82E`；旧控制器不要直接套用新样板。
- `ScreenTemplate` 用 `ShowScreen`，`CustomXml` 用 `CUSTOMXML_*`。混用通常表现为按钮有响应但页面不切换。
- 标准画面或其客制副本即使有 `.scr`，也不能只凭扩展名推断它支持自动生成的导航 Action；用 `Shift+F12`、现有入口和运行态确认。

## 适用场景

- 修改 eHMI 画面布局、控件、事件、定时器或导航。
- 客制标准画面，将只读标准资源复制到 `OCRes` 后编辑。
- 新增、修改、隐藏或启用 Fenu / F1–F10 功能键。
- 修改按键标题、标签、多语言字符串或 `ResMap` 资源映射。
- 使用 Button、Input、Display、Lamp、Meter、FileList、OCText、OCSimu、CycleTable、CoordBox、Group、Link、R5998 等元件。
- 配置 XMLDB 参数档案、Schema、`.cyc` 与 `CUSTOMFILE_*` 动作。
- 客制小键盘、开机画面、第二开机画面、扩充参数、横屏背景。
- 用 K/L/Q/J 变量做人机显示或状态监控。
- 诊断“文件已改但界面未变”、重复定义覆盖、语言层级错误。
- 在模拟器 `CncMon32` 中重启、发送功能键并截图验收。
- 在 XML / Action 层无法实现需求时，评估并执行有版本门禁的 `Monitor32.dll` 补丁。

## 触发条件

满足任一条件即可使用：

- 请求提到 SyntecIDE、eHMI、Fenu、F1–F10、画面客制或功能键客制；
- 路径/文件包含 `DiskC`、`OCRes`、`StdMMIRes`、`CncFenu.xml`、`Monitor32.dll`；
- 需要修改 `.scr` / eHMI XML / 语言字符串，并在 `CncMon32` 中验证；
- 出现“XML 已改但界面不变”等客制层/重载问题；
- 需要把标准画面复制成可编辑客制画面；
- 需要 XMLDB、客制小键盘、开机画面、扩充参数、K/L 变量等进阶客制。

## 不适用与边界

- PLC 梯形图 `.lad`、PLC 点位/报警核对：使用 `syntec-lad`；`PARAMEXT.PXT` 的人机参数页/字符串客制属于本技能。
- 与 eHMI 无关的普通 XML、网页、Office 文档编辑：不要触发本技能。
- 控制器上传、实机在线写入、产线设备操作：除非用户明确授权，否则不做。
- 不修改 `StdMMIRes`。标准画面只读；需要改动时先客制到 `OCRes`。
- 不把“文件保存成功”“XML 可解析”或“进程能启动”当成界面验收。
- 不无条件修改所有同名文件。重复副本必须先判定哪一份被加载。
- 不凭文件名猜版本，不对不同版本的 DLL 复用同一 IL 补丁。
- 不把客户现场的宏、备份或解密数据发送到外部服务。

## 证据来源与优先级

| 优先级 | 证据 | 用途 |
|---|---|---|
| 1 | 当前工程实际文件、`Shift+F12` 页面信息、运行态截图 | 判断实际加载对象与画面模型 |
| 2 | SyntecIDE 1.48 的 `ScreenNavResolver` / `ScreenFactory` 行为与 eHMI 3 使用手册 | 画面样板、画面档、Action 兼容性与文件结构 |
| 3 | 客制动作、Action 分类、客制小键盘、K/L 变量、XMLDB、机械坐标教导、横屏客制 | 官方属性、元件、变量与进阶规格 |
| 4 | eHMI 培训课程与实操案例 | 学习路径、常用操作、课堂案例 |
| 5 | eHMI Agent 文档与培训案例 | Agent 边界、常见题型 |
| 6 | 历史项目记录、单台机床经验 | 仅作参考，必须回到 1–3 验证 |

**重要差异**：

- 培训 PPT 常把画面放在 `OCRes\Common\AppData`；官方新版手册与 SyntecIDE 1.48 的 `ScreenFactory` 使用 `OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`。这不是同一模型的两个路径，而是 `CustomXml` 与 `ScreenTemplate` 两种客制方式；必须用 `Shift+F12`、`.scr`/`Browser` 结构和运行态确认。
- 培训第 2 课个别页面把控制器路径写成 `DiskC\OpenCNC\OCRes\...`，但同课总则与官方手册均使用 `DiskC\OCRes\...`；遇到路径冲突时以实际 SB/MB 解压结果和运行路径为准。

**证据边界与待确认项**：

- XMLDB 参考资料同时出现 `<Storage>` / `<Format>` 与 `<InputStorage>` / `<InputFormat>` 两种标签写法。当前工程应优先保留 XMLDB 编辑器实际导出的格式，不要未经运行验证就批量改名。
- `ModifyFenu > AttachFenu > CusCncFenu` 的优先级来自旧手册；当前版本未在这批页面重新列出，仍需用同名 Fenu 与运行态确认。
- 第二开机画面的 `800x530` / 15 寸 `1024x698` 属于培训与机型案例，不是所有控制器通用值；按实际分辨率、`Pr3227` 与交付规格确认。
- 本页版本规则按 2026-12-12 可读页面与 SyntecIDE 1.48 静态行为整理；更早培训材料或更新版本若有冲突，以目标工程版本、官方当前手册和运行态为准。

## 七课知识地图

| 课次 | 主题 | 必须掌握 |
|---|---|---|
| 第 1 课 | 认识 eHMI | HMI/eHMI 定位、模拟器、SyntecIDE、eHMI 独立工具、`OCRes`/`StdMMIRes`、打包安装、`Shift+F12` |
| 第 2 课 | 画面档与按键列 | 新建画面、`mainF3.xml`、`backgnd.xml`、`main.xml`、`CncFenu.xml`/`CncFenu5.xml`、ModifyFenu/AttachFenu、画面与 Fenu 互调、打包第一个客制 `OCRes` |
| 第 3 课 | Button / Input / Action | 按钮属性、输入格式、输入装置、输入范围、Action 类别与参数、密码动作 |
| 第 4 课 | 常用元件 | Panel、Label、Display、Picture、Lamp、Input、ListInput、CoordBox、CheckBox、RadioBox |
| 第 5 课 | 进阶元件 | Meter、FileList、OCText、OCSimu、R5998、Link、Group |
| 第 6 课 | XMLDB | Schema、`.cyc`、`CustomXMLDBData`、`CUSTOMFILE_*`、与 MACRO `DBOPEN`/`DBLOAD` 结合 |
| 第 7 课 | 常用客制 | K/L 变量、开机 LOGO、第二开机画面、扩充参数、客制小键盘 |

详细课程提炼、元件参数和 Action 清单见 `references/customization.md`；XMLDB、变量和进阶功能见 `references/advanced.md`。

## 输入契约

开始前确认以下信息；能从工作区和现有文件推断的，不要重复追问。

| 输入 | 必需 | 说明 |
|---|---|---|
| `DiskCPath` | 是 | 工作区根，通常是 `...\DiskC`；也接受其父目录并自动补 `DiskC` |
| 运行环境 | 是 | `simulator`（默认）或 `controller`；控制器上通常没有 `OpenCnc Shared` |
| 变更目标 | 是 | 画面名、Fenu 名、控件名、字符串 ID 或可观察行为 |
| 期望结果 | 是 | 例如“F4 显示加工参数设定并打开确认弹窗” |
| 语言 | 按需 | `CHS`、`CHT`、`ENG/COM` 等；界面字符串必须明确目标语言 |
| 验收方式 | 是 | 至少一个可观察结果；默认使用本地模拟器截图 |
| 备份目录 | 否 | 默认在 `DiskC` 的同级 `ehmi-backups\<timestamp>_<label>` |
| 进程 / 可执行文件 | 否 | 默认 `CncMon32` 与 `DiskC\OpenCNC\Bin\CncMon32.exe` |
| 是否允许 DLL 补丁 | 否 | 默认禁止；XML / Action 层确实无解时才进入门禁 |

缺少会改变结果的信息时才提问：目标语言、目标画面/Fenu、验收动作、是否允许实机运行、是否允许二进制补丁。

## 核心流程

### 1. 只读盘点

```powershell
$SkillRoot = Join-Path $HOME '.codex\skills\syntec-ehmi'
$DiskC = 'D:\path\to\project\DiskC'

& "$SkillRoot\scripts\Get-EhmiWorkspace.ps1" `
  -DiskCPath $DiskC -AsJson
```

记录：

- `DiskC`、项目根、控制器版本；
- 模拟器/控制器目录形态；
- 主客制层 `OpenCnc Shared\OCRes` 与标准层 `OpenCnc Shared\StdMMIRes`；
- 老版本回退层 `DiskC\OCRes`、`DiskC\StdMMIRes`；
- 画面根：`OCRes\Screen`、`OCRes\Common\AppData`、可能的 `.scr` 入口；
- 标准 Fenu `CncFenu*.xml`、客制 `ModifyFenu` / `AttachFenu` 文件；
- 字符串、`Schema`、`Backgnd.xml`、`SyntecKeyBoard.xml`、`ParamExt`、`Monitor32.dll` 候选；
- 正在运行的 `CncMon32` 路径；
- 路径/层级/重复文件警告。

如果同时存在新旧客制层，不要默认二者等价。先比较同名文件的哈希、时间、大小，再通过运行态、`Shift+F12`、项目约定或现有交付记录确认实际加载路径。

运行中的 `CncMon32` 路径必须位于本次操作的 `DiskC` 内。若进程来自另一份副本（例如 `D:\MNQ2\...` 对 `D:\MNQ\...`），截图不能作为本工作区的验收证据；必须重启正确副本或改为仅静态验证。

### 2. 建立可逆基线

修改任何文件前，备份本次会触碰的全部文件：

```powershell
& "$SkillRoot\scripts\Backup-EhmiFiles.ps1" `
  -DiskCPath $DiskC `
  -RelativePath 'OpenCnc Shared\OCRes\Screen\MONITOR\BRW_MONITOR_MAIN.XML','OpenCnc Shared\OCRes\CHT\String\String_OcRes_CHT.xml' `
  -Label 'f4-label'
```

备份清单必须包含原路径、相对路径、大小、时间、SHA-256 与备份路径。没有成功备份时停止写入。

### 3. 判定目录模型与真实目标

按以下顺序判定，不以“先搜到的文件”为准：

1. 模拟器：`DiskC\OpenCnc Shared\OCRes`、`DiskC\OpenCnc Shared\StdMMIRes`。
2. 控制器：`DiskC\OCRes`、`DiskC\StdMMIRes`；控制器通常没有 `OpenCnc Shared`。
3. 运行库：`DiskC\OpenCNC\Bin`。
4. 可选模块：`OpenCnc Shared\StdMMIRes\Module\...`。

#### 画面模型

| 模型 | 典型路径 | 说明 |
|---|---|---|
| `ScreenTemplate` | `OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`，可另有 `Brw_*.xml` | `.scr` 是画面入口，`Browser Name` 指向布局 XML；切页用 `ShowScreen` |
| `CustomXml` | `OCRes\Common\AppData\<Name>.xml` | 单一 XML 画面；切页用 `CUSTOMXML_<Name>.xml`，弹窗用 `POPUPXML_*` |
| 标准/客制标准画面 | `StdMMIRes\Screen\...` 或 `OCRes\Screen\...` | 先确认是否可编辑；不要仅凭 `.scr` 或 `Brw_*` 推断其导航 Action |

画面样板规格：

- 样板一（全幅画面）、样板二（弹窗画面）：控制器 `10.118.39+`；样板三（全屏幕画面）：`10.118.82E+`。
- 样板一/三会依 `Pan_BackBone` 或屏幕分辨率等比缩放；样板二按设定宽高显示，不做环境自适应缩放。
- 标准画面常见 `800x470`；机器人控制器常见 `800x430`，培训材料也出现 `800x300`；弹窗按内容设置宽高。
- `Brw_*.xml` 可以出现在 `Screen` 目录中，但它可能只是画面样板引用的 Browser/子布局，不能脱离 `.scr` 单独判断为客制入口。

#### Fenu 模型

| 类型 | 典型路径 | 说明 |
|---|---|---|
| 标准 8 键 | `StdMMIRes\Common\CncFenu.xml` | 控制器为 8 键形态时的按键列总档 |
| 标准 5 键 | `StdMMIRes\Common\CncFenu5.xml` | 控制器为 5 键形态时的按键列总档 |
| 修改标准 | `OCRes\Common\CustomFenu\ModifyFenu\*.xml` | 用相同 Fenu 名覆盖标准 Fenu 的局部定义 |
| 新建按键列 | `OCRes\Common\CustomFenu\AttachFenu\*.xml` | 系统原本没有的按键列 |
| 旧版客制 | `OCRes\Common\CusCncFenu.xml` / `CusCncFenu5.xml` | 旧规格，优先级低于 Modify/Attach |

判定规则：

- **文件名不必等于 `CncFenu.xml`**；真正起作用的是文件内的 `Fenu name`、`Position` 和加载层。
- 同一 Fenu 名可能在标准层、ModifyFenu、AttachFenu 同时出现；先比较内容，再按运行态确认。
- 官方旧手册给出的优先级是 `ModifyFenu > AttachFenu > CusCncFenu`；标准层只在没有客制覆盖时生效。新版本仍需以实际运行态验证。
- 5/8/10 键形态要与控制器硬件一致；不要把 10 键 Fenu 放到 5/8 键面板上。

### 4. 把需求映射到正确文件

| 需求 | 首选目标 | 关键检查 |
|---|---|---|
| 画面布局/控件 | `OCRes\Screen\<Name>\Scr_*.xml` 或 `OCRes\Common\AppData\*.xml` | 先确认 `ScreenTemplate` / `CustomXml`；标准画面是否先客制；控件名唯一；父容器与坐标 |
| 画面导航/按钮行为 | 画面 XML + Fenu XML 的 `Action` / `Link` | `ScreenTemplate` 用 `ShowScreen`；`CustomXml` 用 `CUSTOMXML_*`；目标是否存在 |
| F1–F10 标题 | Fenu XML 的 `Title` + 对应语言字符串 | `Str::` / `STR::` ID 是否解析到目标语言 |
| 纯文字/翻译 | `OCRes\<LANG>\String\String_OcRes_<LANG>.xml` 等 | 同文件后置重复定义会覆盖前置值；Pr3209 语言 |
| 图片/图标 | `OCRes\Common\Image`、`OCRes\Common\AppData\CUSTOMImage` | 仅 `bmp`/`jpg`；相对路径、大小写、运行时目录 |
| K/L/Q/J 显示 | Display / Lamp 的 `DisplaySource`；L 也可用 Input 写入 | K 只读；L 为持久化 Registry；Q/J 需轴群/轴向参数 |
| XMLDB | `OCRes\Common\Schema\*.xml` + `OpenCNC\GNcFiles\*.cyc` | `Cycle name=CustomXMLDBData`；L3980；先 `DBINSERT` 再 `DBSAVE` |
| 客制小键盘 | `OCRes\Common\AppData\SyntecKeyBoard.xml` | Pr3251 触控屏；`SYNTECKEYBOARDVALUE`；`SyntecKeyEvent_*` |
| 开机 LOGO | U 盘更新 `Bootcepc.bmp`；第二画面 `OCRes\Common\Image\SB_logo.bmp` | 分辨率/位深/文件名；打包安装 |
| 扩充参数 | `PARAMEXT.PXT` + `OCRes\<LANG>\String\ParamExt_<LANG>.xml` | 编号、R/# 对应、min/max、无注解 |
| 横屏/背景 | `OCRes\Common\AppData\Backgnd.xml` + `MMIConfig_Customer.xml` | `Pan_Backgnd`、`LayoutWidth`、Pr3227、LCDSetting |
| 机械坐标教导 | Fenu XML 的 `MachineCoordTeachEnter` | 必须有输入焦点；不可放在纯监控/NC 编辑画面 |
| XML/Action 无法实现的行为 | 版本匹配的 `Monitor32.dll` | 默认禁止；必须过 DLL 门禁 |

不要跨层大范围替换；只改与验收点直接相关的最小节点/行。

### 5. 编辑规则

- 优先按 XML 节点、唯一 ID、Fenu 名 + `Position`、控件名定位，不用裸字符串全局替换。
- 同一字符串 ID 在文件中出现多次时，逐一确认用途；实际案例中后置定义会把前面改过的值覆盖回旧值。
- 修改 Fenu 时校验 `Position` 在 1–10，且同一 Fenu 内不重复；`Title` 不能为空。
- 修改 `Title` 为 `Str::...` 时，确认该 ID 在目标语言资源中存在；否则会显示原始键值。
- 修改导航时先确认画面模型：`ScreenTemplate` 用 `ShowScreen`；`CustomXml` 用 `CUSTOMXML_<file>.xml`。确认目标名称与参数均存在，并验证返回/退出。
- 保持原编码（eHMI 3.x 仅保证 UTF-8）和原有缩进；不做无关格式化，避免制造巨大 diff。
- 标准层永不写；需要客制时复制到 `OCRes`，并保持新文件可被资源树发现。
- 不要一边让 eHMI 打开工程、一边用外部编辑器改同一批 XML。eHMI 会把工程载入内存，保存时可能覆盖外部修改；多语言尤其容易丢失。
- 专案模式下的多语言字符串编辑是即时保存的，不随画面 XML 的“保存”一起提交；备份与验收必须覆盖语言资源文件。
- SyntecIDE 1.44.0+ 已把专案开启/新增收归 SyntecIDE，eHMI 只操作当前专案；不要继续按旧流程在 eHMI 内新建/切换专案。
- 同一画面内控件名唯一；`FileList`、`OCText`、`OCSimu` 的名称在控制器上跨页面也不能重复，否则后打开的元件可能不显示。
- `OCSimu` 全程序同时显示上限约 6 个（含标准人机）；`Meter` 半圆 + 全圆每画面最多 5 个；一个页面只支持一个 `CycleTable`，且画面档名不能含空白。
- `R5998` 只在 `Backgnd.xml` 生效，按“变为设定值”的上缘触发；触发后必须把 `R5998` 改回非设定值才能再次触发。
- 客制小键盘的 `SyntecKeyEvent_ENTER` / `SyntecKeyEvent_ESC` 应在按钮弹起时触发；`Pr3251` 必须为触控屏。
- K 变量只读；L 变量是持久化 Registry。`L3980~L3999` 是 XMLDB 第 1 组档名，写入前先确认不会覆盖现场正在使用的档名。
- Button 的“是否按下/弹起”在 `10.118.47` 之后只改变显示效果，不再触发 Action；需要动作时用“按钮按下时/弹起时”。
- 受密码保护动作在新版本有 512 字符上限；超长会存档但控制器不执行。

### 6. 静态校验

```powershell
& "$SkillRoot\scripts\Test-EhmiFiles.ps1" `
  -DiskCPath $DiskC `
  -RelativePath 'OpenCnc Shared\OCRes\Screen\MONITOR\BRW_MONITOR_MAIN.XML','OpenCnc Shared\OCRes\CHT\String\String_OcRes_CHT.xml'
```

脚本覆盖：

- 文件存在、非空、严格 UTF-8 可读；
- XML 可解析；
- `ScreenTemplate` 的 `.scr` 是否有 `ScreenInfo/Name`，`Browser Name` 目标是否存在；
- `ScreenTemplate` / `CustomXml` 是否误用了对方的切页或 CustomXml 专用 Action；
- Fenu 名、`Position` 1–10、重复位置；
- 同一文件内重复 `ID`、重复 `Message ID`、重复 Fenu 名；
- `ActionList` 的 `Value` 是否为正整数，并提示是否位于 `Backgnd.xml`；
- XMLDB `Cycle` 重名、`String` 格式缺 `Length`；
- `SyntecKeyBoard.xml` 是否包含关键保留名称；
- 修改后文件与备份的差异是否只落在预期范围（需配合 diff）。

静态校验失败时先恢复备份，不进入运行态。

### 7. 运行态验收

只在本地模拟器或用户明确授权的环境执行：

```powershell
& "$SkillRoot\scripts\Invoke-CncMonCheck.ps1" `
  -DiskCPath $DiskC `
  -Restart `
  -Keys 'F4' `
  -CapturePath 'D:\work\ehmi-f4.png'
```

验收矩阵：

1. 目标文字/控件可见且位置正确；
2. 按键动作可执行，目标页/弹窗可打开；
3. 再次返回主画面，未卡在测试页；
4. 相邻未修改功能（如 F3）无回归；
5. 目标语言正确，不显示 `STR::` 原始键；
6. 其他分辨率/语言若在需求内，也逐一检查；
7. 元件特有检查：`R5998` 可再次触发、XMLDB 可存/读、客制小键盘 Enter/Esc 正常、K/L 显示实时更新、开机画面比例正确。

没有截图或等效运行证据时，只能报告“静态修改完成，运行态未验证”。

### 8. 输出结果与回退

输出至少包含：

- 修改前后的绝对路径；
- 每份备份及清单路径；
- 改动摘要和关键节点；
- 静态校验结果；
- 运行态截图/日志与验收结论；
- 仍存在的副本、未验证语言或已知限制；
- 恢复命令或恢复步骤。

## 分支：Fenu 与字符串

1. 先用 `Shift+F12` 确认当前页面的画面档名与 Fenu 名。
2. 在 `StdMMIRes\Common\CncFenu.xml` / `CncFenu5.xml` 找到标准定义，确认 5/8/10 键形态。
3. 在 `OCRes\Common\CustomFenu\ModifyFenu` 与 `AttachFenu` 搜索同名 Fenu；比较文件内容、哈希、修改时间。
4. 修改标题时同步目标语言资源；同一 `Message ID` 的所有活动定义都要检查。
5. 修改 `Link` / `Action` 时，确认目标画面/Fenu 存在；画面样板用 `ShowScreen`，`AppData` 画面档用 `CUSTOMXML_*`，且能返回。
6. 运行态按目标 F 键，确认打开目标页，再返回主画面。

## 分支：标准画面客制

1. 找到 `StdMMIRes` 中的原画面，确认文件名及布局。
2. 通过 eHMI 的客制功能复制到 `OCRes`，或用现有工程约定创建同名客制副本。
3. 确认新副本已被 eHMI 项目树/运行态识别；`Shift+F12` 能看到新路径。
4. 只改新副本；标准文件哈希保持不变。
5. 验证标准画面仍未被修改，且新画面可由原入口打开。

## 分支：元件与 Action

- 先确认元件是否有实体（宽高位置）还是不可视（`R5998`、`Link`、`Group`）。
- 所有元件属性最终都落到 XML 节点；属性中文名下方会显示英文节点名。
- Action 可以串联多个；执行顺序有意义，不要随意重排。
- Action 兼容性先看画面模型，再看写法：

| 类别 | 可用于 | 典型动作 |
|---|---|---|
| 通用 | `CustomXml` 与 `ScreenTemplate` | 切 Fenu、切参数群组、装置填值、键盘、Plugin、属性变更中由标准人机统一处理的部分 |
| `CustomXml` 专用 | `OCRes\Common\AppData` 画面档 | `CUSTOMXML_*`、`POPUPXML_*`、`CUSTOMATTR_*`、`CUSTOMFILE_*`、`CUSTOMTABLE_*` |
| `ScreenTemplate` 专用 | `OCRes\Screen\<Name>` 画面样板 | `ShowScreen`、`PushAnchorScreen`、`PopAnchorScreen`、`SetVariantValue`、`TriggerEvent` |

- `ShowScreen` 的 Arg1 使用 `.scr` 内 `ScreenInfo/Name`；不是 `Scr_*.xml` 文件名，也不是目录名。
- `PushAnchorScreen` / `PopAnchorScreen` 最低 `10.118.39`；`TriggerEvent` 最低 `10.118.60L / 10.118.66F / 10.118.70`，且只作用于当前画面元件。
- `Action` 有旧版纯文本与新版 `Name + Arg` 两种写法；“新写法”不等于“画面样板专属”，仍要看动作是否受当前模型支持。
- 不要对 `CustomXml` 使用 `ShowScreen`，也不要对 `ScreenTemplate` 使用 `CUSTOMXML_*`。需要跨模型时先新增/客制对应模型，再做入口。
- 具体元件属性、Action 名称和参数见 `references/customization.md`。

## 分支：XMLDB

1. 在 `OCRes\Common\Schema\*.xml` 定义 `Cycle name="CustomXMLDBData"`（eHMI 用）。
2. 每个 `Field` 写 `Name`、`InputStorage`、`InputFormat`；字符串必须写 `Length`。
3. `.cyc` 由控制器生成在 `OpenCNC\GNcFiles`；不要手工编辑。
4. `CUSTOMXML_CUSTOMFILESYSTEM` 打开文件管理页；再用 `CUSTOMFILE_*` 动作。
5. `CUSTOMFILE_OPENFILE` 会先把当前 R 值存到 `L3980` 记录的旧档，再打开新档；首次开机或换档时注意旧档被覆盖。
6. 需要“不保存当前值、直接加载”时用 `CUSTOMFILE_LOADFILE`；需要另存时用 `CUSTOMFILE_SAVEAS`（eHMI 选单没有时在“自行定义”里填）。
7. MACRO 侧：`DBOPEN` → `DBLOAD`；新档先 `DBNEW` → `DBINSERT` → `DBSAVE`；切主程序/M30/Reset 后重新 `DBOPEN`。

详见 `references/advanced.md`。

## 分支：客制小键盘

- 默认文件名 `SyntecKeyBoard.xml`，放在 `OCRes\Common\AppData`；所有输入框会自动弹出，无需逐个加 Action。
- 显示输入值：Label 名称 `SYNTECKEYBOARDVALUE`；显示范围提示：Label 名称 `SYNTECKEYBOARDRANGEHINT`。
- 数字/字母/符号：`SyntecKeyEvent_<字符>`；Enter：`SyntecKeyEvent_ENTER`；Esc：`SyntecKeyEvent_ESC`；退格：`SyntecKeyEvent_BACKSPACE`；清除：`SyntecKeyEvent_CLEAR`。
- 切换到另一键盘：`LoadAnotherKeyBoard_<file>.xml`。
- 非默认文件名：在输入框 XML 中加 `<CustomKeyBoard>example.xml</CustomKeyBoard>`。
- `Pr3251` 必须为触控屏；部分版本还需 `MMISetting.xml` 的 `EnableKeyBoard=1` 或 P6N1。

## 分支：开机画面、扩充参数与横屏

- 第一开机画面：`Bootcepc.bmp`；DOS 系统 16 色位图，CE 系统 24 位位图；按 `Pr3227` 分辨率准备，U 盘走系统管理更新。
- 第二开机画面：`SB_logo.bmp`，`800x530`（15 寸 `1024x698`），24 位 BMP，放在 `DiskC\OCRes\Common\Image`，用 eHMI/SyntecIDE 打包安装。
- 扩充参数：`PARAMEXT.PXT`，格式 `[3401] title= value= min= max=`；`Pr3401~3420` 对应 `R81~R100`（可 bit 化），`Pr3421~3460` 对应 `R801~R840`（不可 bit 化），`Pr5001~5500` 对应 `#5001~#5500`。字符串放 `OCRes\<LANG>\String\ParamExt_<LANG>.xml`。
- 横屏：改 `Backgnd.xml` 的 `Backgnd_Layout`、`Pan_Backgnd` 与未知属性 `LayoutWidth`；控制器 `LCDSetting` 设分辨率，`Pr3227=0` 依硬件分辨率。

## 分支：K/L/Q/J 变量

- K：`NcStateTable`，只读状态；如 K4 控制器状态、K5 模式、K6 工件数、K19 G01 倍率、K30 G00 倍率、K101~ 机械坐标。
- L：`Registry Data`，持久化；`L0~L3899` 用户区（`Pr3228=1` 时 `L2100~L3100` 归刀具管理），`L3900~L3999` XMLDB 档名，`L4070~L4099` 执行中加工程序名。
- Q：`CoordinateStateTable`，按轴群取坐标/状态，如 `Q1,$1`。
- J：`Servo Device State`，按轴向取伺服状态。
- `DisplaySource` / `InputDevice` 的写法必须与变量类型、轴群/轴向参数匹配；K 不能写。

## 分支：机械坐标教导

- 在 Fenu 按钮的 `Action` 中使用 `MachineCoordTeachEnter`。
- 操作者先点选目标输入框，再按教导 F 键；系统把当前机械坐标写入该输入框。
- 严格依赖输入焦点；禁止放在无输入焦点的监控画面或 NC 编辑器画面。
- 单 Z、多 Z、多通道的按键层级不同；按设备配置验证。

## 分支：eHMI Agent

官方 Agent 有三种模式：

| 模式 | 用途 | 是否写文件 |
|---|---|---|
| Plan | 建立/查看/修改画面档规划 | 否 |
| Layout | 依规划产生画面档 SVG 预览 | 否 |
| Agent | 实际编辑画面与 Fenu | 是，发送消息后才执行 |

边界：

- 必须联网、授权账号、同意条款、额度充足。
- Plan/Layout 只支持画面档；Fenu 只能在 Agent 模式处理。
- Plan/Layout 的“下一步”只会切换模式、带引用和预填文字，不会自动发送或写入；必须由用户发送消息。
- 引用卡只带入当回合；中断回复不会自动回滚已开始的 eHMI 操作，清除/重启会丢失会话、Plan/SVG。
- 当前支持 18 类元件：7 类基础元件完整支持，11 类进阶元件仅基础属性（大小/位置等）。
- 基础元件：Button、Display、Label、Panel、Picture、Input、ListInput；进阶元件：Lamp、CoordBox、CheckBox、RadioBox、Meter、FileList、OCText、OCSimu、CycleTable、NcEditor、OCChart。
- Action 绑定目前只覆盖 Button（按下/放开/焦点）、Input 与 ListInput（焦点）；Display、Label、Panel、Picture 不支持 Action。
- Fenu 建立/编辑仅支持 Agent 模式；可在标准 Fenu 空位加按钮或建立纯客制 Fenu。Fenu 名区分大小写，支持 5/8/10 键。
- 不支持图片素材生成、自动翻译、完整项目导航图、跨画面批量修改。
- 一次以一个画面或一个 Fenu 为目标；多画面可引用，但不保证批量修改。
- 还原是单向的，不能恢复“还原”本身；Agent 修改后仍必须备份、静态校验和运行验收。

## 分支：DLL 补丁门禁

只有同时满足以下条件才允许：

- 用户明确要求或授权；
- 已证明 XML、Action、Fenu、配置项无法实现；
- 输入 DLL 的版本、SHA-256、架构已记录；
- 有原始文件备份；
- 补丁脚本使用符号/IL 特征定位，不写死会随版本漂移的 RVA；
- 输出为新文件，先静态 diff，再替换；
- 能在模拟器完整启动并验证目标功能与相邻功能；
- 失败可立即恢复原 DLL。

禁止：盲改字节、跨版本复用补丁、无备份覆盖、把成功启动当作功能通过。

## 常见失败

| 现象 | 优先检查 |
|---|---|
| 保存后界面不变 | 改错层级/副本；进程未重启；语言不对；后置重复定义覆盖；实际加载的是另一画面模型 |
| XML 无法解析 | 标签闭合、属性引号、编码/BOM；立即恢复备份 |
| 进程启动失败 | 最近修改的 XML/资源；恢复备份后二分定位 |
| 按键能显示但打不开页面 | `Action` 与画面模型是否匹配；`Action` 名、参数、目标画面/Fenu 是否存在 |
| 页面空白/退出 | 画面入口、父容器、控件事件或图片路径 |
| 显示 `STR::...` | 字符串 ID 缺失、语言文件错误、ResMap 未更新 |
| Fenu 改了没变 | 改到标准层/错误 Fenu 文件；`ModifyFenu` 与 `AttachFenu` 混淆；5/8/10 键形态不匹配 |
| 客制画面找不到 | 看模型：`ScreenTemplate` 在 `Screen\<Name>` 且有 `.scr`；`CustomXml` 在 `Common\AppData`；用 `Shift+F12` 确认 |
| `R5998` 只触发一次 | 没有把 `R5998` 改回非设定值；元件不在 `Backgnd.xml` |
| XMLDB 存不进去 | `Cycle name` 不是 `CustomXMLDBData`；未先 `DBINSERT`；`L3980` 旧档被覆盖；字符串缺 `Length` |
| 客制小键盘不弹 | `Pr3251` 非触控屏；文件名/路径不对；`EnableKeyBoard` 未开 |
| 图形模拟/文件列表不显示 | 元件跨页面重名；OCSimu 超过 6 个；页面未正确注册 |
| 多语言丢失 | 改错语言；eHMI 与外部编辑器同时改；同一 ID 重复定义 |
| 补丁 DLL 崩溃 | 版本不匹配、IL 特征误命中、依赖解析目录不对；恢复原文件 |

## 依赖

- Windows 10/11 x64。
- PowerShell 5.1+（脚本兼容 Windows PowerShell）。
- SyntecIDE 1.44.0+（可选；负责当前专案、标准画面客制、可视化编辑、ResMap/翻译与安装包；eHMI 不再自行新增/切换专案）。
- 本地 `CncMon32.exe` 与对应 `DiskC` 工作区（运行态验收）。
- `Mono.Cecil` / `dotnet`（仅在获准做托管 DLL 补丁时需要）。
- 联网 eHMI Agent（可选；需要研发权限并同意条款；Plan/Layout 不写文件，只有 Agent 模式执行修改）。

## 参考资料

- `references/architecture.md`：目录层级、画面/Fenu/元件/Action/字符串/变量/XMLDB/Agent 结构模型。
- `references/customization.md`：七课培训提炼、元件属性、Action 清单、画面/Fenu/字符串配方。
- `references/advanced.md`：XMLDB、K/L/Q/J、客制小键盘、开机画面、扩充参数、横屏、机械坐标教导、Agent 边界。
- `references/recipes.md`：常用分支的可执行步骤与排错顺序。
- `references/verification.md`：静态检查、运行验收、功能专项验收与回退清单。
- `scripts/Get-EhmiWorkspace.ps1`：盘点工作区、双画面模型、Fenu、字符串、Schema、键盘/背景等候选文件。
- `scripts/Backup-EhmiFiles.ps1`：按相对路径备份并生成 SHA-256 清单。
- `scripts/Test-EhmiFiles.ps1`：XML/重复 ID/Fenu 位置/ActionList/XMLDB/键盘校验。
- `scripts/Invoke-CncMonCheck.ps1`：重启 CncMon32、发送按键、截图。

### 参考范围与声明

- 这是一个非官方的社区 Agent Skill，不隶属于 SYNTEC。
- 公开版不附带厂商手册原文、内部知识库链接、客户工程或专有二进制。
- 版本相关行为应在目标控制器、已授权手册与本地模拟器中再次确认。
- 本轮公开版整理日期：2026-12-12。
