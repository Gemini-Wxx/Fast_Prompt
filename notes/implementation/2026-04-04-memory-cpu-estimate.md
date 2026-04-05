# 2026-04-04 内存与 CPU 粗测

## 目标

粗测 `FastPromptMac` 的空闲态内存与 CPU 占用，并结合实现路径评估使用态成本。

## 结果

- 构建产物二进制：`macos/FastPromptMac/.build/arm64-apple-macosx/debug/FastPromptMac`
- 可执行文件大小：约 `1.8M`
- 空闲态实测 RSS：
  - 第一次启动采样：约 `42032 KB`，即约 `41 MB`
  - 第二次启动采样：约 `46160 KB`，即约 `45 MB`
- 空闲态实测 CPU：`0.0%`

## 依据

- 通过 `ps -ax -o pid,%cpu,rss,vsz,time,comm` 观察运行中的 `FastPromptMac` 进程。
- 由于当前执行环境沙箱限制，`sample` 与 `top` 无法进一步获取更细粒度剖析数据。

## 代码侧判断

- 主体是菜单栏常驻应用，入口见 `macos/FastPromptMac/Sources/FastPromptMac/main.swift`。
- 常驻成本主要来自：
  - `EventTapService` 的全局键盘事件监听
  - `PromptStore` 持有 SQLite 连接
  - `RuntimeCatalog` 常驻内存中的提示词与白名单快照
  - `CandidatePanelController` 维护候选面板及搜索 UI
- 空闲时没有持续轮询、没有后台定时扫描、没有高频刷新，CPU 理论上应长期接近 `0%`。
- 使用时 CPU 开销主要出现在：
  - 每次按键进入 `EventTapService`
  - 触发 `//` 后进入 `CaptureSessionEngine`
  - 搜索框输入时 `RuntimeCatalog.searchPrompts` 对提示词列表做匹配与排序

## 风险与结论

- 目前更像“轻量常驻工具”，空闲态大致可按 `40 MB ~ 50 MB` 内存、`0%` 左右 CPU 估计。
- 如果后续提示词数量和内容体积明显增大，搜索阶段 CPU 峰值会先升高，因为当前实现会对候选内容做字符串匹配并排序。
- 若要得到更可信的“使用态峰值”，应在非沙箱环境下用 Activity Monitor、Instruments 或 `sample`/`top` 做交互过程采样。
