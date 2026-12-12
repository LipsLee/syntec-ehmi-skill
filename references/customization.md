# eHMI 七课提炼、元件与 Action 手册

本文把 eHMI 培训材料、官方手册主题与已复核的 Action 行为压缩成可执行知识。详细结构见 `architecture.md`，XMLDB/变量/进阶功能见 `advanced.md`。

开始任何画面客制前，先按 `Shift+F12` 和文件结构判定模型：

- `ScreenTemplate`：`OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`，切页用 `ShowScreen`；
- `CustomXml`：`OCRes\Common\AppData\<Name>.xml`，切页用 `CUSTOMXML_<Name>.xml`；
- 标准画面：在 `StdMMIRes`，只读，先经 eHMI/SyntecIDE 复制客制。

## 1. 七课主线

### 第 1 课：认识 eHMI

必须建立的概念：

- HMI = Human Machine Interface；eHMI = 编辑人机界面的工具。
- eHMI 客制是“对标准产品做定制”：替换标准部件、增加特殊功能、调整交互与外观。
- 模拟器是控制器系统的 PC 版，用于开发测试；`CncMon32` 是常见运行程序。
- `Shift+F12` 在模拟器中显示当前页面的画面档名、按键列名和路径，是定位“真正加载文件”的第一工具。
- 模拟器有 `DiskC\OpenCnc Shared`；控制器通常没有，`OCRes`/`StdMMIRes` 直接在 `DiskC` 下。
- `OCRes` 是客制层，优先级高于标准层；`StdMMIRes` 只读。
- SyntecIDE 是 All-in-One 工具：eHMI、PLC、Macro、操作记录器、示波器、参数编辑、模拟器。
- eHMI 也可独立安装使用；路径不要太深，建议管理员权限。SyntecIDE 1.44.0+ 起由 SyntecIDE 统一开/建专案，eHMI 只操作当前专案。
- 打包：选择 `OCRes` 为打包目录，安装目的地通常 `DiskC`，填写安装名称和版本号；包名不可随意改。

### 第 2 课：画面档与按键列

必须掌握：

