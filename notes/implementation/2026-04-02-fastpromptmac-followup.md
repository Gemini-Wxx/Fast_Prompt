# 2026-04-02 FastPromptMac 跟进记录

## Goal

继续收敛原生 macOS 版本的 `//` 触发链路，先修掉上轮评审里最容易导致错误行为的缺口，并把本轮决策、验证结果和残余风险落进文档。

## 本轮已完成

### 事件与应用上下文

- `AppDelegate` 改用 `FrontmostAppTracker` 提供前台 bundle id，不再直接依赖主线程里的临时前台 app 状态。
- `//` 命中后现在会先发 `.deleteTriggerPrefix`，主线程据此向原应用发送一次 `Backspace`，删除已经落进去的第一个 `/`。
- `EventTapService` 增加了对 `.tapDisabledByTimeout` / `.tapDisabledByUserInput` 的处理，tap 被系统停用后会自动重新启用。
- 辅助功能权限缺失与 event tap 启动失败现在分开提示，不再一律归因为权限问题。

### 设置页与数据保存

- `PromptStore.savePrompt(_:)` 改为返回真实保存 id。
- `SettingsViewModel.savePrompt()` 保存后按真实 id 回选，不再通过 `title + content` 猜测哪一条是刚保存的。
- `SettingsViewModel.reload()` 遇到“当前选中 id 已不存在但列表仍非空”时，会回退到第一条可用 prompt，避免草稿状态悬空。

### 会话行为

- 活跃会话切到别的 app 时，不再直接丢弃已捕获的 `query`。
  - 当前行为：隐藏候选面板，但保留会话状态。
  - 用户回到原 app 后仍可继续操作，至少不会直接丢字。
- `unsupported` 输入现在会取消会话并恢复 `//query`，不再无声吞掉输入。

### 测试

- 更新了 `CaptureSessionEngineTests`，现在显式覆盖：
  - `//` 触发时会先发 `.deleteTriggerPrefix`
  - `unsupported` 输入会取消并恢复原始输入
  - 切到别的 app 时会隐藏面板，但保留已捕获 query

## 验证

本轮执行了：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
swift run --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 7 个测试全部通过
- `swift run` 可进入事件循环，启动阶段未见立即崩溃

## 子代理复核结论

### 系统链路侧

子代理重点指出了这些仍然存在的真实风险：

- `PasteInjector` 仍然是“改系统剪贴板 + `Cmd+V` + 延迟恢复”的模型。
  - 现在已经避免覆盖用户新复制的内容。
  - 但仍不能保证“目标应用确实粘贴成功后才恢复”，也不能保证粘贴失败时完全无副作用。
- `EventTapService` 回调热路径上仍有 bundle id 读取、字符解码、状态机推进与通知派发。
  - 现在加上了 re-enable 兜底。
  - 但这不等于根因被消掉，高频输入下仍可能有偶发失灵。
- `keyboardGetUnicodeString` 对中文输入法、组合输入、dead key、特殊布局仍然脆弱。

### 会话与交互侧

子代理补充确认了两个点：

- “切到别的 app 直接丢 query”原本是高价值问题，本轮已修成“隐藏面板但保留会话”。
- 现在最该补的不是更多纯状态机单测，而是真实桌面环境下的 smoke：
  - Safari
  - Chrome
  - Cursor
  - VSCode
  - ABC / 拼音输入法

## 仍然存在的风险

- 真实 `CGEvent -> 文本` 的转换在中文输入法场景下仍未经过手工矩阵验证。
- 真正发出 `Backspace` / `Cmd+V` 时，还没有“执行前再次确认前台 app 没变”的二次保护。
- `PasteInjector` 仍会短暂改写系统剪贴板，只是恢复逻辑比之前安全。
- `AccessibilityLocator` 依赖 AX 定位 caret；浏览器自定义输入框、Electron 编辑器、代码编辑器里，面板仍可能退化到窗口顶部定位。

## 建议的下一步

1. 做一轮真实桌面 smoke：
   - Safari
   - Chrome
   - Cursor
   - VSCode
2. 做一轮输入法 smoke：
   - ABC
   - 拼音
   - 中文组合态里输入 `//`
3. 如果 IME 下 `CGEvent -> 文本` 不稳，优先改造触发判断，不再单靠 `keyboardGetUnicodeString`。
4. 如果粘贴恢复在真实应用里副作用明显，再评估是否给 `PasteInjector` 增加“目标 app 二次确认”或改成更稳的插入策略。
