import AppKit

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
