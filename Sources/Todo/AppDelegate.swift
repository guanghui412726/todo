import AppKit
import OSLog
import SwiftData
import SwiftUI

extension Notification.Name {
    static let focusTaskInput = Notification.Name("Todo.focusTaskInput")
    static let clearTaskInputFocus = Notification.Name("Todo.clearTaskInputFocus")
}

@MainActor
final class TodoAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private let containerFactory: ModelContainerFactory
    private let readActiveCount: (TaskStore) throws -> Int
    private var container: ModelContainer?
    private let popover = NSPopover()
    private var presentation = PopoverPresentationState()
    private let shortcut = GlobalShortcutService()
    private let launchAtLogin = LaunchAtLoginService()

    init(containerFactory: ModelContainerFactory = ModelContainerFactory(),
         readActiveCount: @escaping (TaskStore) throws -> Int = { try $0.activeCount() }) {
        self.containerFactory = containerFactory
        self.readActiveCount = readActiveCount
    }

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
        popover.contentViewController = makePanelController(shortcutStatus: shortcutStatus)
    }

    func makePanelController(shortcutStatus: GlobalShortcutService.State) -> NSViewController {
        do {
            let container = try containerFactory.make()
            let store = TaskStore(modelContext: container.mainContext)
            updateStatusItem(activeCount: try readActiveCount(store))
            self.container = container
            let panel = TaskPanelView(store: store,
                                      launchAtLogin: launchAtLogin,
                                      shortcutStatus: shortcutStatus,
                                      onClose: { [weak self] in self?.hidePopover() }) { [weak self] count in
                self?.updateStatusItem(activeCount: count)
            }
            return NSHostingController(rootView: panel.modelContainer(container))
        } catch {
            Logger(subsystem: "Todo", category: "Storage").error("Opening task storage failed: \(error.localizedDescription, privacy: .private)")
            let view = StorageUnavailableView(retry: { [weak self] in
                guard let self else { return }
                popover.contentViewController = makePanelController(shortcutStatus: shortcutStatus)
                requestInputFocus()
            }, onClose: { [weak self] in self?.hidePopover() })
            return NSHostingController(rootView: view)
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

struct StorageUnavailableView: View {
    let retry: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("无法打开本地任务清单", systemImage: "exclamationmark.triangle")
                .font(.headline)
            Text("暂时无法读取或保存任务。请重试，或重新启动 Todo。")
            Button("重试", action: retry)
                .accessibilityLabel("重新打开本地任务清单")
                .keyboardShortcut(.defaultAction)
        }
        .padding()
        .frame(width: TaskTheme.panelWidth, alignment: .leading)
        .onExitCommand(perform: onClose)
    }
}
