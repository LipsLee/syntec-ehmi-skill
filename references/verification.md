# eHMI 验证与回退

## 1. 三层验证

eHMI 变更必须至少通过与风险相称的验证层：

| 层级 | 目标 | 最低证据 |
|---|---|---|
| 文件层 | 文件没写坏 | 存在、非空、UTF-8 可读、XML 可解析 |
| 语义层 | 改的是目标节点 | 节点/Fenu/控件/ID 定位正确；重复定义已处理 |
| 运行层 | 界面实际生效 | `CncMon32` 重启后截图、按键和目标页验证 |

高风险变更（DLL、标准画面复制、跨画面导航、XMLDB、批量字符串、客制小键盘、开机画面）必须三层全部通过。

## 2. 文件层检查

### 基本检查

- 修改前备份存在；
- 修改后大小合理，不为 0；
- XML 可被 `[xml]` 解析；
- 文件编码保持 UTF-8；
- 关键根节点/命名空间未被破坏；
- 没有意外换行/编码转换导致整文件 diff；
- 标准层文件哈希未变化。

### 画面模型与 Action 检查

- `ScreenTemplate`：`<Name>.scr` 存在，`ScreenInfo/Name` 非空，`<Browser Name="...">` 指向同目录存在的 `Scr_*.xml`。
- `ScreenTemplate` 切页使用 `ShowScreen`，Arg1 是 `ScreenInfo/Name`，不是 `Scr_*.xml` 文件名。
- `CustomXml`：画面位于 `OCRes\Common\AppData`，入口使用 `CUSTOMXML_<Name>.xml`；弹窗使用 `POPUPXML_*`。
- 不在 `ScreenTemplate` 中使用 `CUSTOMXML_*`，也不在 `CustomXml` 中使用 `ShowScreen`。
- `PushAnchorScreen` / `PopAnchorScreen` 仅用于 `ScreenTemplate`；`TriggerEvent` 只影响当前画面。
- `Brw_*.xml` 单独存在不能证明是客制入口；必须能追溯到 `.scr` 或现有入口。

### Fenu 检查

- `Fenu` 名称存在且唯一；
- 同一 Fenu 的 `Position` 在 1–10；
- 同一 Fenu 内位置不重复；
- `Title` 非空；
- `Link`/`Action` 目标非空；
- 多动作顺序未被重排；
- 文件末尾标签闭合；
- 5/8/10 键形态与硬件一致；
- `ModifyFenu` 与 `AttachFenu` 的覆盖关系已确认。

### 字符串检查

- 目标 ID 存在；
- 同一文件内重复 `Message ID`/`ID` 已全部检查；
- 目标语言正确（Pr3209）；
- 特殊字符已转义；
- 没有把资源 ID 改成空值；
- 没有误改标准层；
- eHMI 与外部编辑器没有同时改同一批文件。

### 元件检查

- 同一画面控件名唯一；
- `FileList`/`OCText`/`OCSimu` 名称跨页面唯一；
- `OCSimu` 全程序不超过 6 个；
- `Meter` 半圆+全圆每画面不超过 5 个；
- `CycleTable` 每页一个，档名无空格；
- `R5998` 只在 `Backgnd.xml`；
- `Link` 只用于 PageUp/PageDown 画面；
- `Group` 成员名称唯一，Button 设 `HoldMode=True`；
- 透明元件没有与动态位置元件交叠。

### XMLDB 检查

- `Cycle name="CustomXMLDBData"`（eHMI 用）；
- `Cycle name` 不重复；
- 字符串 Field 有 `Length`；
- `InputStorage`/`InputFormat` 匹配；
- `L3980` 旧档名已确认；
- `CUSTOMFILE_OPENFILE` 的“先保存当前值”语义已告知用户；
- `DBNEW` 后先 `DBINSERT` 再 `DBSAVE`；
- 切主程序/M30/Reset 后重新 `DBOPEN`。

### 客制小键盘检查

- `Pr3251` 为触控屏；
- `SyntecKeyBoard.xml` 在 `OCRes\Common\AppData`；
- `SYNTECKEYBOARDVALUE` 存在；
- `SYNTECKEYBOARDRANGEHINT` 存在；
- 数字/字母/小数点/负号 Action 正确；
- Enter/Esc 在按钮弹起时触发；
- 非默认文件名有 `CustomKeyBoard` 或 `LoadAnotherKeyBoard`；
- 键盘高度/宽度不遮挡输入框。

### 开机画面/扩充参数/横屏检查

- `Bootcepc.bmp`：DOS 16 色/CE 24 位，尺寸符合 `Pr3227`；
- `SB_logo.bmp`：`800x530`（15 寸 `1024x698`），24 位 BMP，路径正确；
- `PARAMEXT.PXT`：无注解，编号/地址/范围正确；
- `ParamExt_<LANG>.xml`：目标语言字符串存在；
- `Backgnd.xml`：`Pan_Backgnd`/`LayoutWidth` 与 `LCDSetting`/`Pr3227` 匹配。

