# 2026-04-04 `//` 触发修复与文件夹折叠

## 目标

- 修复在部分输入法场景下 `//` 无法触发候选面板的问题
- 增加提示词文件夹能力，并在左侧列表与组合选择中支持折叠/展开

## 触发修复

- 文件：`macos/FastPromptMac/Sources/FastPromptMac/Services/EventTapService.swift`
- 调整：
  - 对物理斜杠键（keycode `44`）增加兜底识别
  - 在无 command/control/option/shift 的情况下，直接映射为 `"/"`
- 目的：避免某些中文输入法下 `unicodeString` 不是 `/` 导致触发失败

## 文件夹能力

- 模型：
  - `Prompt` 与 `PromptDraft` 增加 `folder` 字段
  - 文件：`macos/FastPromptMac/Sources/FastPromptMac/Data/Models.swift`
- 存储：
  - `fetchPrompts` 读取 `folder`
  - `savePrompt` 在新增/更新时写入 `folder`
  - 文件：`macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
- 设置页：
  - 顶栏新增“新建文件夹”
  - 编辑区新增“文件夹”输入
  - 左侧提示词列表按文件夹 `DisclosureGroup` 折叠
  - 右侧“组合”选择按文件夹 `DisclosureGroup` 折叠
  - 文件：`macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`

## 验证

- `swift build --package-path macos/FastPromptMac` 通过
- `swift test --package-path macos/FastPromptMac` 通过
- `scripts/package_fastpromptmac.sh` 成功生成新包
