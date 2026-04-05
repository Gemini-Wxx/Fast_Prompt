# 2026-04-03 密度、唯一性与右键菜单

## Goal

把界面从“留白过多的展示型工具”收回到更紧凑的工作界面，并补上提示词身份约束与右键快捷操作。

## 本轮改动

### UI 密度

- 设置页整体继续保留深色，但减少了大标题、空白和大圆角的存在感。
- 左侧导航更窄，主编辑区更贴近“列表 + 编辑器”的传统工具布局。
- `SurfacePanel`、输入框、列表行、按钮全部收小了一圈，行高和间距更紧。
- 候选浮层也进一步收窄，查询提示更短，结果行更密。

### 提示词唯一性

- 新增保存前校验：
  - 标题不能为空
  - 标题不能和其他提示词标题重复
  - 标题不能和其他提示词别名冲突
  - 别名不能和其他提示词标题或别名冲突
  - 同一条提示词里别名不能重复
  - 标题和自己的别名不能相同
- 这些约束目前在应用层做，不是 SQLite 级别索引。
- 补了 3 个直接回归用例，避免后续修改误伤：
  - 更新同一条提示词且标题/别名不变时不应误报冲突
  - 标题不能等于本条提示词自己的别名
  - 同一条提示词内别名大小写重复时应拒绝保存

### 右键菜单

- 提示词列表行新增右键菜单：
  - 编辑
  - 复制标题
  - 复制别名
  - 复制内容
  - 生成副本
  - 删除
- 允许应用列表行新增右键菜单：
  - 启用 / 停用
  - 复制 Bundle ID
  - 移除

## 改动文件

- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/UI/CandidatePanelController.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Tests/FastPromptMacTests/PromptStoreTests.swift`

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 16 个测试全部通过

## 仍然存在的边界

- 标题/别名唯一性现在是保存时校验，旧数据库里的历史重复数据不会自动迁移清洗。
- 候选浮层仍然是竖向列表，不是横向输入法候选条。
- `//` 精确贴光标依旧依赖目标 App / 编辑器能否暴露足够的 AX 信息。
