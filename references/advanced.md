# eHMI 进阶客制：XMLDB、变量、小键盘、开机画面与 Agent

本文覆盖 eHMI 培训进阶主题与实操案例，适用于已掌握画面/Fenu/Action 基础后的客制。

## 1. XMLDB

### 1.1 解决什么问题

XMLDB 把“多组参数”存进 `.cyc` 文件，需要时按组号加载到少量 R/@/L 变量，避免为每组参数长期占用大量寄存器。

典型场景：

- 料仓/刀具/工件有多组速度、姿态、动作；
- 焊接/切割不同工件有多组工艺参数；
- 客户参数需要保存/调用/另存。

### 1.2 两个组成

| 组成 | 作用 | 路径 |
|---|---|---|
| XML Schema | 定义 `Cycle`、`Field`、地址、格式、默认值 | `OCRes\Common\Schema\*.xml` |
| `.cyc` | 实际存储多组值 | `OpenCNC\GNcFiles` |

### 1.3 Schema 模板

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

要点：

- eHMI `CUSTOMFILE_*` 使用 `Cycle name="CustomXMLDBData"`；不要随意改名。
- 五组扩展：`CustomXMLDBData2`~`5`，搭配 `CUSTOMFILE_CYCLE1`~`5`。
- XMLDB 参考资料同时出现 `<Storage>` / `<Format>` 与 `<InputStorage>` / `<InputFormat>` 两种标签写法。以当前 XMLDB 编辑器实际导出、现有工程主流格式和运行态为准，不要直接批量改名。
- 一个 Schema 文件可以多个 `Cycle`，但 `Cycle name` 不能重复；重复时不保证用哪个。
- 字符串必须写 `Length`；否则保存/加载可能失败或截断。
- `DefaultValue` 可省略；省略时按类型默认 0/空。
- `InputStorage` 支持 `R`、`@`、`L`、`XL`；`Long` 只支持 R/@/L，`Double`/`Variant` 主要 @。

### 1.4 eHMI 动作

| 动作 | 说明 | 注意事项 |
|---|---|---|
| `CUSTOMXML_CUSTOMFILESYSTEM` | 打开文件管理 | 路径是 `GNcFiles` |
| `CUSTOMFILE_NEWFILE` | 新建 cyc | 输入档名；不存在则按默认值建 |
| `CUSTOMFILE_OPENFILE` | 自动加载选中档 | 先把当前值存到 `L3980` 旧档 |
| `CUSTOMFILE_LOADFILE` | 加载焦点档 | 不先保存当前值 |
| `CUSTOMFILE_SAVEFILE` | 保存当前值到预设档 | 预设档由 `L3980` 决定 |
| `CUSTOMFILE_SAVETO` | 另存到焦点档 |  |
| `CUSTOMFILE_SAVEAS` | 另存为新档名 | eHMI 选单无则“自行定义” |
| `CUSTOMFILE_COPYFILE` | 复制 |  |
| `CUSTOMFILE_DELFILE` | 删除 | 焦点档=预设档会警告 |
| `CUSTOMFILE_RENFILE` | 更名 | 焦点档=预设档会警告 |
| `CUSTOMFILE_IMPORTFILE` | 汇入 |  |
| `CUSTOMFILE_EXPORTFILE` | 汇出 |  |

### 1.5 “开旧档覆盖旧档”的坑

`CUSTOMFILE_OPENFILE` 的语义是：

1. 把当前 R 值保存到 `L3980` 记录的“旧档”；
2. 再把焦点选中的新档加载进来。

如果 `L3980` 记录的是上次的档名，而现场已经改动过当前值，第一次“开旧档”可能把旧档内容覆盖成当前值。

规避：

- 首次开机/换档前确认 `L3980`；
- 需要“不保存当前值、直接加载”时用 `CUSTOMFILE_LOADFILE`；
- 在交付说明里写清楚“开旧档会先保存当前值”；
- 对关键参数先做文件备份。

### 1.6 MACRO 指令

| 指令 | 语法 | 功能 | 备注 |
|---|---|---|---|
| `DBOPEN` | `@n = DBOPEN("file.cyc")` | 打开 cyc | 返回组数 |
| `DBLOAD` | `DBLOAD(index)` | 读第 index 组到 Storage | 1 成功/0 失败 |
| `DBSAVE` | `DBSAVE(index)` | Storage 写回第 index 组 | `10.118.39+` |
| `DBNEW` | `@n = DBNEW("file.cyc")` | 新建空 cyc | 1/0/-1/-2 |
| `DBINSERT` | `@n = DBINSERT(index,"CycleName")` | 插入一组 | 1/0/-1/-2/-3 |
| `DBDELETE` | `@n = DBDELETE(index)` | 删除一组 | 1/0/-1/-2 |

