# FastPromptMac 系统链路审查

日期：2026-04-02

范围：
- `CGEventTap` 监听
- Accessibility 定位
- 粘贴回填
- 前台应用白名单

结论摘要：
- 当前实现已经有可运行的主链路，但还不够稳。
- 最大的功能性问题是 `//` 触发后没有删除已经写进目标应用的第一个 `/`，会导致确认后残留一个多余斜杠。
- 其次是回填方案过于依赖系统剪贴板和 `Cmd+V`，在富文本、受限输入控件、远程桌面、终端类应用里都容易失效。
- AX 定位目前只有“能拿到 caret 就贴 caret，否则贴窗口/屏幕”的单一路径，缺少对多屏、缩放、浏览器富文本和部分 Electron 输入框的实机验证。

## 1. 明确 bug / 风险

### 高优先级

1. `//` 触发后未删除第一个 `/`
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/Services/CaptureSessionEngine.swift`
  - `macos/FastPromptMac/Sources/FastPromptMac/App/AppDelegate.swift`
- 现象：
  - 第一个 `/` 在第一次按键时被正常透传到目标应用。
  - 第二个 `/` 触发后只消费了第二次按键，未补发 `Backspace` 删除第一个 `/`。
  - 当前 `PasteInjector.deleteBackward()` 存在，但没有进入实际命令链路。
- 风险：
  - 最终插入 prompt 后，目标输入框前面会残留一个 `/`。
  - 取消时也会出现“原始输入恢复逻辑”和实际屏幕文本不一致的问题。

2. 取消会话时用“粘贴 `//query`”恢复原始输入，可能覆盖用户剪贴板并引入错误粘贴
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/App/AppDelegate.swift`
  - `macos/FastPromptMac/Sources/FastPromptMac/Services/PasteInjector.swift`
- 现象：
  - `Esc` 取消后，当前实现不是逐字回放，而是把 `//query` 写进系统剪贴板后 `Cmd+V`。
  - 这要求目标控件支持粘贴，并且依赖 150ms 后再恢复剪贴板。
- 风险：
  - 富文本编辑器会把剪贴板样式弄乱。
  - 用户在这 150ms 内自己复制了别的内容，会被恢复逻辑覆盖。
  - 某些输入框禁用粘贴或拦截 `Cmd+V`，取消会失败，用户输入丢失。

3. Event Tap 没有处理 `.tapDisabledByTimeout` / `.tapDisabledByUserInput`
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/Services/EventTapService.swift`
- 现象：
  - 回调里只处理 `.keyDown`，其余事件直接透传。
  - 当系统因超时或用户输入导致 event tap 被禁用后，没有自动重新启用逻辑。
- 风险：
  - 运行一段时间后，`//` 可能悄悄失效，用户看到的是“有时能触发，有时不能触发”。

### 中优先级

4. AX 定位只走 `kAXSelectedTextRange + kAXBoundsForRange`，兼容面太窄
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/Services/AccessibilityLocator.swift`
- 风险：
  - 浏览器网页输入框、富文本编辑器、部分 Electron/Chromium 内嵌控件经常拿不到该参数化属性。
  - 此时会退化成“窗口附近”或“屏幕中间”，交互体验会明显掉级。

5. 白名单完全依赖 `NSWorkspace.didActivateApplicationNotification` 更新前台 bundle id，缺少对快速切换/启动早期状态的防御
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/App/AppDelegate.swift`
- 风险：
  - 在应用切换瞬间、菜单栏弹出、权限弹窗、辅助窗口激活时，前台 bundle id 可能短暂不准。
  - 结果是应当触发时不触发，或错误地在刚离开的应用上下文里进入会话。

6. 搜索面板完全忽略鼠标
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
- 风险：
  - `panel.ignoresMouseEvents = true` 直接封死了鼠标点选。
  - 如果键盘链路失灵，用户没有备选操作路径。