- 新建画面：先选 `画面档 (CustomXml)` 或 `画面样板 (ScreenTemplate)`；输入档名 → 双击打开 → 设置画面属性 → 拖元件 → 保存。
- 画面档名只能字母/数字/符号，不能中文；命名要能表达功能，便于维护。
- 画面大小默认 `800x470`；弹窗按内容设 `200x200` 等，不必占满。
- 首次启动模拟器时，如果 `OpenCnc Shared` 下没有 `OCRes`，模拟器会自动生成；`CHS`/`CHT` 只生成一个，取决于 `Pr3209`。
- 两套客制画面：
  - `CustomXml`：`DiskC\OCRes\Common\AppData\<Name>.xml`（模拟器加 `OpenCnc Shared\`），用 `CUSTOMXML_*`；
  - `ScreenTemplate`：`DiskC\OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`，用 `ShowScreen`；
  - 培训个别页写 `DiskC\OpenCNC\OCRes\...`，以实际备份/官方手册为准。
- 按键列常见位置：
  - 控制器：`DiskC\OCRes\Common\CustomFenu`
  - 模拟器：`DiskC\OpenCnc Shared\OCRes\Common\CustomFenu`
- 两种客制方式：
  - 修改标准按键（ModifyFenu）：在标准 Fenu 上改；
  - 新建按键列（AttachFenu）：新增系统没有的 Fenu。
- 功能键形态：5/8 键（大部分控制器）、10 键（部分 220 系列）。
- Fenu 档案是一个“总档”，里面可以新增多个按键列；新建后默认 `New Fenu`，必须重命名。
- `+` 表示空位；点击可新增按钮；按钮可删除、剪切、复制、粘贴。
- 按钮属性重点：名称、位置、图文对齐、标题、图片、切换用背景图/色、文字色、背景色、状态、不回弹、连接、是否显示、动作、密码、不可视条件、启用条件。
- 上一页/下一页也是按钮，可设动作，但标题不可改。
- 按钮标题字号没有直接属性；需要通过字串/样式或版本支持的方式处理。
- 画面/Fenu 建立后不会自动显示；必须通过 `mainF3.xml`、`main.xml`、`Link`、`Action` 挂到入口。
- `mainF3.xml` 是开机首页；`backgnd.xml` 是背景；`main.xml` 是开机首按键列；`CncFenu.xml` 是 8 键总档，`CncFenu5.xml` 是 5 键总档。
- 改标准画面：把标准文件复制到 `OCRes` 同名路径，或在 `OCRes` 新建同名文件；`OCRes` 优先。
- 改标准 Fenu：复制到 `OCRes\Common\CustomFenu\ModifyFenu`，保留相同 Fenu 名；或新建同名文件。
- 按键列可以调用按键列（`连接` 或 `切换至功能键按键列` Action）；调用画面时，`CustomXml` 用 `CUSTOMXML_*`，`ScreenTemplate` 用 `ShowScreen`。

### 第 3 课：Button / Input / Action

Button 重点：

- 工具箱元件只能放在画面档，不能放在按键列。
- 名称可留空；显示文字是按钮标题。
- 边框颜色支持自定义 RGB；形状只有矩形/椭圆，eHMI 编辑区统一显示矩形，控制器/模拟器可显示椭圆。
- 图片仅 `bmp`/`jpg`；自动存到 `AppData\CUSTOMImage`；按按钮尺寸等比缩放。
- 按钮类型：预设/立体/平面；仅立体可设 3D 层级（最大 20 有效）。
- 不回弹：按下保持，再按一次弹起。
- 文字颜色 RGB；字形大小；9 种对齐。
- 位置从画面左上角 `(0,0)` 起，不能负数/小数；宽高为元件大小。
- 边框样式/背景色/是否显示。
- 显示来源 + 项目列表：按寄存器值切换文字、颜色、图片等；很多元件通用。
- Enter 触发：外部键盘 Enter 是否触发此按钮。
- 启用：关闭后灰白不可用；启用条件支持 `R/P/@/L`、`= > < !=`、AND/OR。
- 按下/弹起都可设动作；也可设密码保护动作。
- 装置赋值：Set/Invert/On/Off；支持 `R/P/@/L`。
- 是否按下：开机时是否执行按下动作，通常设否。
- 得到焦点/失去焦点可设 Action；焦点有黄色显示。
- Lock layout 锁定位置/大小；不可视条件只接受 R bit；可视条件与启用条件类似。

Input 重点：

- 输入格式：`Long`、`Long:#F`（培训写作 `?F` 作占位）、`Double:#F`、`String` 等。
- 输入装置：数据写入的寄存器。
- 输入范围：超出范围无法输入并提示。
- 可否输入/可输入条件。
- 显示星号：隐藏输入内容。
- 启用：关闭后不能选中/操作。
- 结束编辑时：按 Enter 后可执行 Action。

### 第 4 课：常用元件

| 元件 | 关键点 |
|---|---|
| Panel | 建立模块/区域底色；注意层次，通常最底层 |
| Label | 固定文字；不能随机改变（除非改客制） |
| Display | 按显示来源+项目列表显示不同文字/颜色 |
| Picture | 固定图片，仅 bmp/jpg，等比缩放 |
| Lamp | 按显示来源+列表项目显示不同图片 |
| Input | 输入并写入装置；格式/范围/条件 |
| ListInput | 下拉选单；项目数值写入装置；项目可带 Action |
| CoordBox | 机械/相对/绝对/剩余距离；可按轴群 |
| CheckBox | 方形勾选；选取/取消可设装置+动作 |
| RadioBox | 圆形单选；选取/取消可设装置+动作 |

### 第 5 课：进阶元件

| 元件 | 关键点 |
|---|---|
| Meter | 半圆/全圆/长条/直方；半圆+全圆每画面最多 5 个 |
| FileList | 指定目录、副档名、装置位址、选取动作；可把选中文件设为主程序 |
| OCText | 编辑/监视模式；编辑需 `comp_OCTFocus_NAME`，保存需 `comp_OCTSave_NAME` |
| OCSimu | 路径模拟；无游标/有游标/边走边画/不模拟；全程序最多约 6 个 |
| R5998 | 只看 `Backgnd.xml`；值变化触发 ActionList；上缘触发 |
| Link | PageUp/PageDown 切画面；不可视元件 |
| Group | 全选/互斥；按钮需 `HoldMode=True`；元件必须有唯一名称 |

