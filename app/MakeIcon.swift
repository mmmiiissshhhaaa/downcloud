import AppKit

// Build-time tool: renders the app icon PNGs into the .iconset folder given.
@main struct MakeIcon {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            try render(size).write(to: folder.appendingPathComponent("icon_\(size)x\(size).png"))
            try render(size * 2).write(to: folder.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
        }
    }

    static func render(_ pixels: Int) throws -> Data {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context

        // Draw on Apple's 1024 icon grid with the origin at the top left.
        let cg = context.cgContext
        cg.translateBy(x: 0, y: CGFloat(pixels))
        cg.scaleBy(x: CGFloat(pixels) / 1024, y: -CGFloat(pixels) / 1024)

        brandOrange.setFill()
        NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                     xRadius: 186, yRadius: 186).fill()

        cg.translateBy(x: 192, y: 192)
        cg.scaleBy(x: 6.4, y: 6.4)
        let path = markPath()
        path.lineWidth = 6.5
        NSColor.white.setStroke()
        path.stroke()
        return bitmap.representation(using: .png, properties: [:])!
    }
}
