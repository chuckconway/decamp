import ApplicationServices
import SwiftUI
import Testing
@testable import DecampKit
@testable import DecampUI

/// The monitors and icons must hold still while the text above them changes.
@MainActor
struct PanelTests {
    private let displays: [Display]
    private let apps = ["Mail", "Visual Studio Code", "An App With A Really Very Long Name That Never Seems To End"]
        .enumerated().map { TargetApp(pid: Int32(900_001 + $0.offset), name: $0.element, isAccessory: false) }

    init() {
        displays = [-1920, 0].enumerated().map { index, x in
            let frame = CGRect(x: x, y: 0, width: 1920, height: 1080)
            return Display(id: UInt32(index), name: ["Left", "Right"][index], frame: frame, visibleFrame: frame)
        }
    }

    private func model(canPutBack: Bool = false) -> DecampModel {
        let windows = apps.map { app in
            WindowInfo(id: WindowID(element: AXUIElementCreateApplication(app.pid)), app: app,
                       frame: CGRect(x: -1900, y: 20, width: 1000, height: 800), displayID: 0, isMinimized: false)
        }
        let model = DecampModel(sample: displays, windows: windows)
        if canPutBack { model.history = [[]] }
        return model
    }

    private func height(_ model: DecampModel) -> CGFloat {
        NSHostingView(rootView: DecampPanel(model: model)).fittingSize.height
    }

    @Test(arguments: [false, true]) func pointingAtOrDraggingAnAppMovesNothing(canPutBack: Bool) {
        let resting = height(model(canPutBack: canPutBack))
        for cargo in [.init(source: displays[0])] + apps.map({ DecampModel.Cargo(source: displays[0], app: $0) }) {
            let hovering = model(canPutBack: canPutBack)
            hovering.hovered = cargo
            #expect(height(hovering) == resting, "pointing at \(cargo.app?.name ?? "a monitor")")
        }
        let dragging = model(canPutBack: canPutBack)
        let tray = dragging.layout.monitors[0].tray
        dragging.dragged(from: CGPoint(x: tray.midX, y: tray.minY + 10), to: CGPoint(x: 1, y: 1))
        #expect(dragging.drag != nil)
        #expect(height(dragging) == resting, "dragging")
    }

    @Test func puttingBackBecomingPossibleMovesNothing() {
        #expect(height(model(canPutBack: true)) == height(model()))
    }
}
