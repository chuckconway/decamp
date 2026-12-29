import ApplicationServices
import Testing
@testable import DecampKit
@testable import DecampUI

/// Mail behind Notes on the left monitor, and nothing on the right one.
@MainActor
struct DragTests {
    private let model: DecampModel
    private let mail = TargetApp(pid: 900_001, name: "Mail", isAccessory: false)
    private let notes = TargetApp(pid: 900_002, name: "Notes", isAccessory: false)
    private var left: SceneLayout.Monitor { model.layout.monitors[0] }
    private var right: SceneLayout.Monitor { model.layout.monitors[1] }

    init() {
        let frames = [CGRect(x: -1920, y: 0, width: 1920, height: 1080), CGRect(x: 0, y: 0, width: 1920, height: 1080)]
        let displays = zip(["Left", "Right"], frames).enumerated().map {
            Display(id: UInt32($0.offset), name: $0.element.0, frame: $0.element.1, visibleFrame: $0.element.1)
        }
        let windows = [(mail, CGRect(x: -1900, y: 20, width: 1000, height: 800)),
                       (notes, CGRect(x: -1400, y: 300, width: 1000, height: 700))].map { app, frame in
            WindowInfo(id: WindowID(element: AXUIElementCreateApplication(app.pid)), app: app, frame: frame,
                       displayID: 0, isMinimized: false)
        }
        model = DecampModel(sample: displays, windows: windows)
    }

    @Test func anIconCarriesItsAppToTheMonitorUnderThePointer() {
        let icon = CGPoint(x: left.tray.midX - 10, y: left.tray.minY + 10)  // Mail, the first of two
        model.dragged(from: icon, to: CGPoint(x: right.screen.midX, y: right.screen.midY))
        #expect(model.drag?.cargo.app == mail)
        #expect(model.drag?.target?.name == "Right")
    }

    @Test func overlappingWindowsPickUpTheFrontOne() {
        let overlap = left.miniature(of: CGRect(x: -1400, y: 300, width: 500, height: 520))
        model.dragged(from: CGPoint(x: overlap.midX, y: overlap.midY), to: right.tray.origin)
        #expect(model.drag?.cargo.app == notes)
        #expect(model.drag?.target?.name == "Right")
    }

    @Test func droppingAnywhereElseMovesNothing() {
        let icon = CGPoint(x: left.tray.midX - 10, y: left.tray.minY + 10)
        for end in [CGPoint(x: left.screen.midX, y: left.screen.midY), CGPoint(x: 1, y: 1)] {
            model.dragged(from: icon, to: end)
            #expect(model.drag != nil)
            #expect(model.drag?.target == nil)
            model.dropped()
            #expect(model.drag == nil)
            #expect(!model.isMoving)
        }
    }

    @Test func aDragThatStartsOnNothingDoesNothing() {
        model.dragged(from: CGPoint(x: right.screen.midX, y: right.screen.midY), to: left.screen.origin)
        #expect(model.drag == nil)
    }
}
