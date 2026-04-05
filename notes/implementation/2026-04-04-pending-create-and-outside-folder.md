# 2026-04-04 新建待命名与文件夹外 Prompt

## 目标

- 新建操作改为“先出现待命名项，输入名称后才创建”
- Prompt 允许不在任何文件夹（文件夹外）

## 实现

- `SettingsViewModel` 新增待创建状态：
  - `isCreatingFolder` / `pendingFolderName`
  - `pendingPromptName` / `pendingPromptFolder`
  - 支持开始、提交、取消创建
- 左侧列表增加两类待命名行：
  - 文件夹待命名行
  - Prompt 待命名行
- Prompt 分组策略：
  - `folder` 为空的 Prompt 显示在文件夹外（顶层）
  - 非空 `folder` 继续按文件夹折叠
- 右侧组合选择：
  - 文件夹外 Prompt 先显示
  - 文件夹内 Prompt 继续按折叠组显示
- 相关文件：
  - `macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
  - `macos/FastPromptMac/Sources/FastPromptMac/Data/Models.swift`
  - `macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`

## 额外修复

- `EventTapService` 对物理 `/` 键位增加兜底映射，缓解 `//` 在部分输入法下无法触发的问题。

## 验证

- `swift build --package-path macos/FastPromptMac` 通过
- `swift test --package-path macos/FastPromptMac` 通过
- `scripts/package_fastpromptmac.sh` 重新打包成功
