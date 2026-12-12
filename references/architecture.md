# Syntec eHMI 结构与运行模型

本文记录修改 eHMI 前必须理解的稳定结构。来源包括 SyntecIDE 1.48 行为分析、eHMI 3 手册主题、变量/XMLDB/小键盘资料、培训案例及现场验证。

## 1. 工作区就是控制器盘

eHMI 打开的工作区通常是：

```text
<Project>\DiskC
```

关键事实：

- `FrmEHMI.OpenWorkspace` 直接把工作区路径作为 `DiskC` 根；
- 工作区含 `Config.ini` 时读取 `[Template] Version`，否则版本来自当前工具/工程上下文；
- eHMI 保存的是该目录下的资源文件，不是独立数据库；
- SyntecIDE 主程序负责工程/备份/工具路由，eHMI 是其中一个文档编辑器；
- 控制器上通常没有 `OpenCnc Shared` 这一层，`OCRes` 和 `StdMMIRes` 直接在 `DiskC` 下。

因此：

- 对 `DiskC` 的修改会直接影响模拟器或部署包；
- SyntecIDE 1.44.0+ 已把专案开启/新增收归 SyntecIDE；eHMI 只操作当前专案，旧版“在 eHMI 内开专案/单档”的说明不能直接套用；
- 旧版 eHMI 的单档模式不能编辑多语言，且外部编辑器与 eHMI 同时改档会互相覆盖；
- 项目根不是 `DiskC` 本身，而是其父目录；备份、发布包和验证产物应放在 `DiskC` 外。

## 2. 目录分层

### 2.1 模拟器

| 路径 | 角色 | 是否可写 |
|---|---|---|
| `DiskC\OpenCnc Shared\StdMMIRes` | 标准资源 | 否 |
| `DiskC\OpenCnc Shared\OCRes` | 客制资源，主要编辑层 | 是 |
| `DiskC\OpenCnc Shared\StdMMIRes\Module` | 标准模块/插件资源 | 标准只读 |
| `DiskC\OpenCNC\Bin` | 运行程序与托管依赖 | 仅获准时 |
| `DiskC\OpenCNC` | PLC、Ladder、运行数据与 Bin | 按领域处理 |

### 2.2 控制器

| 路径 | 角色 | 是否可写 |
|---|---|---|
| `DiskC\StdMMIRes` | 标准资源 | 否 |
| `DiskC\OCRes` | 客制资源 | 是 |
| `DiskC\OpenCNC\Bin` | 运行程序 | 仅获准时 |
| `DiskC\OpenCNC` | PLC、Ladder、运行数据 | 按领域处理 |

`OpenCnc Shared` 是模拟器特有目录，不要把它当作控制器上的真实路径。

培训第 2 课个别页面曾把控制器画面/Fenu 写成 `DiskC\OpenCNC\OCRes\...`；同课总则与官方 eHMI 3 手册均使用 `DiskC\OCRes\...`。实际 SB/MB 解压后请以看到的目录和运行路径为准。

### 2.3 优先级

官方旧手册给出的层级优先级：

```text
OCRes > PrdMMIRes（如存在） > StdMMIRes
```

新版本可能只保留 `OCRes`/`StdMMIRes`。同名画面、Fenu、字符串都以客制层优先；但“优先级高”不等于“所有副本都会被加载”，仍要用 `Shift+F12`、运行态或文件哈希确认。

### 2.4 `OCRes` 内部结构

常见目录：

```text
OCRes
├─ Common
│  ├─ AppData          # CustomXml 画面、Backgnd.xml、SyntecKeyBoard.xml、SyntecParam.xml
│  ├─ CustomFenu
│  │  ├─ ModifyFenu    # 修改标准 Fenu
│  │  └─ AttachFenu    # 新建 Fenu
│  ├─ Image            # 图片、SB_logo.bmp
│  ├─ Schema           # XMLDB Schema
│  ├─ String           # 英文字符串
│  └─ ...
├─ CHS
│  └─ String
├─ CHT
│  └─ String
├─ Screen
│  ├─ <ScreenName>
│  │  ├─ <ScreenName>.scr      # ScreenTemplate 入口
│  │  ├─ Scr_<ScreenName>.xml  # Browser/布局
│  │  └─ Brw_*.xml             # 被引用的 Browser/子布局/标准资源
│  └─ <Category>               # 标准或客制标准画面
└─ <其他语言>
   └─ String
```

