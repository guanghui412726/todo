import AppKit

// Compile alongside TaskBeanIconRenderer.swift (see build-dmg.sh).
@main
struct GenerateIcons {
    static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    static func canvas(_ size: Int) throws -> CGContext {
        guard let context = CGContext(data: nil, width: size, height: size,
                                      bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return context
    }

    static func masterImage() throws -> CGImage {
        let master = try canvas(1024)
        let tile = CGRect(x: 64, y: 64, width: 896, height: 896)
        master.setFillColor(CGColor(srgbRed: 0.29, green: 0.43, blue: 0.32, alpha: 1))
        master.addPath(CGPath(roundedRect: tile, cornerWidth: 200, cornerHeight: 200, transform: nil))
        master.fillPath()

        let face = try canvas(1024)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: face, flipped: false)
        // Map each point of the menu glyph to 38 master pixels; keep its 20:18 aspect ratio.
        let glyph = TaskBeanIconRenderer.makeTemplateImage()
        glyph.isTemplate = false
        glyph.cacheMode = .never
        glyph.draw(in: CGRect(x: 132, y: 170, width: 760, height: 684))
        NSGraphicsContext.restoreGraphicsState()
        face.setBlendMode(.sourceIn)
        face.setFillColor(CGColor(srgbRed: 1, green: 0.98, blue: 0.91, alpha: 1))
        let bounds = CGRect(x: 0, y: 0, width: 1024, height: 1024)
        face.fill(bounds)
        guard let bean = face.makeImage() else { throw CocoaError(.fileWriteUnknown) }
        master.draw(bean, in: bounds)
        guard let image = master.makeImage() else { throw CocoaError(.fileWriteUnknown) }
        return image
    }

    static func main() throws {
        let destination = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        let master = try masterImage()
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let pixels = points * scale
                let context = try canvas(pixels)
                context.interpolationQuality = .high
                context.draw(master, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
                guard let image = context.makeImage(),
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                let suffix = scale == 2 ? "@2x" : ""
                let filename = "icon_\(points)x\(points)\(suffix).png"
                try png.write(to: destination.appendingPathComponent(filename), options: .atomic)
            }
        }
    }
}
