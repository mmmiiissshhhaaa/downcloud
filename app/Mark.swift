import AppKit

/// The DownCloud mark (a USB stick with a download arrow) on a 100x100 grid,
/// y pointing down. Shared by the menu bar icon and the app icon.
func markPath() -> NSBezierPath {
    let path = NSBezierPath()
    func line(_ points: [(CGFloat, CGFloat)]) {
        path.move(to: NSPoint(x: points[0].0, y: points[0].1))
        for p in points.dropFirst() { path.line(to: NSPoint(x: p.0, y: p.1)) }
    }
    line([(37, 33), (37, 13), (63, 13), (63, 33)])  // connector
    path.appendRoundedRect(NSRect(x: 26, y: 33, width: 48, height: 55), xRadius: 8, yRadius: 8)
    line([(50, 47), (50, 74)])                      // arrow shaft
    line([(39, 63), (50, 74), (61, 63)])            // arrow head
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    return path
}

/// SoundCloud orange, #FF5500.
let brandOrange = NSColor(srgbRed: 1, green: 0x55 / 255, blue: 0, alpha: 1)

/// Monochrome version that macOS recolours to match the other menu bar icons.
func menuBarIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
        let scale = NSAffineTransform()
        // The mark leaves a margin in its grid, so draw it slightly oversized.
        scale.translateX(by: -1.8, yBy: -1.8)
        scale.scale(by: rect.width * 1.2 / 100)
        scale.concat()
        let path = markPath()
        path.lineWidth = 7.5
        NSColor.black.setStroke()
        path.stroke()
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "DownCloud"
    return image
}
