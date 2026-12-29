import AppKit

public struct Display: Sendable, Equatable {
    public let id: CGDirectDisplayID
    /// Where it sits, such as "Left".
    public let name: String
    /// Global top-left coordinates.
    public let frame: CGRect
    /// `frame` without the menu bar and Dock.
    public let visibleFrame: CGRect

    public init(id: CGDirectDisplayID, name: String, frame: CGRect, visibleFrame: CGRect) {
        self.id = id
        self.name = name
        self.frame = frame
        self.visibleFrame = visibleFrame
    }

    /// Every display the Mac is driving, left to right.
    @MainActor
    public static func connected() -> [Display] {
        // screens[0] is the display with the menu bar; its top-left is the global origin.
        guard let primary = NSScreen.screens.first else { return [] }
        let top = primary.frame.maxY
        func flipped(_ r: CGRect) -> CGRect {
            CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
        }
        let screens = NSScreen.screens.sorted { ($0.frame.minX, -$0.frame.maxY) < ($1.frame.minX, -$1.frame.maxY) }
        let positions = positionNames(screens.map { flipped($0.frame) })
        return zip(screens, positions).compactMap { screen, position in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            else { return nil }
            return Display(
                id: id,
                name: position,
                frame: flipped(screen.frame),
                visibleFrame: flipped(screen.visibleFrame)
            )
        }
    }

    /// Groups displays that sit side by side, top row first. Each row runs left to right.
    public static func rows(_ frames: [CGRect]) -> [[Int]] {
        var rows: [[Int]] = []
        for i in frames.indices.sorted(by: { frames[$0].midY < frames[$1].midY }) {
            // Side by side means the middle of one is level with some part of the other.
            if let last = rows.last?.first, frames[i].midY < frames[last].maxY,
               !rows[rows.count - 1].contains(where: {
                   min(frames[$0].maxX, frames[i].maxX) - max(frames[$0].minX, frames[i].minX) > 1
               }) {
                rows[rows.count - 1].append(i)
            } else {
                rows.append([i])
            }
        }
        return rows.map { $0.sorted { frames[$0].minX < frames[$1].minX } }
    }

    /// Names displays by where they sit, because identical monitors report identical names.
    static func positionNames(_ frames: [CGRect]) -> [String] {
        let rows = rows(frames)
        let names: [String]
        switch (rows.count, frames.count) {
        case (1, 2): names = ["Left", "Right"]
        case (1, 3): names = ["Left", "Middle", "Right"]
        case (2, 2): names = ["Top", "Bottom"]
        default: names = frames.indices.map { "Display \($0 + 1)" }
        }
        var result = names
        for (position, index) in rows.joined().enumerated() { result[index] = names[position] }
        return result
    }
}
