# 2026-04-05 文件夹创建、删除与拖拽补齐

## Goal

继续把左侧列表交互收敛到更接近 macOS 原生应用的简单模式：
- 删除 `未命名提示词` 时不再自动补出一条新提示词
- 新建文件夹改为直接生成 `未命名文件夹`
- Prompt 在列表中可直接拖拽排序，并可拖到文件夹标题移入文件夹

## 改动

- 删除提示词后，改为选择相邻项；如果没有相邻项，则清空选中，不再自动创建新 Prompt。
- 去掉顶部的临时文件夹输入行。
- `新建文件夹` 直接落地一个 `未命名文件夹`，并按当前上下文插入到合适位置。
- 侧边栏 Prompt 行改为整行可拖，不再只依赖右侧拖拽把手。
- 文件夹顺序增加稳定持久化，保证新建文件夹能按当前上下文插入，而不是总被追加到末尾。

## 涉及文件

- `macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`

## 验证

- `swift build --package-path macos/FastPromptMac`
- `swift test --package-path macos/FastPromptMac`
- `scripts/package_fastpromptmac.sh`