### 第 6 课：XMLDB

- 目的：把大量参数存到 `.cyc`，用时只占少量 R 值。
- Schema 定义字段；`.cyc` 存多组值。
- eHMI 动作用 `CustomXMLDBData`；`CUSTOMFILE_*` 负责开档/存档/另存/删除/更名/汇入汇出。
- `CUSTOMFILE_OPENFILE` 会先把当前值存到 `L3980` 旧档，再打开新档；首次开机注意旧档被覆盖。
- `CUSTOMFILE_LOADFILE` 不保存当前值，直接加载。
- `CUSTOMFILE_SAVEAS`/`CUSTOMFILE_LOADFILE` 在 eHMI 选单没有时，用“自行定义”填。
- MACRO 侧 `DBOPEN`/`DBLOAD`/`DBSAVE`/`DBNEW`/`DBINSERT`/`DBDELETE`。

### 第 7 课：常用客制

- K 变量：只读状态；适合 Display/Lamp 显示。
- L 变量：持久化 Registry；`L3980` 是 XMLDB 档名，`L4070` 是当前 NC 程序名。
- 开机第一画面：`Bootcepc.bmp`；DOS 16 色/CE 24 位；按 `Pr3227`。
- 开机第二画面：`SB_logo.bmp`；`800x530`，15 寸 `1024x698`；24 位 BMP；`DiskC\OCRes\Common\Image`；打包安装。
- 扩充参数：`PARAMEXT.PXT`；`Pr3401~3420`/`Pr3421~3460`/`Pr5001~5500`；字符串 `ParamExt_<LANG>.xml`。
- 客制小键盘：`SyntecKeyBoard.xml`；`SYNTECKEYBOARDVALUE`；`SyntecKeyEvent_*`；`Pr3251`。

## 2. 工程建立与打包

### 2.1 SyntecIDE

1. 官网下载 SyntecIDE，放在短路径（如 `D:\SyntecIDE`），解压。
2. 运行 `SyntecIDE.exe`；首次新增专案需登录新代账号。
3. 选择控制器版本/软件（培训示例 `HC_15C_K_W32_10.118.72A`，实际按项目）。
4. 下载完成，首次启动模拟器；若模拟器无法启动，检查 SI 是否在根目录/路径是否过深。
5. 菜单：
   - 档案：载入 MB/SB 备份、新增/开启专案；MB 备份不能启动模拟器；
   - 视窗：模拟器视窗、专案资讯、进阶模式；
   - 搜寻：XML 档名、资源（R/@/#/A）；
   - 工具：建立安装档、界面语言。

SyntecIDE 1.44.0+ 已把 eHMI 的专案开/建入口收归 SyntecIDE；在 eHMI 内看到旧的“开启专案/开启单档”入口时，不要据此建立旧流程。

### 2.2 eHMI

- 菜单栏、工具栏、工具箱、作业区、专案浏览器、属性/字串/元件浏览器。
- 旧版开启专案只能选 `DiskC` 文件夹；SyntecIDE 1.44.0+ 由 SyntecIDE 管理当前专案。
- 保存：单个保存/全部保存；标题 `*` 表示未保存。
- 单档模式不能编辑多语言；多语言必须在专案模式。
- eHMI 载入工程后不要在外部编辑器改同一批 XML；eHMI 保存会覆盖外部修改。
- 多语言字符串在专案模式下编辑后会立即保存，不会等画面 XML 保存。

### 2.3 打包

1. 用 SyntecIDE 的 `工具 → 建立安装档`；eHMI 内旧的“打包安装档”已停止维护。
2. 打包目录通常选 `OCRes`；安装目的地通常 `DiskC`。
3. 安装名称/版本号自定义，用于控制器软件安装显示。
4. 生成包在打包目录根目录；拷贝到 U 盘，控制器软件安装。
5. 包名不可自行修改。

## 3. 画面档操作

### 3.1 新建

1. 先在 SyntecIDE 选择要建 `画面档 (CustomXml)` 还是 `画面样板 (ScreenTemplate)`；SyntecIDE 1.44.0+ 由专案入口统一新增。
2. 输入档名（字母/数字/符号，不能中文）。
3. 双击打开 eHMI；画面样板会生成 `.scr` 和 `Scr_*.xml`，不要只编辑其中一个。
4. 设置画面属性：名称、宽高、权限。
5. 从工具箱拖元件；设置属性；保存。

