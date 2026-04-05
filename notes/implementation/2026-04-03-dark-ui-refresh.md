# 2026-04-03 深色界面改造记录

## Goal

去掉原来那种默认白底设置页的廉价感，把提示词管理界面和候选浮层统一到一套更克制的深色工作台风格里。

## 视觉方向

- 候选浮层：像输入法候选条，而不是弹窗
- 设置窗口：像原生工具工作台，而不是系统默认偏好设置页
- 配色：只保留一个主要强调色，其他层级靠材质、透明度和留白建立

## 本轮改动

### 候选浮层

- 从偏浅的 popover 风格改回深色材质
- 保留更紧凑的尺寸和更轻的边框
- 选中态改成更克制的蓝色高亮，而不是大块厚重底色

文件：
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`

### 设置窗口

- 窗口强制使用深色外观
- 标题栏透明化，背景改成统一深色
- 取消默认 `TabView + List` 的系统白底组合
- 改成左侧导航 + 右侧单一工作区
- prompt 列表改成自定义深色行样式
- 允许应用页改成：
  - 已安装/运行中的 App 选择
  - 当前前台 App 一键加入
  - 手动 bundle id 兜底

文件：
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

## 仍然存在的限制

- 这轮重点是“去白底、提层次、增强 app 选择”，没有新增网站级规则。
- 某些不支持完整 AX 的网页编辑器里，候选浮层仍可能退化到输入框上方或窗口上方，而不是严格贴着竖线。
- “已安装 App” 当前通过扫描 `/Applications` 和 `~/Applications` 获得，不包含所有可能的自定义安装位置。
