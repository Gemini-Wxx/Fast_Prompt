# 2026-04-03 组合 Prompt

## Goal

支持新建一种“组合 prompt”：
- 给组合起一个自己的标题
- 从已有 prompt 里选择 2 个或更多
- 插入时把这些 prompt 的内容按选择顺序拼接在一起

## 实现

- `prompts` 表新增：
  - `kind`
  - `component_prompt_ids`
- `kind` 目前只有两种：
  - `plain`
  - `composite`
- 组合 prompt 不存快照内容，读取时根据 `component_prompt_ids` 动态拼接当前子 prompt 内容。
- 拼接规则目前是子 prompt 内容之间用两个换行连接。
- 设置页新增“类型”切换和“组合提示词”勾选区。
- 组合 prompt 的内容区不再手写正文，编辑态和预览态都展示实时拼接结果。

## 当前约束

- 组合 prompt 至少要选择 `2` 条 prompt。
- 组合 prompt 不能包含自己。
- 组合里缺失的 prompt 会被自动跳过。
- 当前允许组合里再引用组合 prompt，解析时会递归展开；如果出现循环引用，会自动截断避免死循环。

## 验证

已执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：
- 构建通过
- 测试通过，`34` 个测试全绿
