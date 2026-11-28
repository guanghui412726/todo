# macOS 菜单栏任务管理组件设计

日期：2026-11-28  
工作名称：Todo  
目标平台：macOS 14 及以上

## 1. 产品目标

Todo 是一个原生 macOS 菜单栏任务管理应用。用户无需打开主窗口，即可通过菜单栏完成任务的新增、查看、完成、撤销和删除。

产品强调三个特征：

- 极简：只有一个任务清单，不提供项目、标签、优先级或复杂筛选。
- 快速：点击菜单栏图标或使用全局快捷键即可添加任务。
- 本地优先：任务存储在本机，不依赖账号、网络或服务端。

## 2. MVP 范围

### 2.1 包含功能

- 菜单栏常驻图标和未完成任务数量。
- 点击菜单栏图标展开或收起任务面板。
- 新增任务，标题不能为空，最长 80 个字符。
- 为任务设置可选的截止日期和时间。
- 完成、撤销完成和删除任务。
- 已完成任务使用绿色状态，并默认折叠。
- 任务较多时在固定高度面板内滚动。
- 逾期任务使用红色截止时间提示。
- 全局快捷键 `⌘ ⇧ Space` 唤起输入区域。
- 可选的“登录时启动”。
- 本地持久化。
- 构建一个未进行 Apple 公证的 DMG 安装镜像。

### 2.2 暂不包含

- 账号、云同步和多设备同步。
- 系统到期通知。
- 项目、列表、标签、优先级、备注和附件。
- 重复任务和自然语言日期解析。
- 菜单栏以外的完整主窗口。
- 自动更新。
- App Store、Developer ID 签名和 Apple notarization。

## 3. 用户体验

### 3.1 菜单栏

菜单栏显示一个单色“任务豆”图标，图标旁显示未完成任务数量。图标使用 Template Image 语义，使系统自动适配浅色、深色和高对比度菜单栏。

点击图标：

- 面板关闭时：展开任务面板，并将焦点放到任务输入框。
- 面板打开时：收起任务面板。

### 3.2 面板布局

面板采用轻透、克制的 macOS 原生视觉，宽度约 380 pt，高度上限约 600 pt：

1. 顶部：标题、日期、未完成数量和设置入口。
2. 新增区：任务标题、可选截止时间和添加按钮。
3. 任务区：未完成任务列表。
4. 已完成区：默认折叠，可展开查看、撤销或删除。

任务正文使用约 13 pt 字号，常规任务行高度约 48 pt。列表超过可用高度后，只滚动任务区，顶部新增区保持可见。

### 3.3 状态表现

- 普通任务：中性色文本。
- 逾期任务：截止时间为红色，但标题保持正常可读。
- 已完成任务：勾选标记、标题和截止时间使用低饱和绿色，标题带删除线。
- 空列表：显示简短的完成提示。

### 3.4 排序规则

未完成任务排在已完成任务之前，未完成任务内部按以下顺序排序：

1. 已逾期任务，截止时间更早的在前。
2. 有未来截止时间的任务，截止时间更早的在前。
3. 无截止时间的任务，创建时间更早的在前。

已完成任务按照完成时间倒序排列。

## 4. 技术架构

应用使用原生 Swift 和 SwiftUI，不嵌入 WebView。

```text
TodoApp
├── NSStatusItem / NSPopover / App 生命周期
├── SwiftUI Views
│   ├── TaskPanelView
│   ├── TaskComposerView
│   ├── TaskListView
│   ├── TaskRowView
│   └── SettingsView
├── Application Services
│   ├── TaskStore
│   ├── GlobalShortcutService
│   └── LaunchAtLoginService
└── Persistence
    ├── SwiftData TaskItem
    └── AppStorage / UserDefaults
```

### 4.1 应用入口

`TodoApp` 使用 AppKit 的 `NSStatusItem` 创建菜单栏入口，以 `NSPopover` 承载 `NSHostingController<TaskPanelView>`。SwiftUI 负责全部业务界面，AppKit 外壳只负责菜单栏按钮、面板展开/收起、焦点恢复和全局快捷键触发。

选择 `NSStatusItem + NSPopover` 而不是 `MenuBarExtra`，是因为全局快捷键必须能够可靠地主动展开同一个任务面板；`MenuBarExtra` 没有公开的编程式展开 API。应用默认不显示 Dock 图标，`LSUIElement` 设置为 `true`。

### 4.2 视图边界

- `TaskPanelView`：组装面板，控制整体布局和设置入口。
- `TaskComposerView`：维护临时输入状态并提交新任务。
- `TaskListView`：负责排序后的未完成与已完成分组、滚动和空状态。
- `TaskRowView`：展示单个任务，暴露完成、撤销和删除动作。
- `SettingsView`：管理登录启动和快捷键说明。

视图不直接执行持久化细节，所有任务修改通过 `TaskStore` 完成。

### 4.3 服务边界

- `TaskStore`：新增、完成、撤销、删除、查询和排序任务。
- `GlobalShortcutService`：注册和注销 `⌘ ⇧ Space`，冲突时不崩溃，并向界面暴露不可用状态。
- `LaunchAtLoginService`：封装 `SMAppService.mainApp` 的启用状态和错误。

## 5. 数据设计

任务使用 SwiftData 持久化：

```swift
@Model
final class TaskItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var dueAt: Date?
    var isCompleted: Bool
    var completedAt: Date?
}
```

字段规则：

