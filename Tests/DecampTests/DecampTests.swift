import CoreGraphics
import Testing
@testable import DecampKit
@testable import DecampUI

private let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
private let right = CGRect(x: 0, y: 0, width: 1920, height: 1080)
private let small = CGRect(x: 1920, y: 100, width: 1280, height: 720)

@Test func windowBelongsToTheDisplayHoldingMostOfIt() {
    #expect(Placement.displayIndex(of: CGRect(x: -300, y: 10, width: 1000, height: 500), in: [left, right]) == 1)
    #expect(Placement.displayIndex(of: CGRect(x: -800, y: 10, width: 1000, height: 500), in: [left, right]) == 0)
    #expect(Placement.displayIndex(of: CGRect(x: 9000, y: 9000, width: 10, height: 10), in: [left, right]) == nil)
}

@Test func sameSizeDisplaysKeepTheExactLayout() {
    let window = CGRect(x: -1420, y: 161, width: 920, height: 733)
    #expect(Placement.map(window, from: left, to: right) == window.offsetBy(dx: 1920, dy: 0))
}

@Test func filledWindowFillsTheDestination() {
    #expect(Placement.map(left, from: left, to: small) == small)
    #expect(Placement.map(small, from: small, to: left) == left)
}

@Test func windowStaysAgainstItsEdgeAndInsideASmallerDisplay() {
    let bottomRight = CGRect(x: 1120, y: 480, width: 800, height: 600)
    #expect(Placement.map(bottomRight, from: right, to: small) == CGRect(x: 2400, y: 220, width: 800, height: 600))
    let tooBig = CGRect(x: 100, y: 100, width: 1700, height: 900)
    #expect(small.contains(Placement.map(tooBig, from: right, to: small)))
}

@Test func windowHangingOffTheSourceLandsFullyOnTheDestination() {
    let hanging = CGRect(x: -2100, y: 900, width: 600, height: 400)
    #expect(right.contains(Placement.map(hanging, from: left, to: right)))
}

@Test func displaysAreNamedByPosition() {
    #expect(Display.positionNames([left, right]) == ["Left", "Right"])
    #expect(Display.positionNames([right, right.offsetBy(dx: 0, dy: -1080)]) == ["Bottom", "Top"])
    #expect(Display.positionNames([left, small, right]) == ["Left", "Right", "Middle"])
    #expect(Display.positionNames([left, right, right.offsetBy(dx: 0, dy: 1080)]) == ["Display 1", "Display 2", "Display 3"])
}

@Test func displaysAreGroupedIntoRows() {
    let above = right.offsetBy(dx: -400, dy: -1080)
    #expect(Display.rows([right, left, above]) == [[2], [1, 0]])
}

@Test @MainActor func everyAppIconFitsInsideThePanel() {
    let displays = [left, right, small].enumerated().map {
        Display(id: UInt32($0.offset), name: "\($0.offset)", frame: $0.element, visibleFrame: $0.element)
    }
    let layout = SceneLayout(displays: displays, iconCounts: [0: 11, 1: 1, 2: 0])
    for monitor in layout.monitors {
        #expect(layout.bounds.contains(monitor.screen))
        #expect(layout.bounds.contains(monitor.tray))
    }
    let crowded = layout.monitors[0]
    let rows = (11 + crowded.iconsPerRow - 1) / crowded.iconsPerRow
    #expect(crowded.tray.height >= CGFloat(rows) * SceneLayout.iconCell)
}

@Test func overlaysAndHelpersAreNotWindows() {
    func real(_ subrole: String, _ close: Bool, _ w: CGFloat, _ h: CGFloat, accessory: Bool = false) -> Bool {
        WindowMover.isRealWindow(
            subrole: subrole, hasCloseButton: close, size: CGSize(width: w, height: h), isAccessory: accessory)
    }
    #expect(real("AXStandardWindow", true, 920, 733))
    #expect(real("AXDialog", true, 1920, 1080))  // a minimized window
    #expect(real("AXDialog", false, 260, 200))  // an alert
    #expect(!real("AXDialog", false, 1920, 30, accessory: true))  // the menu bar
    #expect(!real("AXDialog", false, 120, 72, accessory: true))  // a floating pill
    #expect(!real("AXDialog", false, 64, 64))
    #expect(!real("AXUnknown", false, 800, 600))
}

@Test @MainActor func pointsInTheTrayFindTheirIcon() throws {
    let displays = [Display(id: 0, name: "Left", frame: left, visibleFrame: left),
                    Display(id: 1, name: "Right", frame: right, visibleFrame: right)]
    let monitor = try #require(SceneLayout(displays: displays, iconCounts: [0: 7]).monitors.first)
    let cell = SceneLayout.iconCell, middle = monitor.tray.midX, y = monitor.tray.minY
    #expect(monitor.iconsPerRow == 5)
    #expect(monitor.iconIndex(at: CGPoint(x: middle, y: y + 5), count: 7) == 2)
    #expect(monitor.iconIndex(at: CGPoint(x: middle + 5, y: y + cell + 5), count: 7) == 6)
    #expect(monitor.iconIndex(at: CGPoint(x: middle + cell * 1.5, y: y + cell + 5), count: 7) == nil)
}
