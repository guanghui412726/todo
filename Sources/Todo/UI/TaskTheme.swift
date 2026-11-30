import AppKit
import SwiftUI

enum TaskTheme {
    static let panelWidth: CGFloat = 380
    static let panelMaxHeight: CGFloat = 600
    static let listHeight: CGFloat = 300
    static let rowHeight: CGFloat = 56
    static let panelCornerRadius: CGFloat = 18
    static let composerCornerRadius: CGFloat = 14
    static let inputCornerRadius: CGFloat = 10
    static let primaryFont = Font.system(size: 13)
    static let secondaryFont = Font.system(size: 11, weight: .medium)

    static let panelBackground = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua, .darkAqua, .aqua]) {
        case .accessibilityHighContrastDarkAqua:
            NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
        case .accessibilityHighContrastAqua:
            NSColor.white
        case .darkAqua:
            NSColor(srgbRed: 0.115, green: 0.12, blue: 0.13, alpha: 1)
        default:
            NSColor(srgbRed: 0.985, green: 0.98, blue: 0.965, alpha: 1)
        }
    })

    static let composerBackground = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua, .darkAqua, .aqua]) {
        case .accessibilityHighContrastDarkAqua:
            NSColor(srgbRed: 0.16, green: 0.17, blue: 0.18, alpha: 1)
        case .accessibilityHighContrastAqua:
            NSColor.white
        case .darkAqua:
            NSColor(srgbRed: 0.17, green: 0.18, blue: 0.19, alpha: 1)
        default:
            NSColor.white
        }
    })

    static let softBorder = Color.primary.opacity(0.08)
    static let completedGreen = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua, .darkAqua, .aqua]) {
        case .accessibilityHighContrastDarkAqua:
            NSColor(srgbRed: 0.72, green: 0.95, blue: 0.77, alpha: 1)
        case .accessibilityHighContrastAqua:
            NSColor(srgbRed: 0.11, green: 0.36, blue: 0.18, alpha: 1)
        case .darkAqua:
            NSColor(srgbRed: 0.58, green: 0.82, blue: 0.64, alpha: 1)
        default:
            NSColor(srgbRed: 0.14, green: 0.40, blue: 0.22, alpha: 1)
        }
    })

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
