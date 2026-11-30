# Todo for macOS

一个简洁、优雅的 macOS 菜单栏任务管理工具。Todo 使用原生 AppKit、SwiftUI 与 SwiftData 构建，任务仅保存在本机，不依赖账号、云服务或第三方运行时。

点击菜单栏中的任务豆即可查看任务，也可以使用 **⌘ ⇧ Space** 快速打开面板并开始输入。

## 功能特性

- 原生菜单栏应用，不占用 Dock
- 快速添加任务，标题最长 80 个字符
- 可选截止日期与时间
- 自动区分今天、明天、未来日期和逾期任务
- 完成任务后使用绿色状态与删除线展示
- 已完成任务默认折叠，可随时展开查看
- 任务较多时在固定尺寸面板内滚动
- 支持删除、撤销和失败重试
- 支持 **⌘ ⇧ Space** 全局快捷键
- 可选择登录 macOS 时自动启动
- 自适应浅色、深色和高对比度外观
- SwiftData 本地持久化
- App Sandbox 沙盒隔离
- 同时支持 Apple Silicon 与 Intel Mac

## 系统要求

| 项目 | 要求 |
| --- | --- |
| 操作系统 | macOS 14.0 或更高版本 |
| 处理器 | Apple Silicon（arm64）或 Intel（x86_64） |
| 开发环境 | Xcode 16 或兼容 Swift 6 的版本 |
| 已验证环境 | Xcode 16.4、macOS 15.5、Apple Silicon |

## 安装

### 使用 DMG

1. 获取 `Todo.dmg`。如果仓库已发布 GitHub Release，可以从发布页下载；也可以按照下方步骤在本机构建。
2. 双击打开 `Todo.dmg`。
3. 将 `Todo.app` 拖入 `Applications`。
4. 从“应用程序”目录启动 Todo。
5. 启动后，任务豆图标会出现在 macOS 顶部菜单栏。

### 首次打开与 Gatekeeper

当前版本采用 ad-hoc 签名，**未经 Apple 公证**。从网络下载后，macOS 可能阻止首次打开。

如果你信任应用来源：

1. 先尝试打开一次 Todo。
2. 进入“系统设置 → 隐私与安全性”。
3. 找到 Todo 的拦截提示，点击“仍要打开”。
4. 在确认窗口中再次选择打开。

受组织策略管理的 Mac 可能无法手动放行。对于本项目的非公证构建，`spctl` 返回 `rejected` 属于预期结果。

## 使用方法

### 打开与收起

- 点击菜单栏任务豆，在弹出面板中管理任务。
- 再次点击任务豆，或点击面板外部，即可收起面板。
- 按 **⌘ ⇧ Space** 可从其他应用快速打开 Todo。
- 如果快捷键与其他应用冲突，仍可从菜单栏打开。

### 添加任务

1. 在顶部输入框中填写任务标题。
2. 如有需要，点击“截止时间”选择日期与时间。
3. 按 Return，或点击绿色“添加”按钮。

任务会按状态和截止时间排序：逾期任务优先，其次是即将到期任务，最后是不设截止时间的任务。

### 完成与删除

- 点击任务左侧的圆形按钮切换完成状态。
- 完成的任务显示为绿色，并移动到默认折叠的“已完成”分组。
- 点击任务右侧的删除按钮可删除任务。
- 删除操作支持系统撤销语义；保存失败时，面板会保留可重试操作。

### 设置

点击面板右上角的齿轮按钮，可以：

- 开启或关闭“登录时启动”
- 查看全局快捷键状态
- 在快捷键不可用时查看菜单栏打开提示

## 数据与隐私

Todo 坚持本地优先：

- 任务通过 SwiftData 保存在当前 Mac 上。
- 应用不需要注册账号。
- 应用不连接业务服务器，也不上传任务内容。
- 当前权限仅启用 `com.apple.security.app-sandbox`。
- 不申请网络、通讯录、日历、照片、摄像头、麦克风或定位权限。
- 沙盒数据位于 macOS 管理的容器目录中，通常为：

```text
~/Library/Containers/com.local.todo/Data/Library/Application Support/
```

删除应用本身不会自动删除容器中的本地任务数据。

## 技术方案

