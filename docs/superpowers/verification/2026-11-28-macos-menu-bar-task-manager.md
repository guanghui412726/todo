# Todo 发布验证记录

验证日期为 2026-11-29（Asia/Shanghai）。验证主机为 macOS 15.5（24F74，arm64），使用 Xcode 16.4（16F6）和 macOS 15.5 SDK。最低部署目标为 macOS 14.0。最终发布代码提交为 `18ad727`，产品按非公证、ad-hoc 签名方式交付。

## 最终修复回归

以下命令从仓库根目录运行。

```bash
DEVELOPER_DIR=/Users/xy/Downloads/Xcode.app/Contents/Developer xcrun xcodebuild -scheme Todo -destination 'platform=macOS' -derivedDataPath /tmp/todo-final-derived -clonedSourcePackagesDirPath /tmp/todo-final-packages -only-testing:TodoTests/TaskPanelFormattingTests -only-testing:TodoTests/LaunchAtLoginServiceTests -only-testing:TodoTests/TaskStoreTests test
DEVELOPER_DIR=/Users/xy/Downloads/Xcode.app/Contents/Developer xcrun xcodebuild -scheme Todo -destination 'platform=macOS' -derivedDataPath /tmp/todo-final-derived -clonedSourcePackagesDirPath /tmp/todo-final-packages test
```

专项测试执行 27 项，完整套件执行 43 项，两次均为零失败。面板布局探针在 240 pt 高的容器中测得 95 pt 的列表视口和 1,152 pt 的滚动内容。任务存储测试覆盖撤销与重做，并验证注入时钟推进 60 秒后写入的完成时间。

## 最终自动化测试和 Release 构建

以下命令从仓库根目录运行。

```bash
DEVELOPER_DIR=/Users/xy/Downloads/Xcode.app/Contents/Developer xcrun xcodebuild -scheme Todo -configuration Release -destination 'generic/platform=macOS' -derivedDataPath build clean
DEVELOPER_DIR=/Users/xy/Downloads/Xcode.app/Contents/Developer bash Scripts/build-dmg.sh Release
bash Scripts/check-release.sh dist/Todo.app dist/Todo.dmg
DEVELOPER_DIR=/Users/xy/Downloads/Xcode.app/Contents/Developer /Users/xy/Downloads/Xcode.app/Contents/Developer/usr/bin/xcodebuild -scheme Todo -destination 'platform=macOS' -derivedDataPath /tmp/todo-final-derived -clonedSourcePackagesDirPath /tmp/todo-final-packages test
DEVELOPER_DIR=/Users/xy/Downloads/Xcode.app/Contents/Developer bash Tests/Packaging/test-rollback.sh
bash Tests/Packaging/test-release-sandbox.sh
```

| 检查 | 结果 |
| --- | --- |
| 完整 XCTest 套件 | 退出码 `0`，`Executed 43 tests, with 0 failures`，`** TEST SUCCEEDED **`。输出包含测试主动模拟的存储失败日志，以及 Vision OCR 测试期间的 RenderBox 私有框架警告。 |
| Release 重建 | 干净构建和打包均退出 `0`，生成通用应用 `dist/Todo.app` 和安装镜像 `dist/Todo.dmg`。 |
| Release 产物校验 | 退出码 `0`，`PASS: validated dist/Todo.app and dist/Todo.dmg`。可执行文件包含 `x86_64` 和 `arm64`，两个架构的签名均为 `Signature=adhoc`，两个架构及镜像内应用的 `com.apple.security.app-sandbox` 均为布尔值 `true`。独立 App 与镜像内 App 均通过严格签名校验。DMG 以只读方式挂载，`Applications` 链接指向 `/Applications`，两个 App 的 `Contents` 一致，校验结束后镜像已弹出。 |
| 发布失败回滚 | 退出码 `0`，`PASS: restored both dangling links after publication failed`。测试注入中途发布失败，并验证原有两个悬空符号链接均被恢复。 |
| 沙盒校验回归 | 退出码 `0`，`PASS: rejected missing sandbox in source and mounted apps`。测试分别验证源 App 和镜像内 App 缺少沙盒权限时会被拒绝，并接受正确沙盒签名的配对产物。 |

## 产物、签名和安装

```bash
codesign --display --verbose=4 dist/Todo.app
codesign --display --entitlements - dist/Todo.app
spctl --assess --type execute --verbose=4 dist/Todo.app
shasum -a 256 dist/Todo.dmg dist/Todo.app/Contents/MacOS/Todo
```