执行顺序：

```text
DBOPEN -> DBLOAD -> 修改 Storage -> DBSAVE
DBNEW -> DBOPEN -> DBINSERT -> 修改 Storage -> DBSAVE
```

注意：

- `DBSAVE` 前必须 `DBOPEN` + `DBLOAD`；
- `DBNEW` 后不能直接 `DBLOAD`，先 `DBINSERT`；
- 同时只能打开一个 cyc；
- 切主程序/M30/Reset 后重新 `DBOPEN` + `DBLOAD`；
- `DBINSERT` 的第二个参数必须与 Schema 的 `Cycle name` 一致。
- 版本门禁：`DBSAVE` 为 `10.118.39+`；`DBNEW` / `DBINSERT` / `DBDELETE` 为 `10.118.56L`、`10.118.60F`、`10.118.66+`。

### 1.7 CycleTable

- eHMI 画面中的动态表格；
- 表格名称固定 `页面名称_CTable`；
- 每页只支持一个；
- 画面档名不能有空格；
- 保存时会生成 `TMP_CTableSchema`；必须复制并重命名，否则下次保存其他 CycleTable 会覆盖；
- 行数超过 eHMI 设定时，表格不显示超出部分，但 `.cyc` 仍会写入；
- 隐藏可用“移出视窗”或 `Height=0`；改回时要把所有 `Height=0` 改回非 0，否则 eHMI 打不开。

## 2. K/L/Q/J 变量

### 2.1 K 变量（NcStateTable，只读）

常用：

| K | 含义 | 备注 |
|---|---|---|
| K0 | 版本编号 |  |
| K1 | 实际进给速率 | LIU/min |
| K2 | 刀具号码 | 轴群独立时可能按 R781 |
| K3 | 实际主轴转速 | RPM |
| K4 | 控制器状态 | 0 未就绪/1 就绪/2 加工中/3 暂停/4 单节停止/5 ExecuteBlock/6 高速预解 |
| K5 | 控制器模式 | 2 自动/3 MDI/4 连续寸动/5 增量寸动/6 手轮/7 寻原点/102 暖机 |
| K6 | 加工工件数 | Cycle Start/换程序会清零 |
| K7 | 需求工件数 |  |
| K8 | 单件加工时间 | 秒 |
| K9 | 累计加工时间 | 秒 |
| K10 | 执行行号 |  |
| K19 | G01 进给百分比 | -500~500 |
| K21 | 主轴速度百分比 | 0~120 |
| K25 | 当前工件坐标系 | 1:G54... |
| K30 | G00 进给百分比 | -100~100；9999 表示 F0 |
| K56 | System Alarm | 0/1 |
| K57 | PLC Alarm | 0/1 |
| K58 | System Warning | 0/1 |
| K59 | PLC Warning | 0/1 |
| K101~120 | 机械坐标 | LIU |
| K141~160 | 相对坐标 |  |
| K181~200 | 绝对坐标 |  |
| K221~240 | 剩余距离 |  |
| K401~420 | 各轴速度 | BLU/min |
| K421~430 | 各主轴转速 | RPM |
| K431~450 | 各轴扭矩负载 | % |
| K451~460 | 各主轴扭矩负载 | % |

使用：

- Display/Lamp 的 `DisplaySource` 填 `K4`、`K19` 等；
- 可按状态用列表项目切换文字/颜色/图片；
- K 只读，不能作为 Input 写入；
- 轴群独立相关 K 值要看 `R781`/版本；新版本部分固定第一轴群。

### 2.2 L 变量（Registry Data，持久化）

| 范围 | 用途 |
|---|---|
| `L0~L2099` | 用户变量 |
| `L2100~L3100` | 用户变量；`Pr3228=1` 时刀具管理占用 |
| `L3101~L3899` | 用户变量 |
| `L3900~L3919` | XMLDB 第 5 组档名 |
| `L3920~L3939` | XMLDB 第 4 组档名 |
| `L3940~L3959` | XMLDB 第 3 组档名 |
| `L3960~L3979` | XMLDB 第 2 组档名 |
| `L3980~L3999` | XMLDB 第 1 组档名 |
| `L4010~L4029` | 刀具补偿/自动对刀相关 |
| `L4040~L4069` | 编辑中加工程序名 |
| `L4070~L4099` | 执行中加工档名 |
| `L4740~L4799` | 程序子文件夹名 |
| `L10100~L10119` | 执行中加工档名（同 L4070） |
| `L28000~L28017` | 外部坐标原点偏移 |
| `L28040~L32039` | 工件坐标系原点偏移 |

