# 2026-04-04 懒加载 UI 与搜索索引

## 目标

在不改变主交互语义的前提下，继续压低常驻成本：

- 设置窗口与候选面板改为按需创建
- 搜索链路改为使用预处理索引，减少每次输入时的重复字符串规范化

## 实现

### 1. 设置窗口与候选面板懒加载

- 文件：`macos/FastPromptMac/Sources/FastPromptMac/App/AppDelegate.swift`
- 调整为只在首次需要时创建：
  - `SettingsWindowController`
  - `CandidatePanelController`
- 启动阶段仍会初始化：
  - `PromptStore`
  - `RuntimeCatalog`
  - `SettingsViewModel`
  - `PasteInjector`
  - `AccessibilityLocator`
  - `CaptureSessionEngine`
  - `EventTapService`

这样做的目的是避免用户只是挂菜单栏时，提前持有完整设置窗口与候选面板的 AppKit/SwiftUI 视图对象。

### 2. 搜索预处理索引

- 文件：`macos/FastPromptMac/Sources/FastPromptMac/Data/RuntimeCatalog.swift`
- 新增内部 `IndexedPrompt`
- 在 `replace(prompts:allowedApps:)` 时预先缓存：
  - 小写标题
  - 拆分并规范化后的别名数组
  - 小写正文

搜索时不再对每条提示词重复执行：

- `lowercased()`
- `split(separator: ",")`
- 别名逐项裁剪与规范化

排序逻辑保持不变，空查询仍保留手工排序顺序。

## 验证

- `swift build --package-path macos/FastPromptMac`
- `swift test --package-path macos/FastPromptMac`

均已通过。

## 补充观察

- 改动后重新启动 `FastPromptMac`，空闲态 RSS 采样约 `42592 KB`，即约 `41.6 MB`。
- 该值与前一次粗测接近，说明这轮优化更偏向“避免无意义常驻对象”和“降低交互期重复计算”，不是大幅削减基础框架占用。

## 风险

- 候选面板首次弹出时现在会发生一次首次创建成本，但对象规模较小，预期只会体现在首次触发。
- 搜索索引目前仍是全量扫描再排序；如果提示词规模继续扩大，下一步才值得考虑只维护 top N 结果，避免全量排序。