`Screen` 与 `Common\AppData` 不是同一模型的两个路径。前者通常承载 `ScreenTemplate`，后者承载 `CustomXml`；两者都要盘点，并用 `.scr`/`Browser` 结构和 `Shift+F12` 判定。

## 3. 画面模型

### 3.1 先判定模型

| 观察 | 判定 |
|---|---|
| 同目录有 `<Name>.scr`，内含 `ScreenInfo/Name` 与 `<Browser Name="Scr_*.xml">` | `ScreenTemplate` |
| `OCRes\Common\AppData\<Name>.xml`，入口使用 `CUSTOMXML_<Name>.xml` | `CustomXml` |
| 文件在 `StdMMIRes\Screen` 或模块 `Screen` 下 | 标准画面；只读，先复制客制 |
| `OCRes\Screen\<Category>\Brw_*.xml`，但没有同目录 `.scr` | 可能只是标准 Browser/子布局/资源，不能直接判定为客制入口 |

SyntecIDE 1.48 的 `Browsers.ScreenNavResolver` 明确区分：

- `ScreenTemplate`
- `CUSTOMXML`
- `STDScreen`
- `STDScreenCustomized`

画面是否支持自动生成导航 Action，不能只按文件夹或扩展名猜测；必须以 `.scr`、Action 和运行态一起确认。

### 3.2 `ScreenTemplate`（画面样板）

典型结构：

```text
DiskC\OpenCnc Shared\OCRes\Screen\<ScreenName>\<ScreenName>.scr
DiskC\OpenCnc Shared\OCRes\Screen\<ScreenName>\Scr_<ScreenName>.xml
DiskC\OpenCnc Shared\OCRes\Screen\<ScreenName>\Brw_*.xml      # 可选
```

`.scr` 是画面入口/配置，不是旧格式残留。SyntecIDE 1.48 `ScreenFactory` 生成的骨架为：

```xml
<ScreenSetting>
  <ScreenInfo>
    <Type>1</Type>
    <Name>MyScreen</Name>
  </ScreenInfo>
  <Screen>
    <Browser Name="Scr_MyScreen.xml" />
  </Screen>
</ScreenSetting>
```

样板二会在 `<Screen>` 下额外写 `Width` / `Height`。`ScreenInfo/Name` 是 `ShowScreen` 使用的画面名；`Scr_*.xml` 是 Browser/布局，不等同于画面名。

画面样板类型与版本：

| Type | 用途 | 大小/缩放 | 最低控制器版本 |
|---|---|---|---|
| 1 | 全幅画面 | 与 `Pan_BackBone` 对齐，不同时等比缩放 | `10.118.39` |
| 2 | 弹窗画面 | 按设定宽高/偏移显示，不做环境缩放 | `10.118.39` |
| 3 | 全屏幕画面 | 与屏幕分辨率对齐，不同时等比缩放 | `10.118.82E` |

样板一/二/三均可在 `ScreenInfo`、`Browser` 之外带事件与配置；`OnInit` 可用 Action 受版本限制（eHMI 3.33；控制器 `10.118.60O`、`10.118.66I`、`10.118.70C`、`10.118.73~`）。

`ScreenTemplate` 导航：

- 切页：`<Action name="ShowScreen"><Arg index="1">MyScreen</Arg></Action>`
- 推入/返回画面队列：`PushAnchorScreen` / `PopAnchorScreen`（`10.118.39+`）
- 触发当前画面事件：`TriggerEvent`（`10.118.60L`、`10.118.66F`、`10.118.70+`，仅当前画面内元件）
- 人机变量填值：`SetVariantValue`（仅 VAR/STR）

