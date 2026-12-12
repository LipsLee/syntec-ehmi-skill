# eHMI 分支配方

所有配方都遵循同一顺序：

```text
盘点 -> 备份 -> 解析目标 -> 最小修改 -> 静态校验 -> 运行验收 -> 交付
```

路径同时存在“模拟器”和“控制器”两套形态：

- 模拟器：`DiskC\OpenCnc Shared\OCRes`、`DiskC\OpenCnc Shared\StdMMIRes`
- 控制器：`DiskC\OCRes`、`DiskC\StdMMIRes`

以下示例以模拟器为主；控制器把 `OpenCnc Shared\` 去掉即可。

先判定画面模型，再选 Action：

- `ScreenTemplate`：`OCRes\Screen\<Name>\<Name>.scr` + `Scr_<Name>.xml`，切页用 `ShowScreen`。
- `CustomXml`：`OCRes\Common\AppData\<Name>.xml`，切页用 `CUSTOMXML_<Name>.xml`。
- 标准画面只读；先复制客制，再用 `Shift+F12` 确认实际加载的是哪一份。

## 1. 修改画面布局或控件

### 适用

- 调整控件位置、尺寸、颜色、字体；
- 新增/删除按钮、标签、显示框、输入框；
- 修改控件数据源、显示条件或事件；
- 创建新的客制画面。

### 步骤

1. 用 `Get-EhmiWorkspace.ps1` 定位 `Screen` 与 `Common\AppData` 两套画面根。
2. `Shift+F12` 确认当前页面的真实画面名、路径与实际入口。
3. 按 `.scr` + `Scr_*.xml` 判定 `ScreenTemplate`，或按 `AppData` XML 判定 `CustomXml`；再搜索所有同名候选，确认标准层与客制层。
4. 若只有标准层文件：
   - 停止；
   - 通过 eHMI 客制为标准画面的副本；
   - 或按工程约定创建客制副本并确认运行时识别；
   - 不要修改 `StdMMIRes`。
5. 备份画面 XML、同组 `.scr` / `Scr_*.xml`，以及入口 Fenu。
6. 找到目标控件：
   - 有 `name` 时按名称；
   - 无 `name` 时按 `caption` + 位置 + 类型组合；
   - 避免只按文本全局替换。
7. 只修改必要属性。新增控件时：
   - 名称不得与同画面已有控件重复；
   - `FileList`/`OCText`/`OCSimu` 名称跨页面唯一；
   - 坐标/尺寸完整；
   - 父容器正确；
   - 事件动作存在。
8. 确认新增/修改的入口 Action 与模型匹配：画面样板用 `ShowScreen`；`AppData` 画面档用 `CUSTOMXML_*`。
9. 运行 `Test-EhmiFiles.ps1`。
10. 重启 `CncMon32`，截图检查布局、文字和交互。
11. 检查未修改页面/控件无回归。

### 常见失败

- 改了标准层：运行时继续加载客制层，看起来“无效”；
- 把 `ScreenTemplate` 与 `CustomXml` 混用；例如在 `.scr` 画面样板中写 `CUSTOMXML_*`，或在 `AppData` 画面中写 `ShowScreen`；
- 只改布局，未改 `.scr` 入口事件；
- 控件超出父容器边界；
- 控件名重复导致选择器命中错误；
- 图片路径/大小写不匹配；
- `OCSimu` 超过 6 个或跨页面重名。

## 2. 修改 Fenu / F1–F10

### 适用

- 改标题、颜色、图标、可见性；
- 调整按钮位置；
- 新增空位按钮；
- 更换导航目标或动作；
- 修复“按钮有文字但点不开”。

### 步骤

1. `Shift+F12` 确认当前 Fenu 名。
2. 搜索目标 Fenu 名：

   ```powershell
   rg -n --glob '*.xml' '<Fenu name="目标名称"' "$DiskC"
   ```

3. 在命中文件中确认：
   - 是否为完整 Fenu 定义；
   - 是否为字符串/局部资源；
   - 是否同时存在 `StdMMIRes\Common\CncFenu.xml`/`CncFenu5.xml`；
   - 是否同时存在 `ModifyFenu` 与 `AttachFenu` 副本。
4. 备份完整 Fenu 文件和对应语言字符串。
5. 在目标 Fenu 内定位 `Position`；检查 1–10 和重复位置。
6. 修改标题时：
   - 字面文本：直接改 `Title`；
   - 资源 ID：改对应语言文件，或改成存在的新 ID；
   - 检查同一 ID 的所有活动定义。
7. 修改导航时同时确认：
   - `Link`；
   - `ScreenTemplate` 用 `ShowScreen` + `Arg1=ScreenInfo/Name`；
   - `CustomXml` 用 `CUSTOMXML_<Name>.xml` 或 `POPUPXML_*`；
   - 目标画面/Fenu 文件名和大小写；
   - 返回/退出动作。
8. 静态校验。
9. 运行态按目标 F 键，确认打开目标页，再返回主画面。

### 常见失败

- 只改第一个重复 `Message ID`；
- 只改 CHT，实际运行语言是 CHS/ENG；
- 只改标题，没改 `Link`/Action；
- 目标画面存在但入口未注册；
- 同一 `Position` 被两个按钮占用，实际只有一个生效；
- 标准 Fenu 文件名是 `CncFenu5.xml`，却只改了 `CncFenu.xml`；
- 客制 Fenu 文件名不是 `CncFenu.xml`，搜索时漏掉。
- `ScreenTemplate` 的 `ShowScreen` 写成 XML 文件名，而不是 `.scr` 的 `ScreenInfo/Name`。

## 3. 修改标签、翻译或 ResMap

### 步骤

1. 提取完整资源 ID，例如 `Fenu::Run::ParameterSet`。
2. 在所有可能的活动层搜索：

   ```powershell
   rg -n 'Fenu::Run::ParameterSet' `
     "$DiskC\OpenCnc Shared\OCRes" `
     "$DiskC\OCRes" `
     "$DiskC\OpenCnc Shared\StdMMIRes"
   ```

