# Changelog

## 1.0.0 - 2026-12-12

首个公开版本。

- 增加 `CustomXml` 与 `ScreenTemplate` 的双画面模型说明。
- 增加模型与 Action 兼容矩阵：`CUSTOMXML_*`、`POPUPXML_*`、`ShowScreen`、
  `PushAnchorScreen`、`PopAnchorScreen`、`SetVariantValue`、`TriggerEvent`。
- 补充画面样板一/二/三的版本门禁与缩放规则。
- 补充 SyntecIDE 1.44.0+ 专案管理、SyntecIDE 建立安装包流程。
- 完善 Fenu、元件、多语言、K/L/Q/J、XMLDB、小键盘、开机画面、扩充参数、
  横屏、机械坐标教导与 eHMI Agent 边界。
- `Get-EhmiWorkspace.ps1` 增加画面样板统计。
- `Test-EhmiFiles.ps1` 增加 `.scr` 的 `ScreenInfo/Name`、Browser 目标存在性，
  以及画面模型/Action 混用检查。
- 发布版移除本机绝对路径、内部页面 ID、客户名称和内部知识库链接。
- 提供 WorkBuddy 安装器、跨 Agent 说明、版本压缩包和 SHA256。
