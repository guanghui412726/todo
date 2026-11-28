# macOS Menu Bar Task Manager Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS 14+ menu-bar task manager with local SwiftData persistence, deadlines, compact SwiftUI UI, global quick-add, and an unsigned/ad-hoc signed DMG installer.

**Architecture:** Use an AppKit shell (`NSStatusItem` + `NSPopover`) to own menu-bar behavior, popover lifecycle, focus, and global shortcut activation. Embed a SwiftUI task panel in `NSHostingController`; route all task mutations through `TaskStore`, backed by SwiftData. Package the Release executable into a standard `.app`, ad-hoc sign it, and create a DMG using only Apple command-line tools.

**Tech Stack:** Swift 6, SwiftUI, AppKit, SwiftData, ServiceManagement, XCTest, Swift Package Manager, `xcodebuild`/`swift build`, `codesign`, `hdiutil`, `spctl`.

**Spec:** `docs/superpowers/specs/2026-11-28-macos-menu-bar-task-manager-design.md`

## Global Constraints

- Minimum deployment target: macOS 14.0.
- Native Swift/SwiftUI; no WebView and no third-party runtime dependencies.
- AppKit shell must use `NSStatusItem + NSPopover + NSHostingController<TaskPanelView>`.
- Tasks are local-only and persisted with SwiftData; settings use `AppStorage/UserDefaults`.
- Default global shortcut is `⌘ ⇧ Space`; registration failure must degrade gracefully.
- Default completed-task section is collapsed; completed rows use green state styling.
- Task title is trimmed, non-empty, and limited to 80 characters.
- Release output is an unsigned/ad-hoc signed `Todo.app` plus `Todo.dmg`; no notarization.
- Use SwiftData in-memory containers for isolated tests.
- Do not request notification, calendar, contacts, file, or accessibility permissions.
- Every task below ends with a focused verification command and a commit.

## File Map

Create the following structure:

```text
Package.swift
Sources/Todo/
  TodoApp.swift
  AppDelegate.swift
  Models/TaskItem.swift
  Stores/TaskStore.swift
  Stores/ModelContainerFactory.swift
  Services/GlobalShortcutService.swift
  Services/LaunchAtLoginService.swift
  Services/PopoverPresentationState.swift
  UI/TaskPanelView.swift
  UI/TaskComposerView.swift
  UI/TaskListView.swift
  UI/TaskRowView.swift
  UI/SettingsView.swift
  UI/TaskTheme.swift
  UI/TaskBeanIconRenderer.swift
  UI/TaskPresentation.swift
Tests/TodoTests/
  TaskStoreTests.swift
  TaskSortingTests.swift
  AppSmokeTests.swift
  TestModelContainer.swift
  AppShellTests.swift
  TaskPanelFormattingTests.swift
  LaunchAtLoginServiceTests.swift
  PersistenceTests.swift
Resources/Info.plist
Resources/AppIcon.iconset/
  icon_16x16.png
  icon_16x16@2x.png
  icon_32x32.png
  icon_32x32@2x.png
  icon_128x128.png
  icon_128x128@2x.png
  icon_256x256.png
  icon_256x256@2x.png
  icon_512x512.png
  icon_512x512@2x.png
Scripts/generate-icons.swift
Scripts/build-dmg.sh
Scripts/check-release.sh
README.md
docs/superpowers/verification/2026-11-28-macos-menu-bar-task-manager.md
```

`Package.swift` defines the executable target and test target. `Resources/Info.plist` is copied into the built app bundle by the packaging script; it sets `LSUIElement=true`, bundle identifier, display name, and minimum system version.

### Task 1: Establish the Swift Package and App Bundle Contract

**Files:**
- Create: `Package.swift`
- Create: `Resources/Info.plist`
- Create: `Sources/Todo/TodoApp.swift`
- Create: `Sources/Todo/AppDelegate.swift`
- Test: `Tests/TodoTests/AppSmokeTests.swift`

**Interfaces:**
- Produces executable module `Todo` with `@main` entry point.
- Produces `TodoAppDelegate` implementing `NSApplicationDelegate`.
- Produces an app-bundle contract consumed by later packaging tasks: executable path `Todo.app/Contents/MacOS/Todo` and bundle identifier `com.local.todo`.

- [ ] **Step 1: Write the failing smoke test**

