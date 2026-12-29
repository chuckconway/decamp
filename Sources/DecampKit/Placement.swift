import CoreGraphics

/// Pure geometry. All rects are in global top-left coordinates, as Accessibility uses.
public enum Placement {
    /// The index of the display holding the largest part of the window, or nil if it touches none.
    public static func displayIndex(of window: CGRect, in displays: [CGRect]) -> Int? {
        let areas = displays.map { display -> CGFloat in
            let overlap = display.intersection(window)
            return overlap.isNull ? 0 : overlap.width * overlap.height
        }
        guard let largest = areas.max(), largest > 0 else { return nil }
        return areas.firstIndex(of: largest)
    }

    /// Where a window lands on the destination. A window that filled the source fills the destination;
    /// any other keeps its size, shrunk only if it wouldn't fit. Its share of the free space on each
    /// side is kept, so a window against an edge stays against that edge.
    public static func map(_ window: CGRect, from source: CGRect, to destination: CGRect) -> CGRect {
        let x = mapAxis(window.minX, window.width, source.minX, source.width, destination.minX, destination.width)
        let y = mapAxis(window.minY, window.height, source.minY, source.height, destination.minY, destination.height)
        return CGRect(x: x.origin, y: y.origin, width: x.length, height: y.length)
    }

    private static func mapAxis(
        _ origin: CGFloat, _ length: CGFloat,
        _ sourceOrigin: CGFloat, _ sourceLength: CGFloat,
        _ destinationOrigin: CGFloat, _ destinationLength: CGFloat
    ) -> (origin: CGFloat, length: CGFloat) {
        let free = sourceLength - length
        guard free > 2 else { return (destinationOrigin, destinationLength) }
        let newLength = min(length, destinationLength)
        let share = min(max((origin - sourceOrigin) / free, 0), 1)
        return ((destinationOrigin + share * (destinationLength - newLength)).rounded(), newLength)
    }
}
