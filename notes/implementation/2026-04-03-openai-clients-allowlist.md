# 2026-04-03 OpenAI 客户端白名单补充

## Goal

把 macOS 原生版的默认允许应用补到包含 OpenAI 自家的桌面客户端，并兼容已经存在的旧数据库。

## 本轮确认到的真实 bundle id

通过系统脚本实机确认：

- ChatGPT: `com.openai.chat`
- Codex: `com.openai.codex`

对应安装路径：

- `/Applications/ChatGPT.app`
- `/Applications/Codex.app`

## 代码调整

文件：

- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
- `/Users/gemini/文件/Github/04fast_prompt/README.md`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Tests/FastPromptMacTests/PromptStoreTests.swift`

改动：

- 默认允许应用列表新增：
  - ChatGPT
  - Codex
- 初始化逻辑从“仅当 `allowed_apps` 为空时才整体 seed”改成“对默认项逐条 `INSERT OR IGNORE`”。
  - 这样旧库升级后会自动补齐缺失的默认项。
  - 已存在的条目不会被覆盖，因此用户自己改过的 enabled 状态仍保留。
- README 同步补充了 ChatGPT / Codex，并说明“会自动补齐缺失默认项，但不会覆盖已手动修改的开关状态”。

## 顺手修到的旧问题

新增 `PromptStore` 测试时暴露出一个数据库执行层问题：

- `stepDone()` 原先只接受 `SQLITE_DONE`
- 但 `PRAGMA journal_mode = WAL` 这类语句会先返回 `SQLITE_ROW`
- 现在已经改成可跳过 `SQLITE_ROW`，直到真正走到 `SQLITE_DONE`

这让 `PromptStore` 初始化在测试里更稳定，也更符合 SQLite 实际行为。

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 9 个测试全部通过