Create `Tests/TodoTests/AppSmokeTests.swift` with a smoke test that imports the package module:

```swift
import XCTest
@testable import Todo

final class AppSmokeTests: XCTestCase {
    func testPackageModuleLoads() {
        XCTAssertTrue(TodoApp.appName == "Todo")
    }
}
```

- [ ] **Step 2: Run the test to verify the package is not yet configured**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test`

Expected: FAIL because the package, scheme, and `TodoApp.appName` do not exist yet. If `xcodebuild` is unavailable, record the prerequisite failure: install full Xcode and select it with `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` before continuing.

- [ ] **Step 3: Add the package and app entry point**

`Package.swift` must declare a macOS 14 executable and test target:

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Todo",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Todo", targets: ["Todo"])],
    targets: [
        .executableTarget(name: "Todo", path: "Sources/Todo"),
        .testTarget(name: "TodoTests", dependencies: ["Todo"], path: "Tests/TodoTests")
    ]
)
```

`TodoApp.swift` must expose `static let appName = "Todo"` and use an AppKit entry point because the app has no normal window scene:

```swift
@main
enum TodoApp {
    static let appName = "Todo"

    @MainActor
    static func main() {
        let application = NSApplication.shared
        let delegate = TodoAppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
    }
}
```

`AppDelegate.swift` must create an `NSStatusItem` with variable length and set `NSApp.setActivationPolicy(.accessory)`; do not add task behavior yet.

`Resources/Info.plist` must include `CFBundleIdentifier=com.local.todo`, `CFBundleName=Todo`, `CFBundleDisplayName=Todo`, `LSUIElement=true`, and `LSMinimumSystemVersion=14.0`.

- [ ] **Step 4: Run the smoke test again**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test`

Expected: PASS for `testPackageModuleLoads` once full Xcode is selected. With only Command Line Tools, the expected diagnostic is the missing SwiftData macro/plugin or unavailable Xcode scheme; do not claim success from that environment.

- [ ] **Step 5: Commit**

```bash
git add Package.swift Resources/Info.plist Sources/Todo Tests/TodoTests
git commit -m "build: scaffold native macOS todo app"
```

### Task 2: Add the SwiftData Model and Deterministic Task Store

**Files:**
- Create: `Sources/Todo/Models/TaskItem.swift`
- Create: `Sources/Todo/Stores/TaskStore.swift`
- Create: `Tests/TodoTests/TestModelContainer.swift`
- Create: `Tests/TodoTests/TaskStoreTests.swift`
- Create: `Tests/TodoTests/TaskSortingTests.swift`

**Interfaces:**
- `TaskItem`: `@Model final class` with `id`, `title`, `createdAt`, `dueAt`, `isCompleted`, `completedAt`.
- `TaskStore(modelContext: ModelContext, now: @escaping () -> Date = Date.init)` with `add(title:dueAt:)`, `toggleCompletion(_:)`, `delete(_:)`, and `save()`.
- `TaskStore.sortedActive(_:)` and `TaskStore.sortedCompleted(_:)` are pure functions usable in tests.

- [ ] **Step 1: Write failing model and store tests**

Define `TestModelContainer.makeContext()` to return a fresh `ModelContext` backed by `ModelConfiguration(isStoredInMemoryOnly: true)`. Cover trimming/validation, completion timestamp invariants, and the exact sort order:

```swift
@MainActor
func testAddTrimsTitleAndRejectsBlank() throws {
    let context = try TestModelContainer.makeContext()
    let now = Date(timeIntervalSince1970: 1_000)
    let store = TaskStore(modelContext: context, now: { now })

    let task = try store.add(title: "  写周报  ", dueAt: nil)
    XCTAssertEqual(task.title, "写周报")
    XCTAssertEqual(task.createdAt, now)
    XCTAssertThrowsError(try store.add(title: "   ", dueAt: nil)) {
        XCTAssertEqual($0 as? TaskStoreError, .emptyTitle)
    }
}

@MainActor
func testCompletingSetsCompletedAtAndUndoClearsIt() throws {
    let context = try TestModelContainer.makeContext()
    let now = Date(timeIntervalSince1970: 2_000)
    let store = TaskStore(modelContext: context, now: { now })
    let task = try store.add(title: "完成测试", dueAt: nil)

    try store.toggleCompletion(task)
    XCTAssertTrue(task.isCompleted)
    XCTAssertEqual(task.completedAt, now)

    try store.toggleCompletion(task)
    XCTAssertFalse(task.isCompleted)
    XCTAssertNil(task.completedAt)
}