### 3.2 画面大小

- 标准最大 `800x470`；
- 机器人常见 `800x300`/`800x430`；
- 弹窗按内容设宽高；
- 画面样板一/二最低 `10.118.39`，样板三最低 `10.118.82E`；样板一/三按可用区域/分辨率等比缩放，样板二按设定宽高显示；
- 用 eHMI 新增画面会弹出大小选择；用 SI 新增不会。

### 3.3 常用编辑

- 新增元件：工具箱拖到编辑区；默认 `70x20`。
- 删除：右键/Delete/元件浏览器。
- 复制/剪贴/粘贴：可跨页签；每次粘贴偏移 `(5,5)`。
- 多选：Ctrl+点击或框选；全选 Ctrl+A。
- 对齐：左/中/右/上/中/下；等宽/等高/等大小；等间距；水平/垂直置中。
- 层次：上移/下移/最上层/最下层；新建元件默认更上层。
- 隐藏色块：Ctrl+P；不影响 XML。
- 元件可视模拟：Ctrl+O；只影响编辑区。
- 搜寻文字/元件名称；单档模式不支持。
- 不可视元件区域：eHMI 3.10.0+，显示 `R5998`、`Link` 等。

### 3.4 属性编辑

- 双击元件/按键打开属性；属性下方显示英文 XML 节点名。
- 颜色：调色盘或直接输入 `R,G,B`；预设颜色表示不指定。
- 多语言文本：点 `...` 生成 `STR::` ID；编辑多语言窗口；`\n` 换行；繁简转换。
- 图片：路径相对画面档；复制到 `CUSTOMImage`；仅 bmp/jpg；bmp 8/24 bit；可生成/编辑图片。
- 未知属性：eHMI 不认识的节点，可在“未知属性”里直接编辑 XML；格式错误会提示。

## 4. Fenu 操作

### 4.1 新建/修改

1. `修改标准按键` 或 `新建按键列`。
2. 选择 5/8/10 键。
3. 输入总档名（不能中文）。
4. 新增/重命名按键列。
5. 点击 `+` 新增按钮；设置名称/位置/标题/图片/颜色/状态/连接/Action/密码/条件。
6. 保存。

### 4.2 常用属性

- 位置：1–10，对应 F1–F10；不可重复。
- 标题：字面值或 `STR::`；当前语言由 `Pr3209`。
- 图文对齐：9 种；图片/文字比例；`10.120.43`/`12.0.3`+ 支持图文分离。
- 图片：仅 bmp/jpg；自动存 `CUSTOMImage`。
- 切换用背景图/色：连续点击时交替显示。
- 状态：不启用则灰白不可点。
- 不回弹：保持按下，再按弹起。
- 连接：切换到某个 Fenu。
- 是否显示：与启用状态不同。
- 动作：与元件 Action 相同。
- 密码：可设正确/错误动作。
- 不可视条件：只接受 R bit。
- 启用条件：R/P/@/L；`= > < !=`；AND/OR。

### 4.3 复制/调用

- 同时打开两个 Fenu 档，在元件浏览器复制按键列，到另一档粘贴并重命名。
- 按键列调用按键列：`连接` 或 `切换至功能键按键列`。
- 按键列调用画面：按模型选择 `CUSTOMXML_*` 或 `ShowScreen`，不要只看 UI 上“切换至客制画面档”的字样。

## 5. 元件详解

### 5.1 Button

| 属性 | 说明 |
|---|---|
| 按钮类型 | 预设/立体/平面；仅立体可设 3D |
| 3D 层级 | 最大 20 有效 |
| 不回弹 | 按下保持，再按弹起 |
| 形状 | 矩形/椭圆；椭圆不支持平面 |
| Enter 触发 | 外部键盘 Enter 是否触发 |
| 启用 | 关闭灰白不可点 |
| 按钮按下时/弹起时 | 可设装置+Action+密码 |
| 是否按下 | 开机是否执行按下动作，通常否 |
| 得到/失去焦点 | 可设 Action；焦点黄色 |
| Lock layout | 锁定位置/大小 |
| 不可视条件 | R bit=1 隐藏 |
| 可视条件 | 多条件 AND/OR |

