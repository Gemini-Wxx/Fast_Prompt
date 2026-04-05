# FastPromptMac 交互与测试风险审查

日期：2026-04-02

范围：
- `macos/FastPromptMac/Sources/FastPromptMac/Services/CaptureSessionEngine.swift`
- `macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
- `macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
- `macos/FastPromptMac/Tests/FastPromptMacTests/CaptureSessionEngineTests.swift`
- `macos/FastPromptMac/Tests/FastPromptMacTests/RuntimeCatalogTests.swift`

执行记录：
- 运行了 `swift test --filter FastPromptMacTests`
- 结果：5 个测试全部通过

结论摘要：
- 当前单测只覆盖了最基本的 `//` 触发、`Esc` 恢复、`Enter` 选中，以及 `RuntimeCatalog` 的两条排序/白名单断言。
- 交互层还有几条高风险分支没有被测试保护，且其中至少两条会直接影响键盘输入和面板可用性。

## Findings

1. 会话中的 `.unsupported` 事件会被无条件吞掉，且不会退出会话
- 位置：`CaptureSessionEngine.swift:128-129`
- 影响：
  - 任何没有被显式建模的键盘事件，只要落进 `.unsupported`，都会 `consumeEvent: true` 且不执行任何命令。
  - 从这个状态机看，这会让快捷键、功能键、部分导航键或输入法相关事件直接丢失，同时面板继续保持打开。
- 测试缺口：
  - `CaptureSessionEngineTests.swift` 没有覆盖 `.unsupported` 分支。

2. 空查询会把全部结果一次性渲染出来，面板高度随结果数线性增长，没有上限也没有滚动
- 位置：
  - `CaptureSessionEngine.swift:44-55`
  - `CandidatePanelController.swift:90-117`
- 影响：
  - 双 `/` 触发时，查询为空字符串，面板直接展示全量 prompt。
  - `preferredSize` 按 `42 + 34 * rowCount` 计算高度，`update` 也会把所有结果都变成 `CandidateRowView`。
  - prompt 稍多时，面板会很快超出可见区域，选中项和底部候选不可达。
- 测试缺口：
  - 当前没有任何 UI/状态测试覆盖“大量候选项”场景。

3. 面板被配置为跨 Space 常驻且失焦不自动隐藏，但控制器本身没有失焦兜底
- 位置：`CandidatePanelController.swift:17-19`, `CandidatePanelController.swift:29`, `CandidatePanelController.swift:39`
- 影响：
  - `isFloatingPanel = true`、`canJoinAllSpaces`、`hidesOnDeactivate = false`、`orderFrontRegardless()` 这一组配置意味着面板可以在应用切换后继续悬浮。
  - 仅从这个控制器看，没有窗口失焦、Space 切换或鼠标切走时的隐藏逻辑，容易留下“悬空候选面板”。
- 测试缺口：
  - 当前测试全是纯状态机单测，没有任何覆盖窗口/焦点切换行为。

4. 保存后重新选中 prompt 的逻辑只按 `title + content` 匹配，重复内容下会选错对象
- 位置：`SettingsView.swift:57-60`
- 影响：
  - 如果存在标题和内容相同、但 `id` 或 `aliases` 不同的 prompt，保存后会重新选中第一个匹配项，而不是刚保存的记录。
  - 用户会看到编辑器跳到另一条记录，后续删除或继续编辑都可能落到错误对象上。
- 测试缺口：
  - 现有测试完全没有覆盖 `SettingsViewModel` 的保存、重载和重选逻辑。

5. `reload()` 在“当前选中项已不存在但列表仍非空”时保留旧草稿，编辑器状态会失真
- 位置：`SettingsView.swift:28-35`
- 影响：
  - 代码只处理了“选中项仍存在”或“列表为空”两种情况。
  - 如果 `selectedPromptID` 已失效且 `prompts` 仍有其他项，`draft` 和 `selectedPromptID` 会继续停留在旧值，界面上显示的是已经不存在的记录内容。
- 测试缺口：
  - 没有测试覆盖 reload 后选中项失效的情况。

6. 现有单测没有保护几个关键边界：超时、跨应用、空结果、非法数字索引
- 位置：
  - `CaptureSessionEngine.swift:32-65`
  - `CaptureSessionEngine.swift:68-130`
  - `CaptureSessionEngineTests.swift:5-64`
- 影响：
  - `triggerInterval` 超时、会话中切应用、空结果下 `Enter/Backspace`、数字键越界这些分支一旦回归，当前测试不会报警。
  - 这些分支恰好都直接关系到“字会不会被吃掉”和“面板会不会卡住”。

