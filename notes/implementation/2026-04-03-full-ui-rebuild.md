# 2026-04-03 全量 UI 重做

## Goal

把 FastPromptMac 当前可见层整体推倒重做，不再沿用之前那套偏默认系统偏好页的外观；在不动 `//` 监听、白名单判断和粘贴回填链路的前提下，统一设置窗口与候选浮层的视觉语言。

## 设计决策

- 设置窗口改成“深色导航轨 + 暖纸色工作台”：
  - 左侧固定为深色导航轨，承载品牌、模块切换、草稿状态和关键数字。
  - 右侧改成大画布式内容区，用大标题 Hero、浮动面板和更强的层次区分“浏览”和“编辑”。
- 提示词管理页不再使用系统分段控件和连续白底列表：
  - 自定义模块切换卡片。
  - 提示词列表改成卡片式条目，加入编号、字数和使用次数信息。
  - 编辑区增加可见头部和更明确的保存/删除动作。
- 允许应用页与提示词页采用同一套结构：
  - 上方 Hero 说明当前模块目标。
  - 下方拆成快速加入、手动添加、允许列表三块。
- 候选浮层改成更像命令架的深色面板：
  - 深色半透明基底。
  - 顶部品牌标识和结果计数。
  - 列表行显示标题、别名和正文预览。

## 实现范围

- 重写：
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsChrome.swift`
  - `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/App/SettingsWindowController.swift`
- 新增样式测试约束：
  - 暖纸色背景
  - 深色导航轨
  - Terracotta 选中态
  - Hero 式顶部区域
  - 更大的窗口和卡片间距

## TDD 记录

- 先改 `SettingsChromeTests`，让新 UI 令牌断言先失败。
- 失败确认后，再改 `SettingsChrome` 和实际视图代码。
- 局部测试重新通过后，再跑完整 build/test。

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 31 个测试全部通过

## Remaining Risk

- 这轮只做了编译和测试验证，还没有做一次真实桌面视觉检查。
- 候选浮层现在展示正文预览，但没有额外单测覆盖行内容样式，只通过构建验证了代码路径。
- 设置页是全量重写，交互行为虽然沿用原 ViewModel，但仍建议手工验证：
  - 拖拽排序
  - 新建 / 保存 / 删除
  - 加入前台 App
  - 取消候选后恢复 `//查询`
