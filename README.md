# FastPrompt

FastPrompt 是一个 macOS 菜单栏工具。

它只在白名单应用中监听 `//`，弹出极简候选面板，并把选中的长提示词稳定回填到当前输入位置。

## 功能

- 菜单栏常驻
- 只在白名单应用中响应 `//`
- 输入第二个 `/` 时自动拦截，并清理已输入的 `/`
- 候选面板最多显示 5 条结果
- 支持 `Up` / `Down`、`1-5`、`Enter`、`Esc`
- 选中后自动粘贴回当前输入框
- 取消后恢复原始查询
- 内置 prompt 管理、文件夹整理和应用白名单设置

## 技术栈

- Swift
- AppKit
- SQLite
- Swift Package Manager

## 项目结构

- `macos/FastPromptMac`: 主应用源码
- `scripts/package_fastpromptmac.sh`: 打包 `.app` 脚本
- `dist/icon.png`: 打包时使用的图标源文件
- `notes/implementation`: 实施记录
- `notes/reviews`: 评审记录

## 本地运行

```bash
swift run --package-path macos/FastPromptMac
```

## 构建

```bash
swift build --package-path macos/FastPromptMac
```

## 测试

```bash
swift test --package-path macos/FastPromptMac
```

## 打包

```bash
zsh scripts/package_fastpromptmac.sh
```

打包后会生成：

```text
dist/FastPromptMac.app
```

## 数据存储

运行数据默认写入：

```text
~/Library/Application Support/FastPrompt/prompts.sqlite3
```

当前会使用这些表：

- `prompts`
- `history`
- `allowed_apps`

## 权限要求

FastPrompt 依赖 macOS 辅助功能权限。

如果没有授权，`//` 监听、候选面板定位和自动回填都不会正常工作。

授权路径：

```text
系统设置 > 隐私与安全性 > 辅助功能
```

## 默认白名单

首次初始化时默认会加入这些应用：

- Safari
- Google Chrome
- Microsoft Edge
- Visual Studio Code
- Cursor
- ChatGPT
- Codex

默认项会自动补齐缺失值，但不会覆盖你已经手动修改过的开关状态。

## 当前状态

已完成：

- 原生菜单栏应用主流程
- `//` 监听与回填链路
- Prompt 管理与文件夹管理
- 应用白名单
- 基础单元测试
- `.app` 打包脚本

待继续完善：

- 更多真实桌面场景的手工验证
- 更稳的插入点定位 fallback
- 更精细的剪贴板恢复策略