注意：

- 每个 L 变量 4 字节；字符串按 4 字节/变量存；
- V12 强制 UTF-8；
- `L3980` 是 XMLDB 的“当前档名”，跨关机保留；
- 不要把用户变量写到 `L3900~L3999` 或 `L4070~L4099`；
- 显示 L 字符串用 Display/Input 的 `L` 装置，必要时设置长度。

### 2.3 Q / J

- Q：`CoordinateStateTable`，如 `Q1,$1`；`$1` 表示第 1 轴群，`$0` 主系统。
- J：`Servo Device State`，第二参数可带轴向。
- Q/J 的可用编号随控制器版本/机型变化；查对应版本的变量表，不要跨版本硬套。

## 3. 客制小键盘

### 3.1 适用与限制

- 触控屏输入；`Pr3251` 必须为触控屏（如 1/2）。
- 默认文件 `SyntecKeyBoard.xml`，放在 `OCRes\Common\AppData`。
- 文件不存在时，输入框双击不会弹键盘，也没有提示。
- 键盘弹出后，画面其他功能不可用（警报/使用时间除外），关闭后才能继续。
- 建议高度 ≤280、长度 ≤800；太高会被移到输入框上方，仍放不下会超出屏幕。
- 从 `10.116.24A+` 单击输入框即可弹出，且可移动键盘位置。

### 3.2 画面元件

| 元件/属性 | 要求 |
|---|---|
| 输入值显示 Label | 名称必须是 `SYNTECKEYBOARDVALUE`（大写） |
| 范围提示 Label | 名称必须是 `SYNTECKEYBOARDRANGEHINT` |
| 数字/字母/符号按钮 | Action `SyntecKeyEvent_<字符>` |
| Enter | `SyntecKeyEvent_ENTER`，按钮弹起触发 |
| Esc | `SyntecKeyEvent_ESC`，按钮弹起触发 |
| Backspace | `SyntecKeyEvent_BACKSPACE` |
| Clear | `SyntecKeyEvent_CLEAR` |
| 分号 | `SyntecKeyEvent_SEMICOLON` |
| 切换键盘 | `LoadAnotherKeyBoard_<file>.xml` |

增量小键盘额外：

- `EDITINGVALUE`：显示原始值；
- `INCVALUE`：显示输入值；
- `INCREMENT`：切换增量/普通模式；
- 输入框 `<CustomKeyBoard Type="Increment">XXX.xml</CustomKeyBoard>`。

### 3.3 调用

- 文件名 `SyntecKeyBoard.xml`：所有输入框自动弹出，无需加 Action。
- 其他文件名：在输入框 XML 中加：

```xml
<CustomKeyBoard>example.xml</CustomKeyBoard>
```

- 需要两个键盘：在标准小键盘里加一个 `LoadAnotherKeyBoard_KB.xml` 按钮。

### 3.4 启用开关

- 12.0.2+：`P6N1`（MMISetting 无效）；
- `10.120.16O/10.120.24D/10.120.28A/10.120.29+`：可用

```xml
<MMISetting>
  <EnableKeyBoard>1</EnableKeyBoard>
</MMISetting>
```

路径 `DiskC\MakerData\KeyBoard\MMISetting.xml`。

### 3.5 验收

- 单击输入框弹出；
- 显示当前输入值；
- 显示输入范围（若配置）；
- 数字/小数点/负号/退格/Clear/Enter/Esc 正确；
- Enter 写回输入框并关闭；
- Esc 不写值并关闭；
- 键盘不遮挡输入框；
- 切换键盘/增量模式（若使用）正常。

## 4. 开机画面

### 4.1 第一开机画面

开机过程有两个画面：第一画面读黄条，第二画面读百分比。

第一画面：

- 文件名 `Bootcepc.bmp`；
- DOS 系统：16 色位图；
- CE 系统：24 位位图；
- 尺寸按 `Pr3227`（屏幕分辨率）；无 3227 时默认 `800x600`；
- 放 U 盘，插控制器 USB；
- 控制器：`系统 F10 → 系统管理 F4 → 下一页 F10 → 开机图档更新 F2`，选择文件；
- 不同控制器路径略有不同。