7. Prompt 写入和搜索不区分“可触发/不可触发”状态
- 位置：
  - `macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
  - `macos/FastPromptMac/Sources/FastPromptMac/Data/RuntimeCatalog.swift`
- 风险：
  - 没有 `enabled` 字段，无法临时停用某条 prompt。
  - 这不是立即 bug，但后续会让白名单测试和回归测试难做。

## 2. 哪些场景会失效

1. Safari/Chrome 的富文本网页编辑器
- 例如 Notion、飞书文档、在线邮件编辑器、富文本评论框。
- 失败模式：
  - AX 取不到 caret rect，只能退到窗口附近。
  - `Cmd+V` 粘贴进入了错误节点，或被网页快捷键劫持。

2. Terminal / iTerm / Shell 输入框
- 失败模式：
  - `Cmd+V` 并不是标准粘贴语义，常见是 `Cmd+V` 不生效。
  - 取消恢复和确认插入都可能失败。

3. 远程桌面 / 虚拟机 / Citrix / Parallels / RDP
- 失败模式：
  - event tap 在本机能收到，但 paste/backspace 被远端会话截断或映射异常。
  - 前台 bundle id 看到的是宿主应用，不是远端真实输入目标。

4. 密码框 / 安全输入框 / 某些系统权限弹窗
- 失败模式：
  - AX 读不到焦点元素或选区。
  - 模拟按键、粘贴会被系统拒绝。

5. 多显示器、不同缩放比例、菜单栏不在主屏
- 失败模式：
  - 面板可能出现在错误屏幕，或离输入光标很远。
  - `screen(containing:)` 仅用原点点位判断，不足以覆盖部分跨屏/缩放边界。

6. 中文输入法候选阶段
- 失败模式：
  - `CGEvent.keyboardGetUnicodeString` 在 IME 组合态下行为不稳定。
  - `//` 判定可能和预编辑/候选上屏冲突。

7. 用户在会话进行中切走应用或点开别的面板
- 失败模式：
  - 引擎会直接 `.hidePanel`，但不会恢复已捕获的 `query`。
  - 用户可能觉得“字被吃掉了”。

## 3. 缺什么手工 smoke

1. 权限链路
- 首次启动无辅助功能权限
- 首次授权后不重启
- 授权后重启
- 从“允许”切回“拒绝”后的降级行为

2. Event tap 稳定性
- 连续高频输入 2-3 分钟后是否还会触发
- App 长时间挂后台再回来是否失效
- 锁屏/解锁、睡眠/唤醒后是否失效

3. AX 定位矩阵
- Safari 地址栏、普通网页 `textarea`
- Chrome 普通输入框、contenteditable
- VS Code 编辑器
- Cursor 编辑器
- 原生 `NSTextView`
- 多屏不同缩放下的位置准确性

4. 回填矩阵
- 普通文本框
- 富文本编辑器
- Terminal/iTerm
- 不支持 `Cmd+V` 的控件
- 用户剪贴板在插入前后是否被正确恢复
- 用户在 150ms 恢复窗口内手动复制内容是否会被覆盖

5. 白名单矩阵
- 白名单 app 内触发
- 非白名单 app 完全不触发
- 同一浏览器不同窗口/不同 profile
- 应用切换瞬间输入 `//`

6. 会话边界
- `//` 后直接 `Esc`
- `//abc` 后 `Esc`
- `//` 后无结果再 `Enter`
- `//` 后按 `1-5`
- 会话中切换应用
- 会话中鼠标点击别处

## 4. 最重要的修正建议

1. 先补“触发后删除第一个 `/`”这条硬逻辑
- 这是当前最明确的功能 bug。
- 没修它，后面所有 UX 验证都会被这个残留字符污染。

2. 给 Event Tap 加禁用重启逻辑
- 至少要处理 `.tapDisabledByTimeout` 和 `.tapDisabledByUserInput`。
- 否则会出现最难查的“偶现失效”。

3. 把“取消恢复”从剪贴板粘贴改成更可控的回放策略
- 最低限度也要区分“确认插入 prompt”和“取消恢复原始 `//query`”。
- 取消恢复不应再依赖改写系统剪贴板。

4. 明确“不支持的输入场景”并从白名单剔除
- v1 不要把 Terminal、富文本网页编辑器、远程桌面默认放进可用故事里。
- 先把 Safari/Chrome 普通输入框、VS Code、Cursor 这类最稳场景跑通。

5. 增加实机 smoke，而不是只靠单元测试
- 现有测试只覆盖了状态机和搜索排序。
- 最关键的四段链路：权限、tap、AX、paste 都没有真实桌面 smoke。
