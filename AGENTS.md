# AGENTS

## Goal

把 FastPrompt 收敛成一个 macOS 原生菜单栏工具：只在白名单应用内监听 `//`，弹出极简候选面板，选中后把长提示词稳定送回当前输入位置。

## 关键路径

- 主实现：`/Users/gemini/文件/Github/99Archive/2026-04-05FastPrompt/macos/FastPromptMac`
- 评审记录：`/Users/gemini/文件/Github/99Archive/2026-04-05FastPrompt/notes/reviews`
- 实施记录：`/Users/gemini/文件/Github/99Archive/2026-04-05FastPrompt/notes/implementation`
- 打包脚本：`/Users/gemini/文件/Github/99Archive/2026-04-05FastPrompt/scripts/package_fastpromptmac.sh`
- 图标源文件：`/Users/gemini/文件/Github/99Archive/2026-04-05FastPrompt/dist/icon.png`

## How To Run

- 运行：`swift run --package-path macos/FastPromptMac`
- 构建：`swift build --package-path macos/FastPromptMac`
- 测试：`swift test --package-path macos/FastPromptMac`

## 工程约束

- 先读相关文件再改动。
- 优先小步、可验证修改，避免无必要重构。
- 主流程优先级高于后台管理：先保证 `//` 监听、白名单、候选面板、回填链路稳定。
- 对系统级行为保持克制，不确定时明确说明，不臆测。
- 重要决策、测试结果、遗留风险写入 `notes/implementation/*.md`。

## Done 标准

- `swift build` 和 `swift test` 通过。
- `//` 触发不会残留多余斜杠。
- 自己注入的按键不会再次触发自己的监听。
- 关闭/取消路径不会无故破坏用户剪贴板。
