# 2026-04-05 Prompt 新建位置与文件夹拖放

## Goal

把提示词新建行为收敛到更接近 macOS 原生应用的方式：
- 新建后直接生成一条 `未命名提示词`
- 出现在当前上下文位置，而不是列表顶端
- 支持把提示词直接拖到文件夹标题上，移动进文件夹

## 改动

- 放宽普通提示词保存校验，允许空内容先创建，后续再编辑。
- 新建提示词时，先落库，再按当前上下文重新写回排序：
  - 从某条 Prompt 右键新建时，插入到该条后面
  - 从文件夹右键新建时，插入到该文件夹末尾
  - 从空白区域新建时，跟随当前选中项所属位置
- 文件夹标题增加拖放目标，拖到文件夹标题即可把 Prompt 移入该文件夹，并同步保存排序。

## 涉及文件

- `macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
- `macos/FastPromptMac/Sources/FastPromptMac/UI/SettingsView.swift`

## 验证

- `swift build --package-path macos/FastPromptMac`
- `swift test --package-path macos/FastPromptMac`

## 风险

- 当前只补了“拖到文件夹标题移入文件夹”。
- 如果后续要支持“拖到空白区域移出文件夹”，建议继续沿用同一套最小策略，不额外增加复杂拖放态。
