# 2026-04-03 中央半透明搜索面板

## Goal

把 `//` 触发后的交互从“全局键盘捕获筛选”改成“半透明原生搜索面板”，解决中文输入不可用、位置漂到角落、候选数量失控的问题。

## 本轮改动

- `CaptureSessionEngine` 只负责识别 `//` 并打开面板，不再维护全局输入会话。
- 新增 `PromptSearchSession` 作为纯状态模型，负责：
  - 空查询只取前 5 条
  - 中文查询过滤
  - 选中项移动与快捷数字直选
- `CandidatePanelController` 改成可获得焦点的原生 `NSPanel`：
  - 半透明材质
  - 内置原生搜索框
  - 本地处理 `Up/Down/Enter/Esc/1-5`
  - 搜索框支持输入法路径
- `Esc` 取消时会先回到原 App，再恢复 `//查询`，不丢用户已输入内容。
- 面板定位改为“当前 App 中央”，不再优先贴光标或落在角落。
- 选择结果后先切回原 App，再执行粘贴。

## 验证

- `swift build --package-path macos/FastPromptMac` 通过
- `swift test --package-path macos/FastPromptMac` 通过，当前 21 个测试全部通过

## Remaining Risk

- 中文输入路径已经改成原生搜索框，但真正的 IME 手工验证仍需在桌面环境里测一次。
- “当前 App 中央”依赖辅助功能能拿到前台窗口边界；拿不到时会退化到屏幕中央。