### 4.2 第二开机画面

- 文件名 `SB_logo.bmp`；
- `800x530`；15 寸 `1024x698`；
- 24 位 BMP；
- 路径 `DiskC\OCRes\Common\Image`（没有文件夹则新建）；
- 用 eHMI 打包该 `OCRes`，通过软件安装更新；
- 打包成功会生成 `package_*.zip`；若失败，用管理员权限运行。

### 4.3 验收

- 开机第一/第二画面显示正确；
- 比例不变形、不被裁切；
- 断电重启后仍生效；
- 未破坏标准启动流程。

## 5. 扩充参数

### 5.1 编号与地址

| 扩充参数 | 寄存器 | 程序变量 | 可 bit 化 |
|---|---|---|---|
| Pr3401~Pr3420 | R81~R100 | - | 是 |
| Pr3421~Pr3460 | R801~R840 | - | 否 |
| Pr5001~Pr5500 | - | #5001~#5500 | 否 |

系统预设已提供 Pr3401~Pr3420；Pr3421~3460 默认不在 `PARAMEXT.PXT`，需要手加。

### 5.2 `PARAMEXT.PXT`

```ini
[3401]
title = 刀库中的刀具数量(单位:把)
value = 10
min = 1
max = 30
```

注意：

- 不能写注解；上面只是手册说明；
- `title` 仅 DOS 有效；CE 需要另外字符串；
- `value` 初始值；
- `min`/`max` 范围；
- 参数要显示在参数页，必须完成“登录扩充参数”和“登录字符串”。

### 5.3 字符串

- 路径 `DiskC\OCRes\L\String\ParamExt_L.xml`；
- 繁体示例 `ParamExt_CHT.xml`；
- 默认显示字串如“扩充参数(R81)”没有实际意义，需要改成客户能理解的文字；
- 系统资料备份/汇入可带扩充参数。

### 5.4 验收

- 参数页能看到新参数；
- 显示字串正确；
- 初始值/最小值/最大值正确；
- 超出范围不能输入；
- 备份/还原后值保持；
- 对应 R/# 值正确。

## 6. 横屏/背景客制

案例：左侧控制器画面、右侧自定义面板（730CA）。

1. 客制 `OCRes\Common\AppData\Backgnd.xml`。
2. `Backgnd_Layout` 外观改为目标大小，如 `1600x550`。
3. 未知属性加 `<LayoutWidth>1600</LayoutWidth>`。
4. `Pan_Backgnd` 宽高改为 `1600x550`。
5. 右侧空白区加 Button 等客制元件。
6. 控制器 `LCDSetting` 设分辨率，如 `1360x768`。
7. `Pr3227=0`（依硬件分辨率）。
8. 导入 `Backgnd.xml`，重启验证。

验收：

- 背景/面板不重叠、不裁切；
- 控制器画面位置正确；
- 右侧按钮可点；
- 不同分辨率下布局可接受。

## 7. 机械坐标教导

Fenu 示例：

```xml
<?xml version="1.0" encoding="utf-8"?>
<Root>
  <Fenu name="[Fenu名稱]">
    <Escape>
      <State>Enable</State>
    </Escape>
    <Button name="btn_MachineCoordTeach">
      <Position>[按鈕位置]</Position>
      <Title>STR::MachineCoordTeach::MainEntry</Title>
      <TextImageRelation>
        <ImageAlign>8</ImageAlign>
        <TextAlign>8</TextAlign>
        <ImageRatio>0.7</ImageRatio>
        <TextRatio>0.3</TextRatio>
      </TextImageRelation>
      <Picture>..\..\Image\MachineCoordTeach.jpg</Picture>
      <ForeColor>255,255,255</ForeColor>
      <Action>MachineCoordTeachEnter</Action>
    </Button>
  </Fenu>
</Root>
```

规则：

- 先点选目标输入框，再按教导键；
- 严格依赖输入焦点；
- 禁止放在无输入焦点的监控画面/NC 编辑器；
- 单 Z、多 Z、多通道的 F 键层级不同；
- 当前操作轴群未就绪会提示“當前操作軸群狀態未就緒，無法執行教導！”；
- 排除：切换通道再切回、Esc 退出重进、联系工程师。

## 8. eHMI Agent

### 8.1 模式

