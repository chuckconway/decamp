import AppKit

/// Two monitors, one empty and one full.
enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 14), flipped: true) { _ in
            NSColor.black.set()
            for (x, isFull) in [(1.0, false), (13.0, true)] {
                let screen = NSBezierPath(
                    roundedRect: NSRect(x: x, y: 2, width: 8, height: 7), xRadius: 1.5, yRadius: 1.5)
                screen.lineWidth = 1.5
                screen.stroke()
                if isFull { screen.fill() }
                NSRect(x: x + 2, y: 11.75, width: 4, height: 1.5).fill()
            }
            return true
        }
        image.isTemplate = true  // macOS colours it to suit the menu bar
        image.accessibilityDescription = "Decamp"
        return image
    }
}
