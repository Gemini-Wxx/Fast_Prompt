# 2026-04-03 基础原生 UI 重置

## Goal

按“只保留后端、前端全部重做、越基础越好”的要求，把 FastPromptMac 的前端层从上一版的重设计风格收回到最基础的 macOS 原生样式。

## 调整范围

- 保留后端：
  - `PromptStore`
  - `RuntimeCatalog`
  - `CaptureSessionEngine`
  - `PasteInjector`
  - 白名单与回填逻辑
- 重做前端：
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsChrome.swift`
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/App/SettingsWindowController.swift`

## 新 UI 原则

- 设置页使用最基础的原生结构：
  - 顶部普通标题 + 系统 segmented control
  - 左侧普通列表，右侧普通表单
  - 允许应用页使用基础 `GroupBox`
- 候选面板使用最基础的原生搜索框和列表行：
  - 去掉品牌文案
  - 去掉预览信息
  - 去掉复杂阴影和装饰
  - 仅保留搜索、结果数、选中态和点击 / 键盘操作
- 窗口标题栏恢复成普通可见标题，尺寸回到更紧凑的范围。

## TDD 记录

- 先把 `SettingsChromeTests` 改成“基础原生 UI”约束并确认失败。
- 再修改 `SettingsChrome` 和视图实现。
- 最后重新运行 `swift build` 与 `swift test`。

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 31 个测试全部通过

## Remaining Risk

- 这轮主要是代码层面回归基础原生风格，尚未做一轮真实桌面观感确认。
- 候选面板尺寸和行高已经收紧，但还没有人工确认在中英文输入法切换时是否足够顺手。