## 3. 变更审查

修改后与备份做 diff，确认：

- 差异只出现在预期文件；
- 每处差异都能对应一个需求；
- 没有格式化整份文件；
- 没有误改相邻 Fenu/字符串；
- 二进制补丁只改目标方法。

PowerShell 示例：

```powershell
$before = 'D:\work\ehmi-backups\20261204_120000_f4-label\files\...'
$after  = 'D:\work\DiskC\...'

git diff --no-index -- $before $after
```

没有 Git 时使用：

```powershell
Compare-Object `
  ([IO.File]::ReadAllLines($before)) `
  ([IO.File]::ReadAllLines($after))
```

## 4. 运行层检查

### 前置条件

- 使用本地模拟器或明确授权的测试机；
- 确认启动的可执行文件属于当前工作区；
- 没有其他未保存的测试变更；
- 记录启动时间、进程路径、窗口标题；
- 准备好目标页面返回路径；
- 确认当前语言 `Pr3209`。

### 重启

```powershell
& "$SkillRoot\scripts\Invoke-CncMonCheck.ps1" `
  -DiskCPath $DiskC -Restart
```

资源通常在进程启动时加载，保存文件后必须重启目标进程再判断是否生效。

### 截图与按键

单键：

```powershell
... -Keys 'F4' -CapturePath 'D:\work\f4-main.png'
```

进入并返回：

```powershell
... -Keys 'F4,F4' -CapturePath 'D:\work\f4-roundtrip.png'
```

多步操作可拆成多次截图，分别保留：

1. 主画面；
2. 目标弹窗/页面；
3. 返回主画面。

### 验收矩阵

| 检查 | 通过标准 |
|---|---|
| 文字 | 目标语言正确，无 `STR::` 原键/乱码 |
| 布局 | 控件在父容器内，无遮挡/裁切 |
| 动作 | 按钮可按下并执行目标动作 |
| 导航 | 目标页存在且能返回 |
| 邻居功能 | 相邻未修改 F 键/控件无回归 |
| 进程 | 无崩溃、无卡死、无新错误弹窗 |
| 重启 | 再次重启后仍保持 |

### 功能专项验收

| 功能 | 验收点 |
|---|---|
| 画面/Fenu | 入口正确、5/8/10 键一致、返回正常 |
| 字符串 | 目标语言正确、无原键、重复 ID 已处理 |
| Input/Display | 写入/显示值正确、格式/范围正确 |
| FileList/OCText/OCSimu | 名称唯一、文件列表/编辑/模拟正常 |
| R5998 | 只在 Backgnd 生效、上缘触发一次、复位后可再次触发 |
| XMLDB | 新建/保存/加载/另存正确、L3980 不误覆盖、字符串长度正确 |
| 客制小键盘 | 弹出/输入/Enter/Esc/范围提示/不遮挡 |
| 开机画面 | 第一/第二画面显示正确、比例/位深/重启保持 |
| 扩充参数 | 参数页显示、范围/初始值/字符串/备份正确 |
| 横屏 | 背景/控制器画面/右侧面板不重叠、不裁切 |
| 机械坐标教导 | 先聚焦输入框再按 F 键、坐标写入正确、不可用于无焦点画面 |
| K/L 显示 | K 实时更新、L 持久化、重启后保持 |
| Agent | 只在 Agent 模式写文件、一次一个画面/Fenu、Plan/Layout 不写 |

## 5. 失败恢复

### 立即恢复的情况

- XML 无法解析；
- 文件为空或截断；
- `CncMon32` 启动失败；
- 画面空白、崩溃或无法返回；
- 目标功能失败且原因不明；
- DLL 补丁导致异常；
- XMLDB 误覆盖现场参数；
- 客制小键盘导致无法输入。

### 恢复步骤

1. 关闭 `CncMon32`；
2. 从备份清单找到原文件；
3. 复制回原路径；
4. 校验 SHA-256 与备份一致；
5. 重启；
6. 确认恢复到修改前状态；
7. 在交付中记录失败与恢复结果。

不要把恢复后的文件再次用于未确认的新修改。

## 6. 交付证据模板

```text
工作区：
控制器版本：
环境：simulator / controller
画面模型：ScreenTemplate / CustomXml / 标准画面客制副本
语言：Pr3209 = ...

修改文件：
- <绝对路径>
  备份：<绝对路径>
  原 SHA-256：...
  新 SHA-256：...
  变更：...

静态校验：
- XML/UTF-8：PASS
- Fenu 位置：PASS
- 重复 ID/Fenu：已检查
- ActionList/XMLDB/键盘：已检查

运行验收：
- 截图：<绝对路径>
- 操作：F4 -> 弹窗 -> F4 -> 主画面
- 结果：PASS

未验证/限制：
- ...
```

如果未做运行验证，明确写：

```text
运行态未验证；当前仅有静态校验证据。
```