- `id` 在创建时生成，之后保持不变。
- `title` 保存去除首尾空白后的文本，不能为空，最大 80 个字符。
- `createdAt` 在创建时写入。
- `dueAt` 可为空。
- `isCompleted` 为 `true` 时，`completedAt` 必须有值。
- 撤销完成时同时清空 `completedAt`。

SwiftData 容器使用应用沙盒内的默认持久化位置。SwiftData 初始化失败时，应用显示错误状态，不静默切换到临时内存数据库，以避免用户误以为任务已经保存。

以下轻量设置使用 `AppStorage/UserDefaults`：

- 是否展开已完成任务。
- 是否启用登录时启动。
- 首次启动引导是否已显示。

## 6. 数据流

```text
用户操作
  → SwiftUI View
  → TaskStore
  → SwiftData ModelContext
  → 保存结果或错误
  → SwiftUI 查询自动刷新
```

新增和修改操作在主 actor 上执行。每次用户动作对应一次显式保存；保存失败时保留当前界面上下文并显示可理解的错误信息。

## 7. 系统集成

### 7.1 全局快捷键

MVP 使用系统级快捷键注册封装，默认组合为 `⌘ ⇧ Space`。快捷键触发后打开菜单栏面板并聚焦输入框。

如果组合键已被其他应用占用：

- 应用继续正常运行。
- 设置页面显示快捷键不可用。
- 用户仍可通过菜单栏打开应用。

MVP 不提供自定义快捷键录制器。

### 7.2 登录时启动

使用 `ServiceManagement.SMAppService.mainApp` 管理登录项。开关失败时恢复到真实系统状态并显示错误，不保留与系统不一致的开关值。

### 7.3 权限

MVP 不申请通知、日历、通讯录、文件或辅助功能权限。全局快捷键实现不得依赖辅助功能权限。

## 8. 错误处理

- 空标题：不创建任务，输入框保持焦点。
- 标题过长：输入阶段限制为 80 个字符。
- SwiftData 保存失败：显示非阻塞错误提示，并记录调试日志。
- 快捷键注册失败：功能降级到菜单栏点击。
- 登录项注册失败：开关回滚并显示原因。
- 删除操作：MVP 直接删除，不提供回收站；按钮保持低强调但始终可访问。

## 9. 可访问性

- 菜单栏图标提供明确的 VoiceOver 标签和未完成数量。
- 所有图标按钮提供可读的 accessibility label。
- 完成状态不只依赖绿色，同时使用勾选状态和删除线。
- 支持键盘焦点、Return 添加、Escape 收起面板。
- 支持系统浅色、深色、减少动态效果和高对比度设置。
- 不使用小于 11 pt 的必要文本。

## 10. 构建与 DMG 交付

### 10.1 构建配置

- Xcode macOS App 工程。
- Swift 6 语言模式。
- 最低部署版本 macOS 14.0。
- Release 构建目标为 Apple Silicon 与 Intel 的通用应用。
- 本地开发 Bundle Identifier 为 `com.local.todo`。
- Release 使用 ad-hoc 签名，不使用 Developer ID，不提交 Apple notarization。

### 10.2 产物

最终交付：

```text
dist/
├── Todo.app
└── Todo.dmg
```

DMG 中包含：

```text
Todo.app
Applications → /Applications
```

构建脚本使用系统自带的 `xcodebuild`、`codesign --sign -`、`hdiutil` 和 `spctl` 完成构建、ad-hoc 签名、镜像生成和基础校验，不引入第三方打包工具。

### 10.3 非公证版本的用户体验

从网络下载 DMG 后，macOS Gatekeeper 可能阻止首次启动。用户需要前往“系统设置 → 隐私与安全性”选择“仍要打开”。企业管理设备可能不允许用户绕过该限制。

应用结构仍遵循 Hardened Runtime 兼容原则，未来可在不改动业务架构的情况下替换为 Developer ID 签名和 Apple notarization 流程。

## 11. 测试策略

### 11.1 单元测试

- 标题清理和长度限制。
- 完成与撤销时 `completedAt` 的一致性。
- 逾期、有截止时间、无截止时间的排序。
- 已完成任务的倒序排列。
- 快捷键注册失败的状态处理。
- 登录项失败后的状态回滚。

SwiftData 测试使用内存容器，测试之间相互隔离。

### 11.2 UI 与集成验证

- 菜单栏面板可展开、收起并重新聚焦输入框。
- 新增、完成、撤销、删除和截止时间展示正确。
- 大量任务时只有列表区域滚动。
- 已完成分组可以折叠和展开。
- 深色模式、浅色模式和 VoiceOver 标签可用。
- 应用退出并重启后任务仍然存在。
- DMG 可挂载，`Todo.app` 可复制到 `/Applications`。
- 在未公证应用的预期 Gatekeeper 流程下可由用户手动放行。

## 12. 验收标准

满足以下条件即完成 MVP：

1. 应用在 macOS 14 及以上系统以菜单栏组件运行，不显示常规主窗口。
2. 用户可以在不使用鼠标以外主窗口的情况下完成全部任务操作。
3. 任务与截止时间在应用重启后保持不变。
4. 排序、逾期和绿色完成状态符合本设计。
5. 20 项以上任务不会撑大面板，列表可正常滚动。
6. 快捷键或登录项失败不会导致应用退出或任务丢失。
7. 单元测试通过，Release 构建成功。
8. 生成的未公证 `Todo.dmg` 可以挂载并安装应用。

