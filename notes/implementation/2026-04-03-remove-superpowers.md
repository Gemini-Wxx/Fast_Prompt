# 2026-04-03 移除 Superpowers 插件与技能

## Goal

把本机 Codex 环境中的 superpowers 相关插件、skills 和主动配置引用全部移除，避免后续会话继续自动加载。

## 已处理项

- 删除 `~/.agents/skills/superpowers` 软链接
- 删除 `~/.npm/_npx/cea003db83c2d5d1/node_modules/superpowers-codex` 包目录
- 清理 `~/.codex/AGENTS.md` 中的 Superpowers Workflow 段落
- 清理 `~/.codex/config.toml` 中指向 superpowers-codex 的 skill 配置项

## 验证

复查了以下位置：

- `~/.agents/skills`
- `~/.npm/_npx/cea003db83c2d5d1/node_modules`
- `~/.codex/AGENTS.md`
- `~/.codex/config.toml`

结果：

- 活动技能软链接已不存在
- superpowers-codex 包体已不存在
- Codex 主配置中不再有 superpowers 的有效引用

## Remaining Risk

- `~/.codex/sessions` 与 `~/.codex/archived_sessions` 里仍保留历史会话文本命中，这些只是历史记录，不是活动插件或技能来源。
- 如果后续再次执行某个会重新安装 superpowers 的脚本，相关目录可能会被重新创建。