| 模式 | 用途 | 写文件 |
|---|---|---|
| Plan | 建立/查看/修改画面档规划 | 否 |
| Layout | 生成画面档 SVG 预览 | 否 |
| Agent | 实际编辑画面/Fenu | 是 |

### 8.2 能力

- 自然语言（中/英）对话；
- Plan 可编辑/保存；
- SVG 可查看/缩放/下载；
- 引用卡：Plan/SVG/文档；只带入发送当回合；
- 模式切换、查看当前规划/预览、使用下一步提示不会自动发送消息；只有用户发送后才处理；
- 可中断、清除、导出 HTML、还原到某回合；
- 还原单向，不能恢复还原本身。

### 8.3 限制

- 必须联网；
- 授权账号 + 条款 + 额度；
- 清除/重启丢失会话与 Plan/SVG；
- 单次一个画面或一个 Fenu；
- Plan/Layout 不支持 Fenu；
- Fenu 只能由 Agent 模式建立/编辑；支持标准 Fenu 空位新增与纯客制 Fenu；Fenu 名区分大小写，支持 5/8/10 键；
- 18 类元件：7 基础完整，11 进阶仅基础属性；
- 7 类基础：Button、Display、Label、Panel、Picture、Input、ListInput；11 类进阶：Lamp、CoordBox、CheckBox、RadioBox、Meter、FileList、OCText、OCSimu、CycleTable、NcEditor、OCChart；
- Action 绑定：Button 支持按下/放开/焦点；Input、ListInput 支持焦点；Display、Label、Panel、Picture 不支持；
- 修改 `location`/`size` 时两者必须给完整 `x+y` 或 `width+height`；缺项会按 0 处理；
- 不支持图片素材生成、自动翻译、完整导航图、跨画面批量修改；
- 不相关 eHMI 的问题会被拒绝；
- 额度不足无法开始，处理中也可能停止。

### 8.4 使用建议

- 复杂需求先用 Plan 理清组件/布局；
- 用 Layout 让客户确认视觉；
- 最终写文件用 Agent；
- 每次只给一个画面/Fenu，明确名称、路径、目标；
- Agent 修改后仍要 `Test-EhmiFiles` + `CncMon32` 验收；
- Agent 不替代备份/回退。

### 8.5 `visibleRule` 语法

```text
(R100eq1)
(R100eq1ANDR200gt5)
(R100eq1)OR(R200gt5)
(R50.7eq1)
```

- 运算符必须小写：`eq`、`lt`、`gt`、`ge`、`le`；
- AND 写在同一组括号内，OR 连接不同括号组；
- Agent 文档列出的前缀为 `R`、`D`、`P`、`@`，位元访问仅明确列出 `R`。

## 9. 变量/XMLDB 常见错误

| 现象 | 原因 | 处理 |
|---|---|---|
| XMLDB 读取失败 | `Cycle name` 不对 | eHMI 用 `CustomXMLDBData` |
| 保存后读不回来 | 没 `DBINSERT` 就 `DBSAVE` | 先插入再保存 |
| 字符串截断 | 缺 `Length` | Schema 加长度 |
| 开旧档把旧档覆盖 | `CUSTOMFILE_OPENFILE` 先保存当前值 | 用 `LOADFILE` 或先确认 L3980 |
| 重启后档名变了 | L3980 持久化 | 首次开机做初始化 |
| 参数页没有新参数 | 没登录 PXT/字符串 | 补齐 `PARAMEXT.PXT` 和 `ParamExt_<LANG>.xml` |
| K 值写不进去 | K 只读 | 用 R/@/L 作为写入目标 |
| L 值写到刀具区 | `Pr3228=1` 时 L2100~L3100 被占用 | 换用户区 |

## 10. 待现场确认项

以下内容有资料依据，但不应在未看目标版本/工程时当作通用硬规则：

- XMLDB Schema 的 `<Storage>/<Format>` 与 `<InputStorage>/<InputFormat>` 并存；以 XMLDB 编辑器输出和当前工程既有格式为准。
- `CustomXMLDBData2~5` 与 `CUSTOMFILE_CYCLE1~5` 的五组对应关系来自工程实践；当前核心页面未再次列出，先看目标工程的 Schema 与 Action 配对。
- Fenu 客制层的 `ModifyFenu > AttachFenu > CusCncFenu` 优先级来自旧手册；同名 Fenu 并存时必须做运行态验证。
- 第二开机画面尺寸与位深按机型和 `Pr3227` 变化；`800x530` / 15 寸 `1024x698` 只能作为案例值。