### 3.3 `CustomXml`（画面档）

典型结构：

```text
DiskC\OpenCnc Shared\OCRes\Common\AppData\<Name>.xml
```

特点：

- 单一 XML 画面，控件树通常在 `<Screen>` 内；
- 培训材料中的 `mainF3.xml`、`backgnd.xml`、客制弹窗、`SyntecKeyBoard.xml` 常在此；
- 切页 Action：`CUSTOMXML_<Name>.xml`；
- 弹窗 Action：`POPUPXML_<Name>.xml_W=_H=_X=_Y=_T=`；
- 元件属性变更：`CUSTOMATTR_*`；
- 不应用 `ShowScreen` 切换这类画面。

`CustomXml` 与 `ScreenTemplate` 不能通过改扩展名或移动目录互换；需要迁移时用 eHMI/SyntecIDE 新建对应模型并重新绑定入口。

### 3.4 关键标准画面与尺寸

标准画面最大 `800x470`；机器人控制器常见 `800x300`/`800x430`；弹窗按内容设置宽高。若项目已改成画面样板，以样板一/二/三自身的尺寸与缩放规则为准。

| 文件/名称 | 用途 |
|---|---|
| `mainF3.xml` | 控制器开机首页/标准首画面 |
| `backgnd.xml` | 背景画面；`Pan_Backgnd`、`Pan_Backbone`、`Pan_Status` 等 |
| `main.xml` | 开机首按键列 |
| `CncFenu.xml` | 8 键标准 Fenu 总档 |
| `CncFenu5.xml` | 5 键标准 Fenu 总档 |
| `SyntecParam.xml` | 标准参数群组档 |
| `SyntecKeyBoard.xml` | 默认客制小键盘 |
| `MMIConfig_Customer.xml` | 人机配置覆盖 |

这些标准入口在 `StdMMIRes` 中只读；客制副本必须进入 `OCRes` 并由实际入口加载。

## 4. Fenu 模型

### 4.1 类型与路径

| 类型 | 路径 | 说明 |
|---|---|---|
| 标准 8 键 | `StdMMIRes\Common\CncFenu.xml` | 8 键面板 |
| 标准 5 键 | `StdMMIRes\Common\CncFenu5.xml` | 5 键面板 |
| 修改标准 | `OCRes\Common\CustomFenu\ModifyFenu\*.xml` | 用相同 Fenu 名覆盖局部定义 |
| 新建 | `OCRes\Common\CustomFenu\AttachFenu\*.xml` | 系统没有的按键列 |
| 旧版 | `OCRes\Common\CusCncFenu.xml` / `CusCncFenu5.xml` | 旧规格 |

旧手册给出的优先级：`ModifyFenu > AttachFenu > CusCncFenu`。当前版本仍应以同名 Fenu 的实际加载与运行态确认；标准层只作为回退。

### 4.2 结构

```xml
<Root>
  <Fenu name="Example">
    <Escape>...</Escape>
    <Button name="OptionalName">
      <Position>4</Position>
      <Title>STR::Some::Key</Title>
      <Link>TargetFenuOrScreen</Link>
      <Actions>
        <Action Name="ShowScreen">
          <Arg Index="1">TargetScreen</Arg>
        </Action>
      </Actions>
    </Button>
  </Fenu>
</Root>
```

上例的 `ShowScreen` 适用于 `ScreenTemplate`。若目标是 `OCRes\Common\AppData` 画面，应改为：

```xml
<Action>CUSTOMXML_TargetScreen.xml</Action>
```

常见属性：

- `name`：Fenu/按钮名；
- `Position`：1–10，对应 F1–F10；
- `Title`：字面文本或 `Str::` / `STR::` 资源 ID；
- `Link`：切换到另一个 Fenu 或页面；
- `Action` / `Actions`：按下时执行的动作列表；
- `State` / `Visible` / `InvisibleDevice` / `EnableRule`；
- `ForeColor`、`BackColor`、`Picture`、`LightOnColor`、`HoldMode`。