3. 记录每处命中：文件、行号、值、前后是否有重复 ID。
4. 确认运行时语言：
   - CHS；
   - CHT；
   - ENG/COM；
   - 其他（Pr3209）。
5. 备份所有将要修改的语言文件。
6. 修改目标语言中的所有活动定义；不要误改标准层。
7. 检查 XML 编码（UTF-8）和特殊字符。
8. 重启并截图；确认不显示 `STR::` 原键。

### 文件选择

优先级不是“文件名看起来最像”，而是：

1. 与目标 ID 内容匹配；
2. 位于运行时客制层；
3. 与当前语言匹配；
4. 修改时间/工程记录支持其为活动文件；
5. 如果存在重复副本，运行态只验证其中一个，必须在交付中说明。

### 标准字符串

- 标准字符串在 `StdMMIRes`；
- 在 eHMI 中编辑标准字符串，会自动在 `OCRes` 生成同名覆盖档；
- 不要直接改 `StdMMIRes`；
- 同一 ID 可能多处定义，后置覆盖前置。

## 4. 元件与 Action

### 新增元件

1. 工具箱拖到画面；默认 `70x20`。
2. 设置名称（需要“变更属性”Action 时必须唯一）。
3. 设置位置/宽高/颜色/字体/图片。
4. 设置数据源、格式、条件、Action。
5. 保存，静态校验。
6. 重启，验证显示与交互。

### 常见元件检查

- Button：类型/3D/不回弹/Enter/启用/密码/按下弹起；
- Input：格式/装置/范围/可输入条件/结束编辑；
- Display/Lamp：显示来源+列表项目；
- ListInput：项目数值/标题/动作；
- FileList：目录/装置/副档名/选取动作；
- OCText：编辑/监视 + `comp_OCTFocus/Save_NAME`；
- OCSimu：名称唯一 + 上限 6；
- Meter：半圆+全圆上限 5；
- CoordBox：轴群/PageSize；
- Group：唯一名称 + HoldMode + 单一 Rule；
- R5998：只在 `Backgnd.xml`；
- Link：PageUp/PageDown 目标。

### Action

1. 在属性“动作”点 `...`。
2. 选择类别，填参数。
3. 加入行为列表；可多个，顺序有意义。
4. 确定，保存。
5. 验证目标页/弹窗/写入值/返回。

常见 Action：

- `ShowScreen`（仅 `ScreenTemplate`）
- `PushAnchorScreen` / `PopAnchorScreen`（仅 `ScreenTemplate`）
- `CUSTOMXML_<screen>.xml`
- `ShowMenuWorkPieceCord`
- `ShowMenuRun`
- `CustomXML_CustomFileSystem`
- `PopUpXml_<screen>.xml_W=_H=_X=_Y=`
- `DoExitPopup`
- `CUSTOMFENU_<name>`
- `CUSTOMPARAM_<name>`
- `CustomKeyBoard`
- `MachineCoordTeachEnter`

