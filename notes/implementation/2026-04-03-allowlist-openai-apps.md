# 2026-04-03 OpenAI 客户端白名单补充

## Goal

把 macOS 原生版的默认允许应用补到 ChatGPT 客户端和 Codex 客户端，并确保：

- 新装数据库默认就有这两个应用
- 已有旧数据库也会自动补齐缺失项
- 用户已经手动关闭过的默认项不会被升级重新打开

## 本轮决策

### 1. 真实 bundle id

通过系统查询确认：

- `ChatGPT.app` -> `com.openai.chat`
- `Codex.app` -> `com.openai.codex`

## 代码改动

文件：

- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Tests/FastPromptMacTests/PromptStoreTests.swift`
- `/Users/gemini/文件/Github/04fast_prompt/README.md`

改动点：

- `PromptStore` 初始化时不再只在 `allowed_apps` 为空时做 seed。
- 改成每次启动都执行“默认白名单补齐”，但使用 `INSERT OR IGNORE`：
  - 缺失项会补进来
  - 已存在项不会被覆盖
  - 已手动关闭的 app 不会被重新启用
- 默认白名单新增：
  - `com.openai.chat`
  - `com.openai.codex`
- 新增两条测试：
  - 确认 ChatGPT / Codex 默认存在
  - 确认升级后不会覆盖已有 disabled 状态

## 顺手修掉的问题

新加 `PromptStore` 测试时暴露出一个旧问题：

- `PromptStore.execute()` 统一调用 `stepDone()`，而 `PRAGMA journal_mode = WAL` 这类语句会返回一行结果。
- 旧实现只接受 `SQLITE_DONE`，会把 `SQLITE_ROW` 当成错误，报 `another row available`。
- 现在 `stepDone()` 已改成“忽略中间 `SQLITE_ROW`，一直推进到 `SQLITE_DONE`”。

这让 `PromptStore` 的初始化路径在测试里也能稳定跑通。

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 9 个测试全部通过