### 4.3 按键群组

功能键有两种显示形态：

- 按键列：有左右翻页；
- 按键群组：只有一组，无翻页；按下后保持下压，与其他按键互斥。

不要把“按键群组”的 `HoldMode` 当成普通按钮的回弹模式。

## 5. 元件模型

元件分两类：

- 有实体：有宽高/位置，能在编辑区看到；
- 无实体：无宽高/位置，只能在元件浏览器或不可视元件区域看到（`R5998`、`Link`、`Group` 等）。

属性中文名下方会显示英文节点名；XML 节点名就是该英文名。

### 5.1 元件速查

| 元件 | 英文名 | 核心属性/注意 |
|---|---|---|
| 色块/面板 | Panel | 通常最底层；可作为区域底色 |
| 固定文字 | Label | 固定文字；支持多语言、自动换行 |
| 随装置文字 | Display | `DisplaySource` + `DisplayFormat`；可按列表项目切换文字/颜色 |
| 固定图片 | Picture | 仅 `bmp`/`jpg`；按元件大小缩放不变形 |
| 随装置图片 | Lamp | `DisplaySource` + 列表项目切换图片 |
| 输入框 | Input | `InputFormat`、`InputDevice`、`InputRange`、空白字串处理 |
| 下拉选单 | ListInput | 项目数值写入输入装置；项目可带动画 |
| 按钮 | Button | 形状/类型/3D/不回弹/密码/按下弹起 Action |
| 勾选框 | CheckBox | 选取/取消动作；可配 Group |
| 点选框 | RadioBox | 选取/取消动作；可配 Group |
| 量表 | Meter | 半圆/全圆/长条/直方；半圆+全圆每画面最多 5 个 |
| 坐标 | CoordBox | 机械/相对/绝对/剩余距离；可指定轴群 |
| 档案列表 | FileList | 目录、副档名、装置位址、选取动作；`STR?` 存全路径，`R?` 存文件名 |
| 档案检视 | OCText | 编辑/监视模式；`comp_OCTFocus_NAME`、`comp_OCTSave_NAME` |
| 图形模拟 | OCSimu | 路径模拟；全程序最多约 6 个；名称跨页面唯一 |
| 动态表格 | CycleTable | 每页一个；档名不能有空格；会产生 TMP Schema |
| NC 编辑 | NcEditor | NC 文本/教学生成 |
| 群组 | Group | 全选/互斥；按钮需 `HoldMode=True` |
| 换页链接 | Link | PageUp/PageDown 切画面；不支持前后台客制 |
| R5998 | ActionList | 只在 `Backgnd.xml` 生效；上缘触发 |

### 5.2 输入/显示格式

常见格式：

| 格式 | 说明 |
|---|---|
| `Long` | 整数 |
| `Long:L` / `Long:R` | 按 K12/K14 小数位 |
| `Long:#F` | 定点小数，3F 表示 3 位 |
| `Long:#H` | 16 进制 |
| `Long:TL` / `Long:IL` | 公/英制转换 |
| `Double` / `Double:#F` | 双精度 |
| `String` | 字符串 |
| `Time` / `Date` | 时间/日期 |

设备前缀：

- `R`：PLC R 寄存器；
- `P`：控制器参数；
- `@`：公用变量；
- `#`：系统变量；
- `L`：Registry；
- `D`：诊断；
- `K`：NcState；
- `Q`：CoordinateState，第二参数可带轴群 `$1`；
- `J`：Servo Device State，第二参数可带轴向。

### 5.3 可视/启用条件

- 可视条件：`(Collection)` 编辑器，多条件 AND/OR；
- 不可视装置：只接受 R bit（如 `R45.1`），为 1 时隐藏；
- 启用条件：支持 R/P/@/L 等，比较 `= > < !=`；
- 实际显示优先级：**可视条件 > 不可视装置值 > 是否显示**。