版本坑：

- `10.118.47` 之后，“是否按下”只改变显示，不触发 Action；
- 新版本密码动作 512 字符上限；
- `10.118.38+` 可用列表项目按状态执行不同 Action；
- 不要在按下/弹起 Action 中切换同一显示来源，否则可能产生预期外行为。

### 5.2 Input

- 输入格式：`Long`、`Long:#F`、`Double:#F`、`String`；
- 输入装置：`R/P/@/#/L` 等；
- 输入范围：常数/R 值；
- 可否输入/可输入条件；
- 显示星号；
- 结束编辑时 Action；
- 提示标签/提示图片；
- 空白字串处理：接受/忽略/询问。

### 5.3 Display / Lamp

- `DisplaySource` 决定读哪个装置；
- `DisplayFormat` 决定显示格式；
- `ListItem` 按值切换文字/颜色/图片；
- 未设显示来源时，列表项目无功能；
- 列表项目数据大小：旧版 5120，新版 65535。

### 5.4 ListInput

- `项目数值` 选中后写入输入装置；
- `项目标题` 列表显示名；
- `动作` 选中时执行；
- `显示来源+列表项目` 可反向显示当前值；
- 触控有效范围在新版本为整个 ListBox，不只是倒三角。

### 5.5 Meter

- 半圆：数值范围，起始 180→0；
- 长条：左→右；
- 直方：下→上；
- 正圆：任意起始角；
- 区段颜色按数据区间；
- 半圆+全圆每画面最多 5 个。

### 5.6 FileList

