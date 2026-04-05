# 2026-04-03 OpenAI 客户端白名单补充

## Goal

把 ChatGPT macOS 客户端和 Codex macOS 客户端加入默认允许列表，并兼容已经存在的旧数据库。

## 本轮决策

- 通过系统接口确认本机真实 bundle id：
  - `ChatGPT` -> `com.openai.chat`
  - `Codex` -> `com.openai.codex`
- 不采用“仅首次空库 seed”方案。
  - 原因：已有用户数据库里如果早就创建过 `allowed_apps`，单纯改默认数组不会把新客户端补进去。
- 改为“每次启动都补齐缺失默认项，但不覆盖已存在项”。
  - 实现方式：`INSERT OR IGNORE`
  - 结果：老库会自动得到缺失的默认项；用户手动关闭过的默认项不会被重新打开。

## 改动文件

- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Sources/FastPromptMac/Data/PromptStore.swift`
- `/Users/gemini/文件/Github/04fast_prompt/macos/FastPromptMac/Tests/FastPromptMacTests/PromptStoreTests.swift`
- `/Users/gemini/文件/Github/04fast_prompt/README.md`

## 顺手修掉的问题

- `PromptStore` 的通用执行器原先默认要求语句直接返回 `SQLITE_DONE`。
- 这会让 `PRAGMA journal_mode = WAL` 这类会先返回一行结果的语句在测试里报 `another row available`。
- 现在执行器会继续 step 到 `SQLITE_DONE`，不再把这类语句误判成错误。

## 验证

执行：

```bash
swift build --package-path macos/FastPromptMac
swift test --package-path macos/FastPromptMac
```

结果：

- `swift build` 通过
- `swift test` 通过，当前 9 个测试全部通过

## 额外说明

- 这次只补了默认允许列表，不涉及事件监听或 UI 逻辑变更。
- 如果用户已经在设置页里手动添加了 ChatGPT/Codex，不会产生重复条目，因为 `allowed_apps.bundle_id` 是主键。