| 层级 | 实现 |
| --- | --- |
| 菜单栏与弹出面板 | `NSStatusItem` + `NSPopover` |
| 用户界面 | SwiftUI |
| 本地存储 | SwiftData |
| 全局快捷键 | Carbon Hot Key API 封装 |
| 登录时启动 | `SMAppService` |
| 应用图标 | AppKit 程序化绘制任务豆 |
| 打包 | Universal Mach-O + ad-hoc 签名 + DMG |
| 最低系统版本 | macOS 14.0 |

菜单栏图标和应用图标共用任务豆几何定义，避免两个入口的视觉风格漂移。

## 本地开发

### 获取代码

```bash
git clone https://github.com/guanghui412726/todo.git
cd todo
```

### 使用 Xcode

项目采用 Swift Package Manager 管理，可以直接使用 Xcode 打开 `Package.swift`，选择 `Todo` Scheme 后运行。

如果 Xcode 不在系统默认路径，可以只为当前命令设置 `DEVELOPER_DIR`，无需修改全局 `xcode-select`：

```bash
export DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer
```

### 运行测试

```bash
xcrun xcodebuild \
  -scheme Todo \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/todo-derived \
  test
```

测试覆盖任务增删改、完成与撤销、截止时间展示与排序、SwiftData 持久化、快捷键降级提示、登录项状态、紧凑布局和大量任务滚动。

## 构建应用与 DMG

在仓库根目录运行：

```bash
bash Scripts/build-dmg.sh Release
```

构建脚本会：

1. 编译 `arm64 + x86_64` Universal Release 可执行文件。
2. 生成任务豆图标资源。
3. 组装 `Todo.app`。
4. 使用 App Sandbox entitlement 进行 ad-hoc 签名。
5. 创建带有 `Applications` 快捷入口的 `Todo.dmg`。
6. 将产物写入 `dist/`。

生成结果：

```text
dist/Todo.app
dist/Todo.dmg
```

`build/` 与 `dist/` 是本地产物目录，不提交到 Git。

## 验证发布产物

```bash
bash Scripts/check-release.sh dist/Todo.app dist/Todo.dmg
```

验证脚本会检查：

- Bundle 标识、显示名称、最低系统版本与 `LSUIElement`
- `arm64` 和 `x86_64` 双架构
- 两个架构的 ad-hoc 签名
- 源应用和 DMG 内应用的 App Sandbox entitlement
- DMG 只读挂载、应用内容与 `/Applications` 链接
- 校验完成后正确卸载镜像

打包回归测试：

```bash
DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer \
  bash Tests/Packaging/test-rollback.sh

bash Tests/Packaging/test-release-sandbox.sh
```

详细的测试结果、产物哈希和待人工验收项目见 [Todo 发布验证记录](docs/superpowers/verification/2026-11-28-macos-menu-bar-task-manager.md)。

## 项目结构

```text
.
├── Package.swift                 # Swift Package 定义
├── Resources/                    # Info.plist、图标与沙盒权限
├── Scripts/                      # 图标生成、DMG 构建与发布校验
├── Sources/Todo/
│   ├── Models/                   # SwiftData 模型
│   ├── Services/                 # 快捷键、登录项和弹窗状态
│   ├── Stores/                   # 本地存储操作与容器创建
│   └── UI/                       # SwiftUI 面板、任务行与主题
├── Tests/TodoTests/              # 单元测试与布局测试
├── Tests/Packaging/              # 打包与沙盒回归测试
└── docs/                         # 设计、计划与验证记录
```

## 已知限制

- 当前发行包未经 Apple 公证，首次打开可能需要手动放行。
- 若刷新恰好发生在截止时刻，逾期颜色最多可能延迟一分钟更新。
- macOS 14 上的 Vision OCR 渲染回归仍需在对应系统运行时验证。
- 菜单栏交互、实体键盘、VoiceOver、登录项、重启持久化和拖拽安装仍保留人工验收步骤；自动化测试不能替代这些观察。

## 参与贡献

欢迎通过 Issue 报告问题或提出建议。提交代码前请确保：

1. 变更范围清晰，不引入非必要权限或网络依赖。
2. 相关测试已补充并通过。
3. Universal Release 与 DMG 校验仍然通过。
4. UI 变更同时考虑浅色、深色、高对比度和辅助功能。

## 许可证

本项目采用 [Apache License 2.0](LICENSE)。
