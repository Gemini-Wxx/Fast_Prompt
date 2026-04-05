# 2026-04-03 候选浮层定位与应用选择优化

## Goal

把候选浮层做得更像输入法候选条，并降低设置页对白名单应用的配置门槛。

## 设计依据

这轮按 `ui-ux-pro-max` 跑了一版设计系统，关键取向是：

- 极简、键盘优先、低 chrome
- 候选浮层不要像“大弹窗”，而要更接近输入上下文
- 强调清晰的选中态，而不是厚重的暗色卡片

落地时没有直接照搬技能输出里的配色，而是保留了更接近 macOS 原生的轻量浮层方向。

## 本轮改动

### 候选浮层

- `AccessibilityLocator` 现在优先级变为：
  1. caret rect
  2. focused input rect
  3. focused window rect
  4. 顶部居中的屏幕 fallback
- 即使拿不到 caret，也会优先贴到当前输入框或当前窗口附近，而不是掉到屏幕正中。
- 对 caret 的锚点现在偏向输入竖线左上方，视觉上更接近输入法候选条。
- `CandidatePanelController` 改成更紧凑的浅色玻璃浮层：
  - 更窄
  - 更轻
  - 选中态更明确
  - 视觉噪音更低
- 后续又补了一次关键修正：
  - AX 返回的全局矩形坐标会先转换成 AppKit 使用的 Cocoa 屏幕坐标
  - 否则会出现“明明取到的是输入框/光标，却被算到 app 上沿附近”的错位现象
  - 这次补了纯数学层单测，防止以后再把 AX 坐标直接拿去给 `NSPanel` 用

### 设置页

- 新增“运行中的 App”选择器，支持从当前运行中的应用直接加入白名单。
- 新增“使用当前前台 App”按钮，避免手动查 bundle id。
- 把“bundle id 只属于 App，不属于网站”写进设置页说明。
- 明确说明：
  - `com.openai.codex` 是 `Codex.app` 的 bundle id
  - 网站当前仍按浏览器 App 生效
  - 如果要只对某些网站生效，需要未来增加域名规则

## 改动文件

- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/Services/AccessibilityLocator.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/Data/Models.swift`
- `/Users/gemini/文件/Github/04fast_prompt/README.md`

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 11 个测试全部通过

## 仍然存在的限制

- 这轮没有实现“按网站域名白名单”。
- 浏览器内如果要做到“只在 `chat.openai.com` 或某个具体站点触发”，需要单独增加域名识别层。
- caret 定位虽然比之前更稳，但在某些自定义编辑器里仍可能退化到输入框级别或窗口级别。