- `显示目录`：完整路径，`\` 不能少；模拟器指 PC 目录，控制器指控制器目录；
- `装置位址`：选中文件名写入 R（建议）或 `STR?` 存全路径；
- `选取时动作`：双击文件；
- `副档名类型`：过滤；
- 可用 Action：`comp_FileLtStoreFocusItem_name`、`NewFile`、`DelFile`、`RenameFile`、`CopyFile`、`Focus`、多选/全选/取消/选取；
- 名称跨页面唯一，否则后打开的可能不显示；
- 总栏宽与元件宽度不一致时自动调整/截断；
- 不支持网络文件夹；
- 中文档名用 UTF-8。

### 5.7 OCText

- 编辑/监视模式；
- `装置位址` 存文件名（建议 R）；
- 编辑模式不能直接编辑/保存，需要按钮 Action：
  - `comp_OCTFocus_NAME`
  - `comp_OCTSave_NAME`
- 名称跨页面唯一；
- 中文档名用 UTF-8。

### 5.8 OCSimu

- 模拟方式：无游标/有游标/边走边画/不模拟；
- `装置位址` 存文件名；
- 象限/绘图平面/视角/可视范围；
- 名称跨页面唯一；
- 全程序约 6 个上限；
- 可用 `comp_OCSRefresh_NAME`/`Step`/`Continu`/`Abort`/`Focus`。

### 5.9 CoordBox

- 机械/相对/绝对/剩余距离；
- 多轴群可用 `AxisGroupSource`：
  - 0 全部；
  - 1 第一轴群；
  - 2 第二；
  - 4 第三；
  - 8 第四；
  - 3=1+2，5=1+4；
- `PageSize` 默认 5，>5 可能超出；
- PageDown 会让所有 CoordBox 一起翻页。

### 5.10 Group

- 只支持 Button/CheckBox/RadioBox；
- 所有成员必须有唯一名称；
- 全选：指定一个全选元件；
- 互斥：同组只能选一个；
- 同一 Group 只能一种 Rule（SelectAll 或 Mutex）；
- Button 需 `HoldMode=True`；
- 因互斥取消的勾选只显示取消，不执行取消动作；
- 可加“无选取”成员实现全部取消。

### 5.11 R5998

- 只在 `Backgnd.xml` 生效；
- 拖入后不可视，元件浏览器显示 `ActionList`；
- 属性：`Value` + `Actions`；
- 值从非设定值变为设定值时触发一次；
- 触发后必须改回非设定值才能再次触发；
- `10.118.89+` 支持带引数 Action。

## 6. Action 详解

### 6.1 切换画面

| Action | 参数/说明 |
|---|---|
| 切换至客制页面 | 仅 `CustomXml`；画面名不带 `.xml`；行为显示 `CUSTOMXML_xxx.xml` |
| 切换画面 `ShowScreen` | 仅 `ScreenTemplate`；Arg1 为 `.scr` 的 `ScreenInfo/Name` |
| 画面队列 `PushAnchorScreen` / `PopAnchorScreen` | 仅 `ScreenTemplate`；`10.118.39+` |
| 触发当前画面事件 `TriggerEvent` | 仅 `ScreenTemplate`；`10.118.60L / 10.118.66F / 10.118.70+` |
| 切换至设定工件坐标系页面 | 无参数；`ShowMenuWorkPieceCord` |
| 切换至执行加工页面 | 无参数；`ShowMenuRun` |
| 切换至 XMLDB 档案处理页面 | `CustomXML_CustomFileSystem` |
| 弹出指定页面视窗 | 仅 `CustomXml`；画面名 + W/H/X/Y；`PopUpXml_...` |
| 关闭弹出视窗 | `DoExitPopup` |
| 关闭弹出视窗（回上一层 Fenu） | 默认行为；不返回用 `DoExitPopupWithoutFenu` |

判断原则：

- `CUSTOMXML_*` / `POPUPXML_*` 与 `ShowScreen` 不可跨模型混用。
- `ScreenTemplate` 的入口是 `.scr`，不是单独的 `Scr_*.xml` 或 `Brw_*.xml`。
- `ShowScreen` 使用画面名，不自动吃 XML 文件名或目录名。

### 6.2 切换 Fenu / 参数

| Action | 参数/说明 |
|---|---|
| 切换至功能键按键列 | Fenu 名，不带 `.xml`；`CUSTOMFENU_main` |
| 切换至客制参数页面 | 参数群组名；`CUSTOMPARAM_param1` |

### 6.3 变更属性

| Action | 说明 |
|---|---|
| 变更目前画面档元件属性 | 背景色/文字色/边框色/回弹/启用/显示/图片/标题；只对客制画面有效 |
| 变更功能键按键属性 | 指定 Fenu 按钮的背景色/文字色/回弹/启用/显示/图片/标题 |
| 变更人机上方标题文字 | 改当前画面标题 |
| 变更背景元件 | 改 `Backgnd.xml` 元件属性 |

注意事项：

- 元件名称必须唯一；
- 标准画面（执行加工等）不响应“变更目前画面档元件属性”；
- 变更功能键属性时，目标按钮名称要与 Fenu 里的 `name` 一致。

### 6.4 加工档

| Action | 说明 |
|---|---|
| 执行扩充 G 码 | 输入 G 码，立即执行；需确认就绪/非加工等条件 |
| 指定主程序档名 | 指定程序名，后续启动加工 |
| 指定主程序装置 | 从 R/L 读取程序名，动态指定 |

### 6.5 装置

| Action | 说明 |
|---|---|
| 装置填值 | 直接填值/bit on/bit off/bit invert/加一/减一；只支持整数；支持 R/P/@/#/L |
| 装置备份与调用（XMLDB） | 打开 XMLDB 文件管理 |

### 6.6 其他

| Action | 说明 |
|---|---|
| 功能键动作加密 | 密码正确/错误动作；密码不能为空 |
| 键盘开关 | 新代键盘/Windows 键盘/WinCE；模拟器不一定可用 |
| 呼叫 Plugin | 外部程序 |
| 重置 | 触发 S32，系统复位 |
| 变更目前画面档表格 | CycleTable 相关 |
| 自行定义 | 填 DLL 动作名；3.37+ 支持 Arg/Ret |
| 客制小键盘 | `CustomKeyBoard`；`SyntecKeyEvent_*` |
| 机械坐标教导 | `MachineCoordTeachEnter` |

### 6.7 模型兼容速查

| 动作/类别 | `CustomXml` | `ScreenTemplate` |
|---|---|---|
| 通用 Action（Fenu、参数、装置、键盘、Plugin） | 可用 | 可用 |
| `CUSTOMXML_*`、`POPUPXML_*` | 可用 | 不可用 |
| `ShowScreen`、`PushAnchorScreen` / `PopAnchorScreen` | 不可用 | 可用 |
| `SetVariantValue` | 不依赖画面模型，但官方列于画面样板能力 | 可用 |
| `TriggerEvent` | 不可用 | 可用，且只影响当前画面 |

动作支持与画面模型不匹配时，常见现象是按钮能按下、属性也显示，但页面不切换或功能无反应。先查模型，再查名称和参数。

## 7. 字符串与多语言

### 7.1 查看/编辑

1. 打开专案。
2. 字串浏览器 → 展开 `OCRes` → 双击语系。
3. 直接编辑内容，自动保存；该保存独立于画面 XML 的“保存”。
4. 工具 → 双语系对照，可并排比较/编辑。
5. `Ctrl+F` 搜寻；可按内容排序找空白。

### 7.2 新增语言

- 右键 `OCRes` → 新增语系（微软/百度翻译）；
- 选择语系（Pr3209 相对值）；
- 选择是否从现有语系拷贝；
- 选择是否立即翻译；
- 翻译需联网 + AppID/Key；3.43.0+ 才恢复微软翻译。

### 7.3 修改标准字符串

- 标准 `Common/CHT/CHS` 字符串在 `StdMMIRes`；
- 在 eHMI 中编辑标准字符串，会自动在 `OCRes` 生成同名覆盖档；
- 不会修改 `StdMMIRes`；
- 同一 ID 可能在多个文件/多处定义，必须全部检查。

### 7.4 常见坑

- 只改 CHT，实际运行 CHS/ENG；
- 同一 `Message ID` 后置定义覆盖前置；
- `STR::` ID 不存在，界面显示原键；
- 外部编辑器与 eHMI 同时改，多语言丢失；
- 自动翻译结果需要人工校对。

## 8. 典型配方

### 8.1 新建一个客制画面并挂到 F5

1. 确认画面模型：`Shift+F12` 看当前页面路径。
2. 若用画面样板，在 `OCRes\Screen\<Name>` 建 `TEST1.scr` + `Scr_TEST1.xml`；若用画面档，在 `OCRes\Common\AppData` 建 `TEST1.xml`。
3. 拖 Label/Picture/Input/CoordBox 等，设置属性。
4. 保存，确认 XML UTF-8。
5. 在目标 Fenu（ModifyFenu 或 AttachFenu）的 F5 按钮加匹配动作：画面样板用 `ShowScreen` + 画面名 `TEST1`；`CustomXml` 用 `CUSTOMXML_TEST1.xml`。
6. 若 F5 没有按钮，先在空位 `+` 新增。
7. 保存，重启 `CncMon32`，按 F5 验证；再返回主画面。

### 8.2 修改标准 Fenu 的 F4 标题

1. `Shift+F12` 确认 Fenu 名和当前页面。
2. 在 `StdMMIRes\Common\CncFenu.xml`/`CncFenu5.xml` 找到 F4 定义。
3. 在 `OCRes\Common\CustomFenu\ModifyFenu` 找同名 Fenu；没有则复制相关 `Fenu` 节点到新文件。
4. 确认 `Position=4`、`Title` 是字面值还是 `STR::`。
5. 改字面值或目标语言字符串；检查同 ID 所有定义。
6. 保存，静态校验，重启，按 F4 看标题和动作。

### 8.3 标准画面客制

1. 在 `StdMMIRes` 找到原画面。
2. 复制到 `OCRes` 对应路径，文件名可保持同名（覆盖）或按工程约定新名。
3. 用 `Shift+F12`/运行态确认加载的是客制副本。
4. 只改副本；标准文件哈希不变。
5. 从原入口打开，验证布局/动作/返回。

### 8.4 R5998 弹窗

```xml
<ActionList>
  <Value>1</Value>
  <Actions>
    <Action>PopUpXml_TEST.xml_W=300_H=200_X=250_Y=135</Action>
    <Action>CUSTOMDEV_R5998=0</Action>
  </Actions>
