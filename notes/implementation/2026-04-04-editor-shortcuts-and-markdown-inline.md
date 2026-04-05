# 2026-04-04 编辑快捷键与 Markdown 预览增强

## 目标

- 修复内容编辑区常见快捷键不可用问题（全选、复制、粘贴等）
- 增强 Markdown 预览可读性与基础语法覆盖

## 改动

- `macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
  - 为内容编辑区 `NSTextView` 增加快捷键处理
  - 明确支持 `Cmd+A/C/V/X/Z`（含 `Cmd+Shift+Z` 重做）
- `macos/FastPromptMac/Sources/FastPromptMac/UI/MarkdownPreviewRenderer.swift`
  - 增加行内语法：粗体、斜体、行内代码、链接
  - 增加列表缩进的可视化处理
  - 保留并兼容原有标题、段落、表格、代码块、引用、分隔线
- `macos/FastPromptMac/Tests/FastPromptMacTests/MarkdownPreviewRendererTests.swift`
  - 新增行内语法与缩进列表测试

## 验证

- `swift build --package-path macos/FastPromptMac` 通过
- `swift test --package-path macos/FastPromptMac` 通过（38 tests）
- `scripts/package_fastpromptmac.sh` 成功生成新包
- `codesign --verify --deep --strict dist/FastPromptMac.app` 通过
