# 2026-04-05 gitignore 和旧 Rust 清理

## 变更

- 新增根目录 `.gitignore`，忽略 `.DS_Store`、SwiftPM `.build/`、旧 Rust `target/`、以及 `dist/FastPromptMac.app` 等打包输出。
- 删除旧 Rust 工程文件：`Cargo.toml`、`Cargo.lock`、`build.rs`、`src/`、`ui/`。
- 同步更新 `AGENTS.md`，移除“旧 Rust 版本仅作参考”的过期描述，改为保留当前仍重要的打包脚本与图标路径。

## 决策依据

- 当前主实现已明确收敛到 `macos/FastPromptMac`。
- Swift 侧未引用旧 Rust 代码；`ui/` 仅被 `build.rs` 和 Rust 源码使用。
- `dist/icon.png` 仍是打包脚本输入资源，保留在仓库中；`dist/FastPromptMac.app` 属于生成物，应忽略。

## 风险

- 历史上的 Rust 实现将不再保留在工作树中，只能通过 Git 历史回看。
- 这次会让 Git 显示大量已跟踪生成物删除，需要一次性提交清理。
