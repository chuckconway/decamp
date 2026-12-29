import AppKit
import ApplicationServices
import os

/// Identifies a window for as long as it's open, wherever it moves.
public struct WindowID: Hashable, @unchecked Sendable {
    let element: AXUIElement
}

public struct WindowInfo: Identifiable, Sendable {
    public let id: WindowID
    public let app: TargetApp
    public let frame: CGRect
    public let displayID: CGDirectDisplayID
    public let isMinimized: Bool

    public init(id: WindowID, app: TargetApp, frame: CGRect, displayID: CGDirectDisplayID, isMinimized: Bool) {
        self.id = id
        self.app = app
        self.frame = frame
        self.displayID = displayID
        self.isMinimized = isMinimized
    }
}

/// A window that moved, and where it was before.
public struct MovedWindow: Sendable {
    public let id: WindowID
    public let app: TargetApp
    let originalFrame: CGRect
    let originalDisplayID: CGDirectDisplayID
}

public struct MoveResult: Sendable {
    public var moved: [MovedWindow] = []
    /// Names of apps with a window that wouldn't move, one entry per window.
    public var failed: [String] = []
}

public struct TargetApp: Sendable, Hashable {
    public let pid: pid_t
    public let name: String
    /// Menu bar and background apps: only their real windows are moved, not overlays.
    public let isAccessory: Bool

    public init(pid: pid_t, name: String, isAccessory: Bool) {
        self.pid = pid
        self.name = name
        self.isAccessory = isAccessory
    }

    @MainActor
    public static func running() -> [TargetApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy != .prohibited, !app.isTerminated,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
            return TargetApp(
                pid: app.processIdentifier,
                name: app.localizedName ?? "Unknown app",
                isAccessory: app.activationPolicy == .accessory
            )
        }
    }
}

/// What the running apps answered when asked for their windows.
public struct Survey: Sendable {
    /// Every movable window Accessibility can see, back to front.
    public var windows: [WindowInfo]
    /// Apps macOS doesn't let us control.
    public var refused: [TargetApp]
}

public enum WindowMover {
    private static let fullScreen = "AXFullScreen"

    static func windows(displays: [Display], apps: [TargetApp]) -> [WindowInfo] {
        survey(displays: displays, apps: apps).windows
    }

    /// Asks every app for its windows. Blocks, like `move`.
    public static func survey(displays: [Display], apps: [TargetApp]) -> Survey {
        limitWaiting()
        let frames = displays.map(\.frame)
        // Ask every app at once, so the wait is for the slowest one and not for the sum of them all.
        let answers = OSAllocatedUnfairLock(initialState: [[WindowInfo]?](repeating: [], count: apps.count))
        DispatchQueue.concurrentPerform(iterations: apps.count) { i in
            let app = apps[i]
            var value: CFTypeRef?
            let error = AXUIElementCopyAttributeValue(
                AXUIElementCreateApplication(app.pid), kAXWindowsAttribute as CFString, &value)
            if error == .apiDisabled { return answers.withLock { $0[i] = nil } }
            let windows = (value as? [AXUIElement] ?? []).compactMap { window -> WindowInfo? in
                guard let frame = window.frame, isRealWindow(window, size: frame.size, of: app),
                      let index = Placement.displayIndex(of: frame, in: frames) else { return nil }
                return WindowInfo(
                    id: WindowID(element: window), app: app, frame: frame, displayID: displays[index].id,
                    isMinimized: window.value(kAXMinimizedAttribute) as? Bool == true
                )
            }
            answers.withLock { $0[i] = windows }
        }
        let answered = answers.withLock { $0 }
        let found = answered.compactMap { $0 }.flatMap { $0 }
        let order = frontToBack()
        func depth(_ window: WindowInfo) -> Int {
            order.firstIndex { $0.pid == window.app.pid && $0.frame == window.frame } ?? .max
        }
        return Survey(
            windows: found.map { ($0, depth($0)) }.sorted { $0.1 > $1.1 }.map(\.0),
            refused: zip(apps, answered).compactMap { $1 == nil ? $0 : nil })
    }

    /// Moves every window of `apps` that is mostly on `source` to `destination`. Blocks while apps
    /// respond, so call it off the main thread.
    public static func move(
        from source: Display, to destination: Display, displays: [Display], apps: [TargetApp]
    ) -> MoveResult {
        func onSource() -> [WindowInfo] {
            windows(displays: displays, apps: apps).filter { $0.displayID == source.id }
        }
        // Full-screen windows hide the desktop windows behind them from Accessibility, so take
        // them out of full screen before listing what to move.
        let wereFullScreen = leaveFullScreen(onSource().map(\.id.element))
        defer { enterFullScreen(wereFullScreen) }

        var result = MoveResult()
        for window in onSource() {
            let target = Placement.map(window.frame, from: source.visibleFrame, to: destination.visibleFrame)
            if place(window.id.element, of: window.app, at: target, on: destination, displays: displays) {
                result.moved.append(MovedWindow(
                    id: window.id, app: window.app, originalFrame: window.frame, originalDisplayID: source.id))
            } else {
                result.failed.append(window.app.name)
            }
        }
        return result
    }

