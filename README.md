# Todo

Todo 是适用于 macOS 14 及更高版本的本地菜单栏待办应用，支持 Apple 芯片和 Intel Mac。点击菜单栏的任务豆查看待办，或按 **⌘ ⇧ Space** 快速添加任务。任务保存在本机。

## 安装

打开 `Todo.dmg`，将 `Todo.app` 拖到 `Applications`，然后在“应用程序”中打开 Todo。启动后，任务豆会出现在菜单栏。

本版本使用 ad-hoc 签名，未经过 Apple 公证。从网络下载后，Gatekeeper 可能阻止首次打开。如果你信任下载来源，可在首次尝试打开后前往“系统设置 → 隐私与安全性 → 仍要打开”。受管理的 Mac 可能受组织策略限制。`spctl --assess --type execute dist/Todo.app` 拒绝此版本属于预期结果。

## 构建和验证

在 macOS 上安装含 Swift 6 的 Xcode（已验证 Xcode 16.4），从仓库根目录运行：

```bash
bash Scripts/build-dmg.sh Release
bash Scripts/check-release.sh dist/Todo.app dist/Todo.dmg
```

如需指定 Xcode，可在当前终端导出 `DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer`。构建脚本会在 `build/` 编译通用可执行文件，将可运行的应用与安装镜像写入 `dist/`。验证脚本检查 bundle 元数据、双架构、签名和挂载内容，完成后会弹出镜像。

构建时，图标生成器与菜单栏的 `TaskBeanIconRenderer.swift` 一起编译，将同一张 20 × 18 点任务豆绘图着色后绘制在 1024 × 1024 像素的底板上，再缩放生成所有 macOS iconset 尺寸。

测试结果、产物 SHA-256 和待人工验收项目见 [Todo 发布验证记录](docs/superpowers/verification/2026-11-28-macos-menu-bar-task-manager.md)。