func testActiveSortsOverdueThenDueThenUndated() {
    let now = Date(timeIntervalSince1970: 10_000)
    let overdue = TaskItem(title: "逾期", createdAt: now, dueAt: now.addingTimeInterval(-60))
    let soon = TaskItem(title: "较近", createdAt: now, dueAt: now.addingTimeInterval(60))
    let later = TaskItem(title: "较远", createdAt: now, dueAt: now.addingTimeInterval(120))
    let undated = TaskItem(title: "无日期", createdAt: now.addingTimeInterval(-300))

    let result = TaskStore.sortedActive([undated, later, overdue, soon], now: now)
    XCTAssertEqual(result.map(\.title), ["逾期", "较近", "较远", "无日期"])
}

func testCompletedSortsNewestCompletionFirst() {
    let older = TaskItem(title: "较早完成", isCompleted: true, completedAt: Date(timeIntervalSince1970: 1_000))
    let newer = TaskItem(title: "较晚完成", isCompleted: true, completedAt: Date(timeIntervalSince1970: 2_000))

    XCTAssertEqual(TaskStore.sortedCompleted([older, newer]).map(\.title), ["较晚完成", "较早完成"])
}
```

Use `ModelConfiguration(isStoredInMemoryOnly: true)` and `ModelContainer(for: TaskItem.self, configurations: configuration)` in `TestModelContainer.swift`.

- [ ] **Step 2: Run the focused tests and verify failure**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test -only-testing:TodoTests/TaskStoreTests -only-testing:TodoTests/TaskSortingTests`

Expected: FAIL because `TaskItem`, `TaskStore`, and test container helpers are not implemented.

- [ ] **Step 3: Implement the model and store**

`TaskItem` must expose an initializer with injectable values for deterministic tests:

```swift
init(
    id: UUID = UUID(),
    title: String,
    createdAt: Date = Date(),
    dueAt: Date? = nil,
    isCompleted: Bool = false,
    completedAt: Date? = nil
)
```

`TaskStore` must accept `init(modelContext: ModelContext, now: @escaping () -> Date = Date.init)`. `add` trims whitespace, throws `TaskStoreError.emptyTitle` or `.titleTooLong`, assigns `UUID()` and `now()`, and inserts into the model context. The UI additionally limits input to 80 characters. `toggleCompletion` sets `completedAt=now()` when checking and `nil` when unchecking. `sortedActive(_:now:)` compares due dates with nil last and then `createdAt`; `sortedCompleted(_:)` compares `completedAt` descending.

- [ ] **Step 4: Run the focused tests and verify success**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test -only-testing:TodoTests/TaskStoreTests -only-testing:TodoTests/TaskSortingTests`

Expected: all model/store/sorting tests PASS with the in-memory container.

- [ ] **Step 5: Commit**

```bash
git add Sources/Todo/Models Sources/Todo/Stores Tests/TodoTests
git commit -m "feat: add swiftdata task store"
```

### Task 3: Implement the AppKit Menu-Bar Shell and Popover Lifecycle

**Files:**
- Modify: `Sources/Todo/AppDelegate.swift`
- Create: `Sources/Todo/Services/GlobalShortcutService.swift`
- Create: `Sources/Todo/Services/PopoverPresentationState.swift`
- Create: `Sources/Todo/UI/TaskPanelView.swift`
- Create: `Sources/Todo/UI/TaskBeanIconRenderer.swift`
- Create: `Tests/TodoTests/AppShellTests.swift`

**Interfaces:**
- `TodoAppDelegate` exposes `showPopover()`, `hidePopover()`, and `togglePopover()`.
- `GlobalShortcutService` exposes `start(handler:)`, `stop()`, `isRegistered`, and a failure state without throwing from the app lifecycle.
- `TaskPanelView` initially renders static shell content (`Text("Todo")`) so popover lifecycle can be verified before task UI is added; Task 4 replaces it with the store-backed panel.

- [ ] **Step 1: Write failing shell behavior tests**

Test a pure `PopoverPresentationState` helper for `open`, `close`, and `toggle`; test that shortcut registration failure returns `.unavailable` rather than terminating the app.

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test -only-testing:TodoTests/AppShellTests`