## 5. R5998 背景触发

### 目标

PLC 把 `R5998` 从非设定值改为设定值时，人机执行一组 Action（弹窗、跳页、复位等）。

### 步骤

1. 备份 `OCRes\Common\AppData\Backgnd.xml`。
2. 按主系统轴群数选择标准 `Backgnd.xml`/`Backgnd_2.xml` 等。
3. 在 `</Screen>` 前加入：

   ```xml
   <ActionList>
     <Value>1</Value>
     <Actions>
       <Action>PopUpXml_TEST.xml_W=300_H=200_X=250_Y=135</Action>
       <Action>CUSTOMDEV_R5998=0</Action>
     </Actions>
   </ActionList>
   ```

4. 确认 `Value` 是正整数，且与 PLC 写入值一致。
5. 确认 `R5998` 只在 `Backgnd.xml` 使用；其他画面无效。
6. 运行：PLC/按钮把 R5998 置 1；确认只触发一次；再用非 1 值复位后可再次触发。

### 常见失败

- 把 R5998 放在普通画面；
- 触发后没有复位；
- `Value` 与 PLC 写入值不一致；
- 多个 `ActionList` 的 Value 冲突；
- 用 `ActionList` 做持续电平，而不是上缘触发。

## 6. XMLDB

### 新建

1. 在 `OCRes\Common\Schema` 新建 Schema。
2. `Cycle name="CustomXMLDBData"`。
3. 每个 Field 填 `Name`、`InputStorage`、`InputFormat`；字符串加 `Length`。
4. 新建画面/输入框，绑定 R 值。
5. 新建 Fenu 或按钮，Action：
   - `CUSTOMXML_CUSTOMFILESYSTEM`
   - `CUSTOMFILE_NEWFILE`
   - `CUSTOMFILE_OPENFILE`
   - `CUSTOMFILE_SAVEFILE`
   - `CUSTOMFILE_SAVEAS`（自定义）
   - `CUSTOMFILE_LOADFILE`（自定义）
6. 运行：新建档 → 输入值 → 保存 → 改值 → 加载 → 确认恢复。

### 与 MACRO 结合

```text
DBOPEN("file.cyc")
DBLOAD(index)
... 使用 R/@ 值 ...
DBSAVE(index)
```

新档：

```text
DBNEW("file.cyc")
DBOPEN("file.cyc")
DBINSERT(0,"CustomXMLDBData")
... 写值 ...
DBSAVE(0)
```

### 常见失败

- `Cycle name` 不是 `CustomXMLDBData`；
- `DBSAVE` 前没有 `DBLOAD`；
- `DBNEW` 后没有 `DBINSERT`；
- 字符串缺 `Length`；
- `L3980` 旧档名导致打开旧档时先覆盖；
- 同一 Schema 多个同名 Cycle；
- `.cyc` 手工编辑。

## 7. 客制小键盘

1. 在 `OCRes\Common\AppData` 新建 `SyntecKeyBoard.xml`。
2. 放 Label：
   - `SYNTECKEYBOARDVALUE`
   - `SYNTECKEYBOARDRANGEHINT`
3. 放按钮：
   - `SyntecKeyEvent_1` … `_9`、`_0`、`_.`、`_-`；
   - `_ENTER`、`_ESC`、`_BACKSPACE`、`_CLEAR`；
   - Enter/Esc 在按钮弹起时触发。
4. 设 `Pr3251` 为触控屏。
5. 保存，重启，单击输入框验证。
6. 若改用其他文件名：
   - 输入框 XML 加 `<CustomKeyBoard>example.xml</CustomKeyBoard>`；
   - 或用 `LoadAnotherKeyBoard_example.xml` 从默认键盘切换。
7. 若键盘不弹：
   - 检查 `Pr3251`；
   - 检查路径/文件名；
   - 检查 `EnableKeyBoard`/P6N1；
   - 检查 XML 编码。

## 8. 开机画面 / 扩充参数 / 横屏

### 第一开机画面

