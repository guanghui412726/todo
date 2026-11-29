import AppKit
import SwiftData
import SwiftUI

extension Notification.Name {
    static let focusTaskInput = Notification.Name("Todo.focusTaskInput")
    static let clearTaskInputFocus = Notification.Name("Todo.clearTaskInputFocus")
}

@MainActor
final class TodoAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private var container: ModelContainer?
    private let popover = NSPopover()
    private var presentation = PopoverPresentationState()
    private let shortcut = GlobalShortcutService()
    private let launchAtLogin = LaunchAtLoginService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        if let button = item.button {
            button.image = TaskBeanIconRenderer.makeTemplateImage()
            button.imagePosition = .imageLeading
            button.setAccessibilityLabel("Todo")
            button.target = self
            button.action = #selector(togglePopover)
        }

        popover.behavior = .transient
        popover.delegate = self
        let shortcutStatus = shortcut.start { [weak self] in self?.showPopover() }
        do {
            let container = try ModelContainer(for: TaskItem.self)
            self.container = container
            let context = container.mainContext
            let active = FetchDescriptor<TaskItem>(predicate: #Predicate { !$0.isCompleted })
            updateStatusItem(activeCount: try context.fetchCount(active))
            let panel = TaskPanelView(store: TaskStore(modelContext: context),
                                      launchAtLogin: launchAtLogin,
                                      shortcutStatus: shortcutStatus) { [weak self] count in
                self?.updateStatusItem(activeCount: count)
            }
            popover.contentViewController = NSHostingController(rootView: panel.modelContainer(container))
        } catch {
            popover.contentViewController = NSHostingController(rootView:
                Text("无法打开本地任务清单，请重新启动 Todo。")
                    .padding().frame(width: TaskTheme.panelWidth)
            )
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcut.stop()
    }

    func showPopover() {
        guard let button = statusItem?.button else { return }
        NSApp.activate()
        if popover.isShown {
            requestInputFocus()
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    func hidePopover() {
        popover.close()
    }

    @objc func togglePopover() {
        if presentation.isOpen {
            hidePopover()
        } else {
            showPopover()
        }
    }

    func popoverWillShow(_ notification: Notification) {
        presentation.open()
    }

    func popoverDidShow(_ notification: Notification) {
        requestInputFocus()
    }

    func popoverWillClose(_ notification: Notification) {
        presentation.close()
        NotificationCenter.default.post(name: .clearTaskInputFocus, object: self)
    }

    private func updateStatusItem(activeCount: Int) {
        statusItem?.button?.title = " \(activeCount)"
        statusItem?.button?.setAccessibilityLabel("Todo，\(activeCount) 项待办")
    }

    private func requestInputFocus() {
        popover.contentViewController?.view.window?.makeKey()
        NotificationCenter.default.post(name: .focusTaskInput, object: self)
    }
}