Expected: FAIL because the helper and service do not exist.

- [ ] **Step 3: Implement the shell**

Create the status item with the task mascot from `TaskBeanIconRenderer.makeTemplateImage()`; draw it with AppKit paths into an `NSImage` and set `isTemplate=true`. Configure a borderless `NSPopover` with `.transient` behavior and `NSHostingController(rootView: TaskPanelView())`. Clicking the status button calls `togglePopover()`. `showPopover()` calls `popover.show(relativeTo:of:preferredEdge:)` directly and posts a typed focus request after appearance; `hidePopover()` closes it and clears focus. Use Carbon `RegisterEventHotKey` behind `GlobalShortcutService`; if registration fails, leave the menu-bar path working.

- [ ] **Step 4: Run tests and verify success**

Run the focused shell tests plus `xcodebuild -scheme Todo -destination 'platform=macOS' build`.

Expected: tests PASS and the app target builds under full Xcode.

- [ ] **Step 5: Commit**

```bash
git add Sources/Todo/AppDelegate.swift Sources/Todo/Services Sources/Todo/UI/TaskPanelView.swift Sources/Todo/UI/TaskBeanIconRenderer.swift Tests/TodoTests/AppShellTests.swift
git commit -m "feat: add menu bar popover shell"
```

### Task 4: Build the SwiftUI Task Panel and Compact List

**Files:**
- Create: `Sources/Todo/UI/TaskTheme.swift`
- Create: `Sources/Todo/UI/TaskPresentation.swift`
- Create: `Sources/Todo/UI/TaskComposerView.swift`
- Create: `Sources/Todo/UI/TaskListView.swift`
- Create: `Sources/Todo/UI/TaskRowView.swift`
- Modify: `Sources/Todo/AppDelegate.swift`
- Modify: `Sources/Todo/UI/TaskPanelView.swift`
- Create: `Tests/TodoTests/TaskPanelFormattingTests.swift`

**Interfaces:**
- `TaskPanelView`: accepts `TaskStore`, uses `@Query` for live `TaskItem` values after the app shell applies `.modelContainer(container)`, and passes all mutations to the store.
- `TaskComposerView(onSubmit:)`: validates title, accepts optional `Date`, and clears on success.
- `TaskListView(activeTasks:completedTasks:onToggle:onDelete:)`: owns fixed-height scroll region and collapsed-completed state.
- `TaskRowView(task:onToggle:onDelete:)`: shows deadline, overdue state, green completed state, and accessible labels.

- [ ] **Step 1: Write failing formatting tests**

Test `TaskPresentation.deadline(for:now:calendar:) -> DeadlinePresentation?` for today, tomorrow, later dates, and overdue classification. `DeadlinePresentation` contains `text: String` and `isOverdue: Bool`. Test `TaskPresentation.visualState(for:) -> TaskVisualState` returns `.completed` for checked tasks and `.active` otherwise; SwiftUI maps `.completed` to the theme's green token while retaining the native checkbox state and strikethrough.

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test -only-testing:TodoTests/TaskPanelFormattingTests`

Expected: FAIL because formatting helpers and views do not exist.

- [ ] **Step 3: Implement the panel**

Create the normal persistent `ModelContainer(for: TaskItem.self)` and `TaskStore` in `TodoAppDelegate`, inject the container with `.modelContainer(container)`, and pass the store to `TaskPanelView`. Use a fixed-width popover-friendly layout around 380 pt. Keep the composer visible and put only the task list inside a `ScrollView`/`LazyVStack`. Use 13 pt primary text, approximately 48 pt rows, subtle sage accent, no heavy borders, and a collapsed `已完成 N 项` section. Set `accessibilityLabel` on menu-bar, settings, completion, deletion, deadline, and shortcut controls. Pressing Return submits; Escape is handled by the popover shell.

- [ ] **Step 4: Run focused tests and preview build**

Run the formatting tests and `xcodebuild -scheme Todo -destination 'platform=macOS' build`.

Expected: tests PASS; the built app shows the compact panel, scrolls 20+ items without expanding the popover, and preserves green completed rows.

- [ ] **Step 5: Commit**

```bash
git add Sources/Todo/AppDelegate.swift Sources/Todo/UI Tests/TodoTests/TaskPanelFormattingTests.swift
git commit -m "feat: add compact swiftui task panel"
```

### Task 5: Add Settings, Login Item, and Shortcut UX

**Files:**
- Create: `Sources/Todo/Services/LaunchAtLoginService.swift`
- Create: `Sources/Todo/UI/SettingsView.swift`
- Modify: `Sources/Todo/UI/TaskPanelView.swift`
- Modify: `Sources/Todo/AppDelegate.swift`
- Create: `Tests/TodoTests/LaunchAtLoginServiceTests.swift`

**Interfaces:**
- `LaunchAtLoginService.status`, `setEnabled(_:)`, and a typed error/result that permits UI rollback.
- `SettingsView(isLaunchAtLoginEnabled:onChange:)` displays login startup and the fixed shortcut `⌘ ⇧ Space`.
- App delegate injects settings and shortcut status into SwiftUI without exposing AppKit internals to row views.

- [ ] **Step 1: Write failing service tests**

Test a fake `LaunchAtLoginClient` for success, failure rollback, and unchanged state. Test shortcut-unavailable copy is exposed when registration fails.

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test -only-testing:TodoTests/LaunchAtLoginServiceTests`

