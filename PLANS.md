# FastPromptMac Plan

## 当前目标

完成 macOS 原生 MVP，替代之前不适合系统级输入增强场景的 Rust + Slint 主交互。

## 已完成

- 菜单栏常驻 App 基础骨架
- SQLite 复用旧 prompt 数据
- 白名单应用过滤
- `//` 双斜杠状态机
- 极简候选浮层
- 选择后粘贴 prompt
- 取消时恢复原始输入
- 设置页改成平铺式原生分栏，不再沿用卡片化 UI
- 设置窗口与候选浮层完成一轮全量 UI 重做，统一为深色导航轨 + 暖纸色工作台风格

## 当前重点

1. 稳定 `CGEventTap` 和 Accessibility 链路
2. 保证注入按键不会被自身监听再次吃到
3. 补关键单测和最小运行级 smoke

## 下一步

1. 做 Safari / Chrome / VS Code / Cursor 的实机 smoke
2. 对新的候选面板做一轮真实输入法与定位检查
3. 对新的设置页做一轮桌面实机顺手性检查
4. 评估是否需要把 prompt 插入从单纯 `Cmd+V` 升级为更稳的插入策略
