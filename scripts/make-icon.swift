// Draws the app icon into an .iconset folder: swift scripts/make-icon.swift <folder>
import AppKit

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255, alpha: 1)
}

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

/// Drawn on a 1024-point canvas with the origin at the top left.
func draw() {
    let tile = rounded(100, 100, 824, 824, 185)
    NSGradient(starting: color(0x1d4d55), ending: color(0x12343a))!.draw(in: tile, angle: 90)
    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    color(0x0c272c).setFill()
    NSRect(x: 100, y: 652, width: 824, height: 272).fill()
    NSGraphicsContext.restoreGraphicsState()

    for (x, isFull) in [(CGFloat(172), false), (CGFloat(532), true)] {
        color(0x7d9698).setFill()
        NSRect(x: x + 130, y: 590, width: 60, height: 50).fill()
        color(0xb9cbca).setFill()
        rounded(x + 80, 632, 160, 22, 9).fill()
        color(0xf3f7f4).setFill()
        rounded(x, 344, 320, 254, 40).fill()
        color(isFull ? 0xff7d5c : 0x12343a).setFill()
        rounded(x + 26, 370, 268, 202, 20).fill()
    }
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context
        let factor = CGFloat(pixels) / 1024
        context.cgContext.translateBy(x: 0, y: CGFloat(pixels))
        context.cgContext.scaleBy(x: factor, y: -factor)
        draw()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