Expected: FAIL because the service and fake client do not exist.

- [ ] **Step 3: Implement settings and services**

Use `SMAppService.mainApp` through a small injectable client. Persist only the requested UI preference with `@AppStorage`; after a registration error, read the real status back and restore the toggle. Keep shortcut registration failure non-fatal and show “可从菜单栏打开” helper text.

- [ ] **Step 4: Run tests and verify success**

Run the focused tests and `xcodebuild -scheme Todo -destination 'platform=macOS' build`.

Expected: tests PASS; settings toggles update without affecting task storage.

- [ ] **Step 5: Commit**

```bash
git add Sources/Todo/Services/LaunchAtLoginService.swift Sources/Todo/UI/SettingsView.swift Sources/Todo/UI/TaskPanelView.swift Sources/Todo/AppDelegate.swift Tests/TodoTests/LaunchAtLoginServiceTests.swift
git commit -m "feat: add launch at login and shortcut settings"
```

### Task 6: Wire Persistent Storage, Error States, and Accessibility

**Files:**
- Modify: `Sources/Todo/AppDelegate.swift`
- Modify: `Sources/Todo/UI/TaskPanelView.swift`
- Modify: `Sources/Todo/Stores/TaskStore.swift`
- Create: `Sources/Todo/Stores/ModelContainerFactory.swift`
- Create: `Tests/TodoTests/PersistenceTests.swift`

**Interfaces:**
- App delegate retains the `ModelContainer(for: TaskItem.self)` created for the panel and exposes an initialization-failure view when creation throws.
- `TaskStore.save()` returns `Result<Void, Error>` or throws a typed persistence error.
- Task panel exposes a non-blocking error banner with retry/dismiss actions.

- [ ] **Step 1: Write failing persistence tests**

Test inserting a task into an in-memory container, saving, creating a second context over the same store, and reading the task back. Test that a simulated save error does not clear the input model.

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test -only-testing:TodoTests/PersistenceTests`

Expected: FAIL until container wiring and error handling are present.

- [ ] **Step 3: Implement container and UI error handling**

Refactor container creation behind `ModelContainerFactory` so tests can inject a failing factory. If initialization fails, host a clear persistence error view instead of falling back to an in-memory database. Route all CRUD through `TaskStore`, preserve unsaved composer text on failure, and add VoiceOver labels plus keyboard focus behavior.

- [ ] **Step 4: Run tests and full test suite**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test`