## 6. Action 模型

### 6.1 画面模型兼容矩阵

| 类别 | `CustomXml` | `ScreenTemplate` | 典型动作 |
|---|---|---|---|
| 通用 Action | 支持 | 支持 | 切 Fenu、切参数群组、装置填值、键盘、Plugin、复位 |
| CustomXml 专用 | 支持 | 不支持 | `CUSTOMXML_*`、`POPUPXML_*`、`CUSTOMATTR_*`、`CUSTOMFILE_*`、`CUSTOMTABLE_*` |
| ScreenTemplate 专用 | 不支持 | 支持 | `ShowScreen`、`PushAnchorScreen`、`PopAnchorScreen`、`SetVariantValue`、`TriggerEvent` |

不要仅凭“纯文本/Name+Arg”判断模型。旧式 Action 可以属于通用或 CustomXml；`ShowScreen` 虽然使用 `Name+Arg`，但只用于画面样板。

### 6.2 常用具体动作

| 动作/行为 | 说明 | 模型 |
|---|---|---|
| `CUSTOMXML_<screen>.xml` | 切换至 `AppData` 客制画面 | CustomXml |
| `ShowScreen` | 切换至指定画面名 | ScreenTemplate |
| `PushAnchorScreen` / `PopAnchorScreen` | 推入/返回画面队列 | ScreenTemplate |
| `SetVariantValue` | 写 HMI VAR/STR | ScreenTemplate |
| `TriggerEvent` | 触发当前画面内元件事件 | ScreenTemplate |
| `ShowMenuWorkPieceCord` | 切换至工件坐标系页面 | 通用 |
| `ShowMenuRun` | 切换至执行加工页面 | 通用 |
| `CustomXML_CustomFileSystem` | 打开 XMLDB 文件管理 | CustomXml |
| `PopUpXml_<screen>.xml_W=_H=_X=_Y=_T=` | 弹出指定 `AppData` 画面 | CustomXml |
| `DoExitPopup` | 关闭弹窗 | 通用 |
| `DoExitPopupWithoutFenu` | 关闭弹窗但不回上一层 Fenu | 通用 |
| `CUSTOMFENU_<name>` | 切换至客制 Fenu | 通用 |
| `CUSTOMPARAM_<name>` | 切换至客制参数页面 | 通用 |
| `CustomKeyBoard` / `<CustomKeyBoard>file.xml</CustomKeyBoard>` | 呼叫客制键盘 | 通用 |
| `SyntecKeyEvent_*` | 客制小键盘按键事件 | 通用 |
| `MachineCoordTeachEnter` | 机械坐标教导 | 通用/客制画面 |
| `CUSTOMDEV_R5998=0` | 将 R5998 清零 | 通用 |
| `comp_OCTFocus_NAME` / `comp_OCTSave_NAME` | OCText 编辑/保存 | 通用 |
| `comp_OCSRefresh_NAME` / `Step` / `Continu` / `Abort` / `Focus` | OCSimu 控制 | 通用 |

### 6.3 写法与示例

旧式无引数：

```xml
<Action>CUSTOMFENU_MainCustom</Action>
```

新式带引数：

```xml
<Action name="ShowScreen">
  <Arg index="1">MyScreen</Arg>
</Action>
```

规则：

- 旧版为纯文本，参数常拼在动作名里；
- 新版参数独立存放，Action 列表常只显示动作名；
- 同一按钮可串联多个 Action，顺序有意义；
- `Link` 与 `Action` 同时存在时，先以现有工程文件格式和运行态确认哪个生效；
- `ShowScreen` 的 Arg1 必须是 `.scr` 的 `ScreenInfo/Name`，不是文件名。

## 7. 字符串、语言与 ResMap

常见目录：

```text
OCRes\CHS\String
OCRes\CHT\String
OCRes\ENG\String
OCRes\Common\String
```

常见文件：

