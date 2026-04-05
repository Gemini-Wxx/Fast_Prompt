# 2026-04-03 原生 List 与分栏收敛

## Goal

把设置页继续收敛到更接近 macOS 原生的交互，重点解决：
- 左侧提示词列表快速点击手感
- 左右栏之间支持原生分隔拖动
- 左侧列表顶部多余空白

## 改动

- 提示词页改为 `HSplitView`，让左右栏使用系统分栏拖动。
- 左侧提示词列表改为 `List(selection:)`，保留系统选中态与整行点击。
- 排序拖动只保留在每行右侧手柄，不再让整行点击和拖动竞争。
- 左侧提示词列表样式从 `sidebar` 调整为 `inset(alternatesRowBackgrounds: false)`，去掉顶部空白并让视觉更克制。
- 允许应用页同步改为 `HSplitView + Form + List`，保持同一套原生结构。

## 验证

已执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：
- 构建通过
- 测试通过，`33` 个测试全绿

## 风险

- `HSplitView` 的宽度持久化还没做，重开窗口后分栏宽度会回到默认值。
- Markdown 仍然是“编辑/预览”切换，不是所见即所得编辑。
