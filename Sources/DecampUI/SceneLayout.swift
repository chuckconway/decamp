import CoreGraphics
import DecampKit

/// Where everything in the panel's picture of the desk goes.
struct SceneLayout {
    struct Monitor {
        let display: Display
        let screen: CGRect
        let caption: CGRect
        /// The app icons under the monitor.
        let tray: CGRect
        let iconsPerRow: Int

        /// Where a window appears on the small screen.
        func miniature(of window: CGRect) -> CGRect {
            let real = display.frame, scale = screen.width / real.width
            let shown = window.intersection(real)
            return CGRect(
                x: screen.minX + (shown.minX - real.minX) * scale, y: screen.minY + (shown.minY - real.minY) * scale,
                width: max(shown.width * scale, 6), height: max(shown.height * scale, 6))
        }

        /// The position in the tray of the icon at `point`, given how many icons there are.
        func iconIndex(at point: CGPoint, count: Int) -> Int? {
            guard tray.contains(point) else { return nil }
            let row = Int((point.y - tray.minY) / SceneLayout.iconCell)
            let inRow = min(count - row * iconsPerRow, iconsPerRow)  // rows are centred
            let x = point.x - (tray.midX - CGFloat(inRow) * SceneLayout.iconCell / 2)
            guard inRow > 0, x >= 0, x < CGFloat(inRow) * SceneLayout.iconCell else { return nil }
            return row * iconsPerRow + Int(x / SceneLayout.iconCell)
        }

        /// Dropping anywhere on the monitor, its name or its icons counts.
        var dropArea: CGRect { screen.union(caption).union(tray).insetBy(dx: -7, dy: -8) }
    }

    static let iconCell: CGFloat = 36
    private static let captionHeight: CGFloat = 40
    private static let standHeight: CGFloat = 24

    private(set) var monitors: [Monitor] = []
    /// The desk surface under each row of monitors.
    private(set) var desks: [CGRect] = []
    let bounds: CGRect

    init(displays: [Display], iconCounts: [CGDirectDisplayID: Int]) {
        let rows = Display.rows(displays.map(\.frame)).map { $0.map { displays[$0] } }
        let columns = rows.map(\.count).max() ?? 1
        let cell = columns <= 2 ? CGSize(width: 196, height: 110) : CGSize(width: 144, height: 81)
        let gap: CGFloat = columns <= 2 ? 28 : 16
        let width = max(468, CGFloat(columns) * (cell.width + gap) - gap + 48)
        let perRow = Int(cell.width / Self.iconCell)

        var y: CGFloat = 0
        for row in rows {
            let deskTop = y + 14 + cell.height + Self.standHeight
            let iconRows = row.map { ((iconCounts[$0.id] ?? 0) + perRow - 1) / perRow }.max() ?? 0
            let trayHeight = CGFloat(max(iconRows, 1)) * Self.iconCell
            var x = (width - CGFloat(row.count) * (cell.width + gap) + gap) / 2
            for display in row {
                // Fit the monitor's real shape in the cell, standing on the desk.
                let scale = min(cell.width / display.frame.width, cell.height / display.frame.height)
                let size = CGSize(width: display.frame.width * scale, height: display.frame.height * scale)
                let captionTop = deskTop + 8
                monitors.append(Monitor(
                    display: display,
                    screen: CGRect(
                        x: x + (cell.width - size.width) / 2, y: deskTop - Self.standHeight - size.height,
                        width: size.width, height: size.height),
                    caption: CGRect(x: x, y: captionTop, width: cell.width, height: Self.captionHeight),
                    tray: CGRect(
                        x: x, y: captionTop + Self.captionHeight + 4, width: cell.width, height: trayHeight),
                    iconsPerRow: perRow
                ))
                x += cell.width + gap
            }
            let bottom = deskTop + 8 + Self.captionHeight + 4 + trayHeight + 14
            desks.append(CGRect(x: 0, y: deskTop, width: width, height: bottom - deskTop))
            y = bottom
        }
        bounds = CGRect(x: 0, y: 0, width: width, height: y)
    }
}