```text
String_OcRes_<LANG>.xml
String.xml
String_CncOps_<LANG>.xml
String_CncEngs_<LANG>.xml
ParamExt_<LANG>.xml
ResMap*.csv / ResMap*.xml
```

行为要点：

- `StringManager` 管理多语言；
- ResMap 支持 CSV 导入/导出，再写回语言目录；
- 同一文件可能有同一 ID 的多个定义；
- 后置定义可能覆盖前置定义；
- 只改一个语言目录不会自动同步其他语言；
- `STR::` / `Str::` 引用找不到 ID 时会显示原始键或空值；
- 在 eHMI 中直接修改标准字符串，会在 `OCRes` 生成同名覆盖档，不会改 `StdMMIRes`；
- 语言由 `Pr3209` 选择；`Common` 通常是英文/共用，`CHT` 繁体，`CHS` 简体。

## 8. 变量

### 8.1 K 变量（NcStateTable）

K 为只读状态变量。常用：

| K | 含义 |
|---|---|
| K0 | 版本编号 |
| K1 | 实际进给速率 |
| K2 | 刀具号码 |
| K3 | 实际主轴转速 |
| K4 | 控制器状态（0 未就绪、1 就绪、2 加工中、3 暂停、4 单节停止、5 ExecuteBlock、6 高速预解） |
| K5 | 控制器模式（2 自动、3 MDI、4 连续寸动、5 增量寸动、6 手轮、7 寻原点、102 暖机） |
| K6 | 加工工件数 |
| K8 | 单件加工时间（秒） |
| K19 | G01 进给百分比 |
| K21 | 主轴速度百分比 |
| K25 | 当前工件坐标系号码 |
| K30 | G00 进给百分比 |
| K101~K120 | 机械坐标 |
| K141~K160 | 相对坐标 |
| K181~K200 | 绝对坐标 |
| K221~K240 | 剩余距离 |
| K401~K420 | 各轴速度 |
| K421~K430 | 各主轴转速 |

轴群独立时，部分 K 值按 `R781` 指定轴群；新版本默认第一轴群。完整定义以目标版本的 K 变量表为准。

### 8.2 L 变量（Registry Data）

L 为持久化 Registry：

| 范围 | 用途 |
|---|---|
| `L0~L2099` | 用户变量 |
| `L2100~L3100` | 用户变量；`Pr3228=1` 时归刀具管理 |
| `L3101~L3899` | 用户变量 |
| `L3900~L3919` | XMLDB 第 5 组档名 |
| `L3920~L3939` | XMLDB 第 4 组档名 |
| `L3940~L3959` | XMLDB 第 3 组档名 |
| `L3960~L3979` | XMLDB 第 2 组档名 |
| `L3980~L3999` | XMLDB 第 1 组档名 |
| `L4040~L4069` | 编辑中加工程序名 |
| `L4070~L4099` | 执行中加工档名（与 `L10100~L10119` 同笔） |
| `L28040~L32039` | 工件坐标系原点偏移 |

每个 L 变量存放 4 字节；V12 强制 UTF-8。`L3980` 的旧档名会跨关机保留，首次开机 `CUSTOMFILE_OPENFILE` 要特别小心覆盖。

### 8.3 Q / J 变量

- Q：`CoordinateStateTable`，按轴群取坐标/状态，如 `Q1,$1`；
- J：`Servo Device State`，按轴向取伺服状态，如 `J...` + 轴向参数。

## 9. XMLDB

XMLDB 由两部分组成：

| 文件 | 作用 | 路径 |
|---|---|---|
| XML Schema | 定义 Cycle/Field、R/@/L 地址、格式、默认值 | `OCRes\Common\Schema\*.xml` |
| `.cyc` | 存储多组参数值 | `OpenCNC\GNcFiles` |