Expected: all unit tests PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/Todo Tests/TodoTests
git commit -m "feat: persist tasks and surface storage errors"
```

### Task 7: Add App Icon and Release Packaging Scripts

**Files:**
- Create: `Resources/AppIcon.iconset/icon_16x16.png` and all macOS iconset sizes through `icon_512x512@2x.png`
- Create: `Scripts/generate-icons.swift`
- Create: `Scripts/build-dmg.sh`
- Create: `Scripts/check-release.sh`
- Modify: `Resources/Info.plist`
- Create: `README.md`

**Interfaces:**
- `Scripts/build-dmg.sh [configuration]` creates `dist/Todo.app` and `dist/Todo.dmg`.
- `Scripts/check-release.sh dist/Todo.app dist/Todo.dmg` validates bundle metadata, executable presence, mountability, and ad-hoc signature.

- [ ] **Step 1: Write the packaging check first**

Make `check-release.sh` fail with explicit messages when either artifact is missing, `CFBundleIdentifier` is wrong, `LSUIElement` is absent, or the DMG cannot be attached.

- [ ] **Step 2: Run the check and verify failure**

Run: `bash Scripts/check-release.sh dist/Todo.app dist/Todo.dmg`

Expected: FAIL with “missing Todo.app” because no Release artifacts exist.

- [ ] **Step 3: Implement the build script**

`generate-icons.swift` draws the same rounded task-bean face used by `TaskBeanIconRenderer` at 1024×1024 using AppKit/CoreGraphics, then downsamples to every required iconset size. `build-dmg.sh` must run `xcodebuild -scheme Todo -configuration Release -derivedDataPath build ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO`, create the standard `Todo.app/Contents/{MacOS,Resources}`, copy `build/Build/Products/Release/Todo`, `Info.plist`, and icon resources, create `AppIcon.icns` with `iconutil -c icns Resources/AppIcon.iconset -o dist/Todo.app/Contents/Resources/AppIcon.icns`, run `codesign --force --deep --sign - dist/Todo.app`, create a temporary staging directory containing `Todo.app` and `Applications -> /Applications`, then run `hdiutil create -volname Todo -srcfolder "$staging" -format UDZO dist/Todo.dmg`.

- [ ] **Step 4: Run packaging and validation**

Run: `bash Scripts/build-dmg.sh Release && bash Scripts/check-release.sh dist/Todo.app dist/Todo.dmg`

Expected: `dist/Todo.app` and `dist/Todo.dmg` exist; `lipo -archs dist/Todo.app/Contents/MacOS/Todo` reports both `arm64` and `x86_64`; `codesign --verify --deep --strict` passes for the ad-hoc signature; `hdiutil attach` and detach succeed. `spctl` may report that the app is not notarized; that is expected and must be documented, not treated as a build failure.

- [ ] **Step 5: Commit**

```bash
git add Resources Scripts README.md
git commit -m "build: package unsigned todo dmg"
```

### Task 8: End-to-End Verification and Handoff

**Files:**
- Modify: `README.md`
- Create: `docs/superpowers/verification/2026-11-28-macos-menu-bar-task-manager.md`

**Interfaces:**
- Verification document records exact commands, environment, artifact hashes, expected Gatekeeper behavior, and any blocked checks.

- [ ] **Step 1: Run unit tests and Release build**

Run: `xcodebuild -scheme Todo -destination 'platform=macOS' test` and `bash Scripts/build-dmg.sh Release`.

- [ ] **Step 2: Run manual acceptance checks**

Verify: menu-bar icon appears without Dock icon; click toggles the popover; add tasks with/without deadlines; complete and undo tasks; delete tasks; expand/collapse completed group; scroll 20+ tasks; restart and confirm persistence; trigger `⌘ ⇧ Space`; toggle login item; test light/dark mode and VoiceOver labels.

- [ ] **Step 3: Validate DMG and document non-notarized behavior**

Run `bash Scripts/check-release.sh dist/Todo.app dist/Todo.dmg`; record `codesign --display --verbose=4`, `spctl --assess --type execute`, and SHA-256 hashes. Explicitly state that Gatekeeper may require “系统设置 → 隐私与安全性 → 仍要打开”.

- [ ] **Step 4: Commit verification record**

```bash
git add README.md docs/superpowers/verification/2026-11-28-macos-menu-bar-task-manager.md
git commit -m "docs: record todo app verification"
```

## Self-Review Checklist

- Spec coverage: tasks 1–2 cover project, SwiftData model, validation, and sorting; tasks 3–5 cover AppKit shell, SwiftUI UI, shortcut, and login item; task 6 covers persistence and accessibility; task 7 covers non-notarized DMG; task 8 covers acceptance and handoff.
- Placeholder scan: every code step, command, type, and path is explicit.
- Type consistency: `TaskItem`, `TaskStore`, `GlobalShortcutService`, `LaunchAtLoginService`, `TaskPanelView`, and packaging script interfaces are defined before later tasks consume them.
- Environment check: full Xcode is required before compiling SwiftData macro code or running the Xcode test/build commands; the current Command Line Tools-only environment is expected to block those commands until Xcode is installed and selected.
