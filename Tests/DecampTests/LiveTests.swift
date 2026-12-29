import AppKit
import Testing
@testable import DecampKit

/// Moves real windows, so these run only when asked for: DECAMP_LIVE_TESTS=1 swift test
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["DECAMP_LIVE_TESTS"] != nil))
@MainActor
struct LiveTests {
    private let displays = Display.connected()

    @Test func movingOneAppLeavesTheOtherAndPutBackRestoresIt() async throws {
        try requireSetup()
        let (one, two) = (try TestApp(), try TestApp())
        defer { one.quit(); two.quit() }
        let before = try await one.windows(displays, count: 3)
        let otherBefore = try await two.windows(displays, count: 3)

        let result = WindowMover.move(from: displays[0], to: displays[1], displays: displays, apps: [one.app])
        #expect(result.moved.count == 3)
        #expect(result.failed.isEmpty)
        #expect(one.windows(displays).allSatisfy { $0.displayID == displays[1].id })
        #expect(two.windows(displays).map(\.frame) == otherBefore.map(\.frame))

        #expect(WindowMover.putBack(result.moved, displays: displays).failed.isEmpty)
        #expect(Set(one.windows(displays).map(\.frame.debugDescription)) == Set(before.map(\.frame.debugDescription)))
    }

    /// A full-screen window hides the app's other windows, which used to leave them behind.
    @Test(.disabled(if: ProcessInfo.processInfo.environment["DECAMP_SKIP_FULL_SCREEN"] == "1",
                    "macOS never finishes the full-screen animation on this machine"))
    func windowsBehindAFullScreenOneMoveToo() async throws {
        try requireSetup()
        let app = try TestApp("--full-screen")
        defer { app.quit() }
        _ = try await app.windows(displays, count: 2)  // the full-screen and minimized ones
        try await Task.sleep(for: .seconds(1))

        let result = WindowMover.move(from: displays[0], to: displays[1], displays: displays, apps: [app.app])
        #expect(result.moved.count == 4)
        #expect(result.failed.isEmpty)
        try await Task.sleep(for: .seconds(1.5))
        #expect(WindowMover.putBack(result.moved, displays: displays).moved.count == 4)
    }

    private func requireSetup() throws {
        try #require(AXIsProcessTrusted(), "Give your terminal Accessibility access")
        try #require(displays.count > 1, "Connect a second monitor")
    }
}

private struct TestApp {
    let process = Process()
    var app: TargetApp { TargetApp(pid: process.processIdentifier, name: "TestWindows", isAccessory: false) }

    init(_ arguments: String...) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../..").standardized
        process.executableURL = root.appending(path: ".build/debug/TestWindows")
        process.arguments = arguments
        try process.run()
    }

    func quit() { process.terminate() }

    func windows(_ displays: [Display]) -> [WindowInfo] { WindowMover.windows(displays: displays, apps: [app]) }

    /// Waits for the app to have exactly `count` windows showing.
    func windows(_ displays: [Display], count: Int) async throws -> [WindowInfo] {
        for _ in 0..<80 {
            let found = windows(displays)
            if found.count == count { return found }
            try await Task.sleep(for: .milliseconds(100))
        }
        Issue.record("Expected \(count) test windows, found \(windows(displays).count)")
        return []
    }
}