`codesign` 报告 `Identifier=com.local.todo`、Mach-O 通用二进制（`x86_64 arm64`）、`Signature=adhoc`、`TeamIdentifier=not set` 和 `com.apple.security.app-sandbox = true`。`spctl` 退出码为 `3`，输出 `dist/Todo.app: rejected`，符合此 ad-hoc 签名、未经 Apple 公证的版本的预期。

| 文件 | SHA-256 |
| --- | --- |
| `dist/Todo.dmg` | `73ba4d15bde56a4c6abe9fbda1c073e5353f5ff1ed7ec87ea0e85bc7e74308d3` |
| `dist/Todo.app/Contents/MacOS/Todo` | `8cb571a192ad25824aac337fdc842014b66e365971b1ffdfb020a89ff773c1ea` |

打开 `Todo.dmg`，将 `Todo.app` 拖到 `Applications`，然后在“应用程序”中打开 Todo。从网络下载后，Gatekeeper 可能阻止首次打开。如果信任下载来源，可在首次尝试打开后前往“系统设置 → 隐私与安全性 → 仍要打开”，再确认打开。受管理的 Mac 可能受组织策略限制。本次记录验证了镜像挂载、应用内容与签名。拖拽安装及从下载镜像触发的首次打开流程待人工确认。

## 人工验收

执行 `open -n "$PWD/dist/Todo.app"` 后，`ps aux | awk '/\\/Todo\\.app\\/Contents\\/MacOS\\/Todo/ && !/awk/ {print $2, $11}'` 确认新沙盒版进程运行。应用在 `~/Library/Containers/com.local.todo/Data/Library/Application Support` 创建了 `default.store`、WAL 和 SHM 文件；这只证明容器化存储能够初始化，不等同于人工任务重启持久化验收。应用的 `LSUIElement` 为 `true`，启动时未观测到常规应用窗口。当前 GUI 自动化无法枚举该 `LSUIElement` 应用的菜单栏状态项或其临时弹出面板。尝试发送 `⌘ ⇧ Space` 后，面板与输入焦点的变化无法观测。以下检查需要在交互式 macOS 会话中人工确认。

| 验收项 | 人工状态 | 已有证据或待观察结果 |
| --- | --- | --- |
| 菜单栏任务豆、未完成数量和 Dock 图标 | 阻塞 | App 已启动。待观察任务豆与计数是否出现，以及 Dock 是否无应用图标。 |
| 点击菜单栏图标展开和收起面板 | 阻塞 | 自动化覆盖展开、收起和切换状态。待观察真实点击及首次打开时的输入焦点。 |
| 新增有或无截止时间的任务 | 阻塞 | 自动化覆盖任务新增、截止时间格式、排序和逾期判定。待确认面板输入、时间选择和颜色显示。 |
| 完成、撤销完成、删除任务 | 阻塞 | 自动化覆盖存储操作及完成状态样式判定。待确认可通过面板按钮执行，并看到状态与计数更新。 |
| 已完成分组默认折叠及展开、收起 | 阻塞 | 待确认分组的初始状态及点击后的列表变化。 |
| 超过 20 项时滚动 | 阻塞 | 24 项的自动化测试验证列表能够滚动且容器保持固定大小。待观察菜单栏面板中的实际滚动。 |
| 退出并重启后的持久化 | 阻塞 | 自动化覆盖跨 SwiftData context 读取。待重启已添加任务的应用，并确认标题、截止时间和完成状态仍然存在。 |
| 全局快捷键 `⌘ ⇧ Space` | 阻塞 | 尝试触发后无法观察面板。待从其他应用按下快捷键，确认系统交付按键、面板打开及输入框获得焦点。 |
| 登录时启动 | 阻塞 | 服务测试覆盖注册、注销和失败状态回滚。待通过设置切换开关，并确认系统登录项及下次登录时的启动行为。 |
| 浅色与深色外观 | 阻塞 | 待切换系统外观，观察菜单栏图标、面板和任务状态的可读性。 |
| 实体键盘和焦点 | 阻塞 | 待用实体键盘确认输入焦点、Tab 移动、Return 添加及 Escape 收起。 |
| VoiceOver 朗读 | 阻塞 | 源码包含辅助功能标签。待开启 VoiceOver，实际听取状态项计数、输入控件、任务和动作按钮的朗读。 |
| 拖拽安装与 Gatekeeper 人工放行 | 阻塞 | 只读挂载、`/Applications` 链接和签名已校验，命令行评估报告预期的拒绝。待观察拖拽安装及首次打开确认。 |

## 已知待办

- 若刷新恰好发生在截止时刻，截止时间变色可能滞后最多一分钟。
- Vision OCR 回归测试受主机和运行时影响，macOS 14 运行时尚未验证。
- 13 项交互式验收仍需要人工逐项观察；自动化结果不能替代这些检查。