    /// Returns windows to where they were. Ones closed since are ignored.
    public static func putBack(_ windows: [MovedWindow], displays: [Display]) -> MoveResult {
        limitWaiting()
        let open = windows.filter { $0.id.element.frame != nil }
        let wereFullScreen = leaveFullScreen(open.map(\.id.element))
        defer { enterFullScreen(wereFullScreen) }

        var result = MoveResult()
        for window in open {
            if let display = displays.first(where: { $0.id == window.originalDisplayID }),
               place(window.id.element, of: window.app, at: window.originalFrame, on: display, displays: displays) {
                result.moved.append(window)
            } else {
                result.failed.append(window.app.name)
            }
        }
        return result
    }

    /// Caps every Accessibility call from this process, so one hung app can't stall the rest.
    private static func limitWaiting() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1)
    }

    private static func frontToBack() -> [(pid: pid_t, frame: CGRect)] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return (pid, frame)
        }
    }

    /// Returns the windows that were full screen and no longer are.
    private static func leaveFullScreen(_ windows: [AXUIElement]) -> [AXUIElement] {
        let left = windows.filter { window in
            guard window.value(fullScreen) as? Bool == true else { return false }
            window.set(fullScreen, kCFBooleanFalse)
            return wait(upTo: 3) { window.value(fullScreen) as? Bool == false }
        }
        if !left.isEmpty { Thread.sleep(forTimeInterval: 1) }  // the attribute flips before the animation ends
        return left
    }

    private static func enterFullScreen(_ windows: [AXUIElement]) {
        for window in windows { window.set(fullScreen, kCFBooleanTrue) }
    }

    private static func isRealWindow(_ window: AXUIElement, size: CGSize, of app: TargetApp) -> Bool {
        window.value(kAXRoleAttribute) as? String == kAXWindowRole && isRealWindow(
            subrole: window.value(kAXSubroleAttribute) as? String,
            hasCloseButton: window.value(kAXCloseButtonAttribute) != nil, size: size, isAccessory: app.isAccessory)
    }

    /// Tells windows a person opened from the overlays, menu bar strips and helpers apps also list.
    static func isRealWindow(subrole: String?, hasCloseButton: Bool, size: CGSize, isAccessory: Bool) -> Bool {
        if subrole == kAXStandardWindowSubrole || hasCloseButton { return true }
        // An alert has no close button, but losing one on a hidden monitor can leave its app stuck.
        return !isAccessory && subrole == kAXDialogSubrole && size.width >= 150 && size.height >= 80
    }

    private static func place(
        _ window: AXUIElement, of app: TargetApp, at target: CGRect, on destination: Display, displays: [Display]
    ) -> Bool {
        guard let frame = window.frame else { return false }
        // With this on, some apps animate or ignore frame changes. Turn it off for the move.
        let enhancedUI = "AXEnhancedUserInterface"
        let element = AXUIElementCreateApplication(app.pid)
        let wasEnhanced = element.value(enhancedUI) as? Bool == true
        if wasEnhanced { element.set(enhancedUI, kCFBooleanFalse) }
        defer { if wasEnhanced { element.set(enhancedUI, kCFBooleanTrue) } }

        let frames = displays.map(\.frame)
        for _ in 0..<2 {
            window.setPosition(target.origin)
            if target.size != frame.size {
                window.setSize(target.size)
                window.setPosition(target.origin)  // a resize can shift the origin
            }
            let arrived = wait(upTo: 0.5) {
                window.frame.flatMap { Placement.displayIndex(of: $0, in: frames) }
                    .map { displays[$0].id == destination.id } ?? false
            }
            if arrived { return true }
        }
        return false
    }

    private static func wait(upTo seconds: TimeInterval, until condition: () -> Bool) -> Bool {
        let deadline = Date(timeIntervalSinceNow: seconds)
        while true {
            if condition() { return true }
            if Date() >= deadline { return false }
            Thread.sleep(forTimeInterval: 0.05)
        }
    }
}

private extension AXUIElement {
    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success ? value : nil
    }

    func set(_ attribute: String, _ value: CFTypeRef) {
        AXUIElementSetAttributeValue(self, attribute as CFString, value)
    }

    var frame: CGRect? {
        guard let position = value(kAXPositionAttribute), let size = value(kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &rect.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &rect.size) else { return nil }
        return rect
    }

    func setPosition(_ point: CGPoint) {
        var point = point
        if let value = AXValueCreate(.cgPoint, &point) { set(kAXPositionAttribute, value) }
    }

    func setSize(_ size: CGSize) {
        var size = size
        if let value = AXValueCreate(.cgSize, &size) { set(kAXSizeAttribute, value) }
    }
}
