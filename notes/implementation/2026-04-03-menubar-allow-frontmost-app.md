# 2026-04-03 菜单栏替换“重新加载”

## 背景

菜单栏里的 `重新加载` 只是调用 `settingsViewModel.reload()`，对普通使用路径帮助很小。

## 调整

- 移除菜单项：`重新加载`
- 新增菜单项：`允许当前 App`
- 直接复用现有 `SettingsViewModel.addFrontmostApp()`，把当前前台应用加入触发白名单

## 原因

- 菜单栏更适合放“主流程即时动作”，而不是后台刷新
- 对当前产品来说，最常见的现场动作是“这个 App 里也让我能用 `//`”

## 验证

执行：

```bash
swift test --package-path macos/FastPromptMac
```
