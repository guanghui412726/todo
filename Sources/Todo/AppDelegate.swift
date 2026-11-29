import AppKit
import SwiftUI

extension Notification.Name {
    static let focusTaskInput = Notification.Name("Todo.focusTaskInput")
    static let clearTaskInputFocus = Notification.Name("Todo.clearTaskInputFocus")
}

@MainActor
final class TodoAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var presentation = PopoverPresentationState()
    private let shortcut = GlobalShortcutService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        if let button = item.button {
            button.image = TaskBeanIconRenderer.makeTemplateImage()
            button.setAccessibilityLabel("Todo")
            button.target = self
            button.action = #selector(togglePopover)
        }

        popover.behavior = .transient
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: TaskPanelView())

        shortcut.start { [weak self] in self?.showPopover() }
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

    private func requestInputFocus() {
        popover.contentViewController?.view.window?.makeKey()
        NotificationCenter.default.post(name: .focusTaskInput, object: self)
    }
}
