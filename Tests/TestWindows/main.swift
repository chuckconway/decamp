import AppKit

// Opens a normal, a maximized and a minimized window on the leftmost display, and a full-screen one
// if asked to. Quits by itself after a while, in case a test doesn't get to stop it.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let area = NSScreen.screens.min { $0.frame.minX < $1.frame.minX }!.visibleFrame

@MainActor func open(_ rect: NSRect) -> NSWindow {
    let window = NSWindow(
        contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered,
        defer: false)
    window.isReleasedWhenClosed = false
    window.setFrame(rect, display: true)
    window.orderFront(nil)
    return window
}

let normal = open(NSRect(x: area.minX + 200, y: area.minY + 200, width: 600, height: 400))
let maximized = open(area)
let minimized = open(NSRect(x: area.minX + 100, y: area.minY + 100, width: 500, height: 300))
minimized.miniaturize(nil)
if CommandLine.arguments.contains("--full-screen") {
    let full = open(NSRect(x: area.minX + 300, y: area.minY + 300, width: 700, height: 500))
    full.collectionBehavior = .fullScreenPrimary
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { full.toggleFullScreen(nil) }
}
DispatchQueue.main.asyncAfter(deadline: .now() + 30) { exit(0) }
app.run()
