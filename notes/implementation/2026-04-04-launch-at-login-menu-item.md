# 2026-04-04 登录时启动菜单项

## 目标

在菜单栏菜单中加入“登录时启动”勾选项，点击后可切换开机登录时自动启动。

## 实现

- 新增 `LaunchAtLoginService`
  - 文件：`macos/FastPromptMac/Sources/FastPromptMac/Services/LaunchAtLoginService.swift`
  - 基于 `ServiceManagement.SMAppService.mainApp`
  - 负责读取当前登录项状态、注册、取消注册、打开系统设置登录项页
- 更新 `MenuBarController`
  - 文件：`macos/FastPromptMac/Sources/FastPromptMac/App/MenuBarController.swift`
  - 新增“登录时启动”菜单项
  - 菜单展开时刷新勾选状态
- 更新 `AppDelegate`
  - 文件：`macos/FastPromptMac/Sources/FastPromptMac/App/AppDelegate.swift`
  - 处理切换动作
  - 当系统要求额外批准时，弹窗引导到“系统设置 > 通用 > 登录项”

## 限制

- 该能力只对打包后的 `.app` 生效。
- 如果从 `swift run` 或 `.build/.../FastPromptMac` 直接启动，切换时会提示必须从 `FastPromptMac.app` 启动。

## 验证

- `swift build --package-path macos/FastPromptMac`
- `swift test --package-path macos/FastPromptMac`
- `scripts/package_fastpromptmac.sh`

以上均已通过。