</ActionList>
```

1. 复制标准 `Backgnd.xml` 到 `OCRes\Common\AppData`（按轴群数选 `Backgnd_2.xml` 等）。
2. 在 `</Screen>` 前加入 `ActionList`。
3. 确认 `R5998` 由 PLC/按钮从非 1 变 1。
4. 验证只触发一次；复位后可再次触发。

### 8.5 Group 互斥

1. 给所有成员设置唯一 `Name`。
2. 选中元件 → 右键“群组” → 互斥群组。
3. 加入成员，确定。
4. 若用 Button，设 `HoldMode=True`。
5. 运行验证：选一个，其他自动取消；取消动作不会因互斥而执行。

## 9. 版本/兼容性速查

| 项目 | 版本/限制 |
|---|---|
| 画面样板一/二 | 控制器 `10.118.39+` |
| 画面样板三 | 控制器 `10.118.82E+` |
| `ShowScreen` / `SetVariantValue` | `10.118.39+` |
| `TriggerEvent` | `10.118.60L` / `10.118.66F` / `10.118.70+` |
| SyntecIDE 专案管理 | `1.44.0+` 由 SyntecIDE 统一开/建专案 |
| eHMI 打包安装档 | 已停止维护，改用 SyntecIDE 建立安装档 |
| Button “是否按下”触发 Action | `10.118.47` 之前；之后只改显示 |
| 密码动作长度 | 新版本 512 字符上限 |
| Button 按状态执行不同 Action | `10.118.38+` |
| 图文分离 | 控制器 `10.120.43`/`12.0.3+`，eHMI `3.42.0+` |
| OCSimu 上限 | 全程序约 6 个 |
| Meter 半圆+全圆 | 每画面 5 个 |
| FileList/OCText/OCSimu 名称 | 跨页面唯一 |
| CycleTable | 每页一个；档名无空格 |
| 微软翻译 | eHMI 3.43.0+ |
| R5998 带引数 Action | `10.118.89+` |
| eHMI XML 编码 | 仅 UTF-8 |
| 客制小键盘 | Pr3251 触控屏；Enter/Esc 按钮弹起 |

## 10. 培训考核案例

该页是 2026-12-04 新人培训的 EHMI 综合应用题，能代表“画面 + Action + PLC + Macro + 变量”的联动方式。

### 题 1：客制引导画面

- 画面包含工件示意图、加工参数输入（长、宽、倒角 R、G00 速度、进给 F）。
- 输入值实时写入 `R1000~R1005`。
- 放置机械坐标/工件坐标显示控件（CoordBox）。
- 固定标签、提示字串、功能键支持 CHS/CHT，随 `Pr3209` 切换。
- 参考做法：客制 `TEST1`，把打开动作挂到“首页 F1 → F5”；使用 Label/Picture/Input/CoordBox；Label 多语言。

### 题 2：加工档案与 R5998

- `FileList` 读取 `\DiskC\OpenCNC\NcFiles`，双击档案通过 Action 指定为主程序。
- `OCSimu` 对选中程序做刀路模拟。
- `Backgnd.xml` 配置不可视 `R5998`；PLC 置 1 时弹窗/跳转，并自动清零复位。
- 参考做法：客制 `TEST2`，挂到“首页 F1 → F6”；使用 FileList/OCSimu/Button/R5998；PLC 写 `R5998=1` 触发。

### 题 3：eHMI → PLC → Macro 状态链

目标链路：

```text
eHMI Button
  -> Action SetRegister R100=1
  -> PLC 扫描/互锁（主轴停止、非加工）
  -> 驱动电磁阀/夹头，到位后 R101=1
  -> Macro 读取 @101(R101)，等待完成
  -> G10 L2 / 刀具补偿更新，写 @102=1
  -> eHMI Display/Lamp 显示“完成”
  -> 复位 Action 清零 R100/R101/R102
```

要求：

- PLC 互锁：只在主轴停止且非加工状态（S0 OFF）响应 R100；
- Macro：`WHILE`/`WAIT()` 监控标志位，10 秒超时 `ALARM`；
- eHMI：Lamp 按状态变色（等待黄、动作蓝、完成绿、超时红）；
- 参考做法：客制 `TEST3`，挂到“首页 F1 → F7”；使用 Display/Label/Button/Input/Lamp；`cnc.lad` + `G0600` 宏程序。

这个案例说明：eHMI 只负责“输入/显示/触发”，真正的互锁、动作、超时和补偿要由 PLC/Macro 完成；排查时应按 `R 值 -> PLC -> Macro -> R 值 -> 画面` 的顺序定位。
