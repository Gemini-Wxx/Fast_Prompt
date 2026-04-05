# 2026-04-04 `.app` 打包

## 目标

为 `FastPromptMac` 提供可重复执行的 macOS `.app` 打包流程，避免每次通过 `swift run` 启动。

## 新增内容

- `macos/FastPromptMac/Packaging/Info.plist`
  - 提供最小应用 bundle 元数据
  - 设置 `LSUIElement = true`，保持菜单栏应用形态
- `scripts/package_fastpromptmac.sh`
  - 执行 release 构建
  - 生成 `dist/FastPromptMac.app`
  - 拷贝可执行文件与 `Info.plist`
  - 执行 ad-hoc 签名

## 打包命令

在仓库根目录执行：

`scripts/package_fastpromptmac.sh`

## 产物

- 输出目录：`dist/FastPromptMac.app`
- 启动方式：`open "dist/FastPromptMac.app"`

## 验证

- 打包脚本已执行成功
- `codesign --verify --deep --strict dist/FastPromptMac.app` 已通过

## 当前限制

- 目前未附带自定义应用图标，系统会显示默认图标
- 目前为 ad-hoc 签名，适合本机自用；若后续需要更稳定分发，再补正式签名与 notarization