- `Bootcepc.bmp`；
- DOS 16 色，CE 24 位；
- 按 `Pr3227` 尺寸；
- U 盘插入控制器，系统管理 → 开机图档更新；
- 重启验证。

### 第二开机画面

- `SB_logo.bmp`；
- `800x530`（15 寸 `1024x698`）；
- 24 位 BMP；
- `DiskC\OCRes\Common\Image`；
- 打包 `OCRes`，软件安装；
- 重启验证。

### 扩充参数

- `PARAMEXT.PXT`，不能写注解；
- `[3401] title/value/min/max`；
- `Pr3401~3420`→R81~R100；
- `Pr3421~3460`→R801~R840；
- `Pr5001~5500`→#5001~#5500；
- 字符串 `OCRes\<LANG>\String\ParamExt_<LANG>.xml`；
- 重启进参数页验证。

### 横屏

- `Backgnd.xml` 的 `Backgnd_Layout`、`Pan_Backgnd`、`LayoutWidth`；
- 控制器 `LCDSetting`；
- `Pr3227=0`；
- 验证不重叠/不裁切。

## 9. 处理“改了没变化”

按以下顺序排查，不要先猜缓存：

1. **改错层**：标准层 vs 客制层。
2. **改错副本**：根级 `OCRes` vs `OpenCnc Shared\OCRes`。
3. **改错画面模型**：`ScreenTemplate`（`.scr` + `Scr_*.xml`）vs `CustomXml`（`Common\AppData`）。
4. **改错语言**：CHS vs CHT vs ENG；Pr3209。
5. **后置覆盖**：同一文件后面还有同名 ID/同名 Fenu。
6. **进程缓存**：`CncMon32` 未重启。
7. **入口不同**：实际加载的是另一画面/Fenu。
8. **资源未注册**：新文件未被资源树/配置发现。
9. **运行版本不同**：`CncMon32` 启动目录不是当前工作区。
10. **Fenu 形态不匹配**：5/8/10 键。

诊断证据：

- 文件 SHA-256 与修改时间；
- 运行进程路径/启动时间；
- `Shift+F12` 页面信息；
- 修改后的截图；
- 全工程同名 ID 搜索结果；
- 备份与修改文件的 diff。

## 10. 标准画面客制

1. 在 `StdMMIRes` 找到原始画面/模块。
2. 在 eHMI 中执行客制，生成 `OCRes` 副本。
3. 检查副本是否：
   - 文件名唯一；
   - 与标准文件不完全相同；
   - 能从目标 Fenu/Action 打开；
   - 不依赖未复制的图片/子画面。
4. 只编辑副本。
5. 运行验证后确认标准文件哈希未变化。

## 11. Action/导航修复

1. 记录按钮的完整动作树。
2. 对照目标功能，确认执行顺序。
3. 按模型检查参数：`ShowScreen` 的 Arg1 是否为 `.scr` 的 `ScreenInfo/Name`；`CUSTOMXML_*` 是否为 `AppData` 文件名。
4. 检查 `Link` 是否仍指向已删除/改名的 Fenu。
5. 如果动作是旧版纯文本格式、另一处是 v2 `Name + Arg` 格式，保持文件内主流格式，不混用。
6. 打开和返回都要验证，避免只能进入不能退出。

## 12. Monitor32 DLL 补丁

### 进入条件

只有 XML、Fenu、Action、配置和资源替换都无法满足需求时才考虑。

### 流程

1. 记录 DLL 绝对路径、文件版本、SHA-256、架构和依赖解析目录。
2. 备份原 DLL，并保留同版本副本。
3. 用 `ilspycmd`/现有反编译资产定位行为，不要盲搜字符串。
4. 写最小 IL 补丁：
   - 用类型/方法/字段/调用特征匹配；
   - 找不到唯一目标时失败退出；
   - 不按固定 RVA；
   - 输出到新文件；
   - 校验修改的方法数量。
5. 静态验证：
   - IL 可读；
   - 目标调用被替换；
   - 依赖仍可解析；
   - 非目标方法未变化。
6. 备份运行文件后替换。
7. 启动 `CncMon32`，验证正常启动、目标功能、相邻功能、退出/重启和日志。
8. 失败立即恢复原 DLL。

### 禁止

- 使用其他版本/其他机型的 DLL 补丁；
- 修改后不留原文件；
- 只验证“能启动”；
- 把 IL 特征写得过宽导致多个方法被误改；
- 在实机上首次测试。
