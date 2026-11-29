import AppKit
import SwiftUI

enum TaskTheme {
    static let panelWidth: CGFloat = 380
    static let panelMaxHeight: CGFloat = 600
    static let listHeight: CGFloat = 300
    static let rowHeight: CGFloat = 48
    static let primaryFont = Font.system(size: 13)
    static let secondaryFont = Font.system(size: 11)

    static let sage = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua, .darkAqua, .aqua]) {
        case .accessibilityHighContrastDarkAqua:
            NSColor(srgbRed: 0.74, green: 0.93, blue: 0.75, alpha: 1)
        case .accessibilityHighContrastAqua:
            NSColor(srgbRed: 0.14, green: 0.32, blue: 0.19, alpha: 1)
        case .darkAqua:
            NSColor(srgbRed: 0.58, green: 0.76, blue: 0.61, alpha: 1)
        default:
            NSColor(srgbRed: 0.29, green: 0.43, blue: 0.32, alpha: 1)
        }
    })
}