### 9.1 Schema

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Schema>
  <Cycle name="CustomXMLDBData">
    <Field>
      <Name>AboutR50Comment</Name>
      <InputStorage>R50</InputStorage>
      <InputFormat>Long</InputFormat>
      <DefaultValue>5</DefaultValue>
    </Field>
    <Field>
      <Name>AboutR51Comment</Name>
      <InputStorage>R51</InputStorage>
      <InputFormat>String</InputFormat>
      <Length>4</Length>
    </Field>
  </Cycle>
</Schema>
```

eHMI 的 `CUSTOMFILE_*` 动作固定使用 `Cycle name="CustomXMLDBData"`；五组扩展为 `CustomXMLDBData2`~`5`，并搭配 `CUSTOMFILE_CYCLE1`~`CUSTOMFILE_CYCLE5`。

### 9.2 eHMI 动作

| 动作 | 作用 |
|---|---|
| `CUSTOMXML_CUSTOMFILESYSTEM` | 打开文件管理页 |
| `CUSTOMFILE_NEWFILE` | 新建 cyc 档 |
| `CUSTOMFILE_OPENFILE` | 自动加载选中档；先把当前值存到 `L3980` 旧档 |
| `CUSTOMFILE_LOADFILE` | 加载焦点档，不先保存当前值 |
| `CUSTOMFILE_SAVEFILE` | 保存到当前预设档 |
| `CUSTOMFILE_SAVETO` | 另存到焦点档 |
| `CUSTOMFILE_SAVEAS` | 另存为新档名（选单无则自定义） |
| `CUSTOMFILE_COPYFILE` | 复制 |
| `CUSTOMFILE_DELFILE` | 删除 |
| `CUSTOMFILE_RENFILE` | 更名 |
| `CUSTOMFILE_IMPORTFILE` / `EXPORTFILE` | 汇入/汇出 |

### 9.3 MACRO

| 指令 | 作用 |
|---|---|
| `DBOPEN("file.cyc")` | 打开 cyc，返回组数 |
| `DBLOAD(index)` | 读取第 index 组到 Storage |
| `DBSAVE(index)` | 将 Storage 写回第 index 组（10.118.39+） |
| `DBNEW("file.cyc")` | 新建空 cyc |
| `DBINSERT(index,"CycleName")` | 插入一组 |
| `DBDELETE(index)` | 删除一组 |

规则：

- `DBSAVE` 前必须先 `DBOPEN` + `DBLOAD`；
- `DBNEW` 后不能直接 `DBLOAD`，要先 `DBINSERT`；
- 同时只能打开一个 cyc；
- 切主程序、M30、Reset 后需重新 `DBOPEN`。

## 10. 进阶客制

### 10.1 客制小键盘

- 默认 `OCRes\Common\AppData\SyntecKeyBoard.xml`；
- `Pr3251` 必须为触控屏；
- `SYNTECKEYBOARDVALUE`：显示输入值；
- `SYNTECKEYBOARDRANGEHINT`：显示输入范围；
- `SyntecKeyEvent_<char>`、`_ENTER`、`_ESC`、`_BACKSPACE`、`_CLEAR`；
- `LoadAnotherKeyBoard_<file>.xml`；
- 非默认文件名需在输入框加 `<CustomKeyBoard>file.xml</CustomKeyBoard>`；
- 键盘建议高 ≤280、长 ≤800；
- Enter/Esc 在按钮弹起时触发；
- 新版本可用 `MMISetting.xml` 的 `EnableKeyBoard` 或 P6N1 控制启用。

### 10.2 开机画面

- 第一开机画面：`Bootcepc.bmp`；DOS 16 色，CE 24 位；按 `Pr3227` 分辨率；
- 第二开机画面：`SB_logo.bmp`；`800x530`，15 寸 `1024x698`；24 位 BMP；放 `DiskC\OCRes\Common\Image`；
- 第二画面用 eHMI/SyntecIDE 打包 `OCRes` 安装。

### 10.3 扩充参数

- `PARAMEXT.PXT`，不能写注解；
- `[3401] title=... value=... min=... max=...`；
- `Pr3401~3420` → `R81~R100`（可 bit 化）；
- `Pr3421~3460` → `R801~R840`（不可 bit 化，默认 PXT 没有，需要手加）；
- `Pr5001~5500` → `#5001~#5500`；
- 字符串 `OCRes\<LANG>\String\ParamExt_<LANG>.xml`。

