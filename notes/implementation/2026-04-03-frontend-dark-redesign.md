# 2026-04-03 深色界面重做记录

## Goal

把当前“默认白底、系统设置味太重”的提示词管理界面收成更像原生效率工具的深色工作台，同时让候选浮层与设置页的视觉语言统一。

## 设计主张

- 视觉主张：深色、克制、带一点蓝色行动强调，像一个轻量原生输入工具，不像系统默认表单。
- 内容结构：左侧导航与列表，右侧单一工作区，不做多层卡片堆叠。
- 交互主张：保留键盘优先，按钮和选中态给清晰反馈，但不堆厚重装饰。

## 本轮改动

### 候选浮层

- 把候选浮层重新统一到深色材质：
  - 深色 HUD 质感
  - 更清晰的蓝色选中态
  - 文字与数字编号对比增强
- 保留这几轮已经收敛好的锚点定位逻辑，不再改回居中面板。

### 设置窗口

- `SettingsWindowController` 改成统一深色外观：
  - 深色 window background
  - `darkAqua`
  - 更大的工作区尺寸
  - 透明标题栏
- `SettingsView` 从默认 `TabView + List` 改成自定义深色工作台：
  - 左侧导航：提示词 / 触发范围
  - 提示词页：左侧列表，右侧编辑工作区
  - 触发范围页：快速加入、手动添加、当前允许列表
- 为了真正支持“选择 app”，当前实现不只读取运行中的 App，也会扫描常见安装目录，把已安装 App 一起放进候选列表。

## 改动文件

- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/App/SettingsWindowController.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 9 个测试全部通过

## 已知限制

- 这轮解决的是视觉质感和 App 选择门槛，不是“按网站域名白名单”。
- 某些 App 很多、安装目录复杂时，候选列表会比运行中应用更多，但当前还没做搜索框。
- 候选浮层虽然已经不再是白色重面板，但最终观感仍建议做一次真实桌面手工 smoke 再微调。
