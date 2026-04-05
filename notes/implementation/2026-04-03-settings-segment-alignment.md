# 2026-04-03 设置页 segmented 对齐修正

## 目标

修正设置页中 `类型` 与 `内容` 的 segmented control 和 `标题 / 别名` 输入框起点看起来不一致的问题。

## 原因

- `标题 / 类型 / 别名` 主要走 `alignedFieldRow(...)`。
- `内容` 原先手写了一层 `VStack + HStack`，没有复用同一套行容器。
- macOS 下 `.segmented` 底层是 `NSSegmentedControl`，视觉上会比 `TextField(.roundedBorder)` 更贴左，存在轻微光学偏移。

## 实施

- 保留 `内容` 下方编辑区原来的全宽结构，不再把整个内容框一起右移。
- 仅把 `内容` 顶部 `编辑 / 预览` 这一行改为复用 `alignedFieldRow(title: "内容")`。
- 给 `类型` 和 `内容` 的 segmented control 各增加 `1pt` 的 `leading` 补偿，抵消视觉偏左。

## 验证

执行：

```bash
swift test --package-path macos/FastPromptMac
```

结果：34 个测试通过。