### 10.4 横屏/背景

- `Backgnd.xml` 的 `Backgnd_Layout`、`Pan_Backgnd`；
- 未知属性 `LayoutWidth`；
- 控制器 `LCDSetting` 设分辨率，`Pr3227=0`；
- 详细参数按实际 `Backgnd.xml`、`LCDSetting` 与分辨率验证。

### 10.5 机械坐标教导

```xml
<Button name="btn_MachineCoordTeach">
  <Position>...</Position>
  <Title>STR::MachineCoordTeach::MainEntry</Title>
  <Action>MachineCoordTeachEnter</Action>
</Button>
```

- 必须先点选输入框，再按教导键；
- 禁止放在无输入焦点的监控/NC 编辑画面；
- 单 Z、多 Z、多通道的层级不同。

## 11. eHMI Agent

| 模式 | 用途 | 写文件 |
|---|---|---|
| Plan | 画面档规划 | 否 |
| Layout | 画面档 SVG 预览 | 否 |
| Agent | 实际编辑画面/Fenu | 是 |

限制：

- 必须联网、授权账号、同意条款、额度充足；
- Plan/Layout 只支持画面档，不支持 Fenu；
- 18 类元件：7 类基础完整支持，11 类进阶仅基础属性；
- Action 绑定仅 Button（按下/放开/焦点）、Input、ListInput（焦点）；Display/Label/Panel/Picture 不支持；
- Fenu 只能由 Agent 模式编辑；可在标准 Fenu 空位加按钮或建纯客制 Fenu，名称区分大小写；
- 不支持图片素材生成、自动翻译、完整项目导航图、跨画面批量修改；
- 一次一个画面或一个 Fenu；
- 会话/Plan/SVG 清除后不保留；还原单向。

## 12. 版本与兼容性

- eHMI 3.x 仅保证 UTF-8 XML；非 UTF-8 会在开档时报错。
- `ScreenTemplate` 样板一/二最低 `10.118.39`；样板三最低 `10.118.82E`。
- `ShowScreen` / `SetVariantValue` 从 `10.118.39` 起；`TriggerEvent` 从 `10.118.60L / 10.118.66F / 10.118.70` 起。
- SyntecIDE 1.44.0+ 统一管理专案；eHMI 的“新增/开启专案、开启单档、最近专案”入口已停用或改为只操作当前专案。
- eHMI 自身的“打包安装档”已停止维护；安装包由 SyntecIDE 的“建立安装档”生成。
- Button 的“是否按下”在 `10.118.47` 之后只改变显示，不触发 Action。
- 受密码保护动作在新版本有 512 字符上限。
- `OCSimu` 全程序约 6 个上限；`Meter` 半圆+全圆每画面 5 个上限。
- `FileList`、`OCText`、`OCSimu` 名称跨页面必须唯一。
- `CycleTable` 每页一个，档名不能含空格。
- 微软翻译在 eHMI 3.41.1 及以前因协议更新不可用；需 3.43.0+。
- `R5998` 在 `10.118.89+` 支持带引数 Action。
- eHMI 与外部编辑器不要同时改同一批 XML。

## 13. 证据优先级

1. 当前工程实际文件和运行态截图/`Shift+F12`；
2. 当前版本 eHMI 代码/反编译行为（尤其 `ScreenNavResolver` / `ScreenFactory`）；
3. 官方 eHMI 3 手册、Actions、变量/XMLDB/小键盘页面；
4. 2026 EHMI 培训 PPT 与课程页；
5. 历史项目记录、培训试题；
6. 单台机器经验。

公开版只保留可复核的行为结论，不附带反编译源码、内部路径或厂商离线手册。
