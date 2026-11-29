import AppKit

enum TaskBeanIconRenderer {
    static func makeTemplateImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            let bean = NSBezierPath()
            bean.move(to: NSPoint(x: 2, y: 8))
            bean.curve(to: NSPoint(x: 10, y: 15), controlPoint1: NSPoint(x: 2, y: 12),
                       controlPoint2: NSPoint(x: 5, y: 16))
            bean.curve(to: NSPoint(x: 18, y: 12), controlPoint1: NSPoint(x: 14, y: 13),
                       controlPoint2: NSPoint(x: 17, y: 17))
            bean.curve(to: NSPoint(x: 11, y: 2), controlPoint1: NSPoint(x: 20, y: 7),
                       controlPoint2: NSPoint(x: 15, y: 2))
            bean.curve(to: NSPoint(x: 2, y: 8), controlPoint1: NSPoint(x: 6, y: 1),
                       controlPoint2: NSPoint(x: 2, y: 3))
            bean.close()
            bean.windingRule = .evenOdd
            for x in [6, 12] {
                bean.appendOval(in: NSRect(x: x, y: 7, width: 2, height: 3))
            }
            NSColor.black.setFill()
            bean.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
