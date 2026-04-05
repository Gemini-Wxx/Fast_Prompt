# 2026-04-05 右键重命名与右键移动

## Goal

把左侧列表交互进一步收敛到更直接的右键菜单：
- Prompt 支持右键重命名标题
- 文件夹支持右键重命名标题
- Prompt 支持右键移动到指定文件夹或移出文件夹
- 去掉拖拽排序/拖拽入文件夹，避免覆盖原有点击与选中行为

## 改动

- Prompt 行增加行内重命名态，右键选择“重命名标题”后直接在该行编辑。
- 文件夹标题增加行内重命名态，右键选择“重命名文件夹”后直接在标题位置编辑。
- Prompt 右键菜单增加“移动到”子菜单：
  - `移出文件夹`
  - 现有文件夹列表
- 删除原有的拖拽排序与拖入文件夹逻辑，恢复列表点击行为的稳定性。

## 涉及文件

- `macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
- `macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`

## 验证

- `swift build --package-path macos/FastPromptMac`
- `swift test --package-path macos/FastPromptMac`
