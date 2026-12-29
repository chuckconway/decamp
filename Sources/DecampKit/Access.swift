/// Which apps macOS lets Decamp see and move. Since macOS 27.3 that can be only some of them, and
/// AXIsProcessTrusted answers yes even then, so this goes by which apps refused.
public enum Access: Equatable, Sendable {
    case none
    case some(refused: [TargetApp])
    case all

    public init(isTrusted: Bool, apps: [TargetApp], refused: [TargetApp]) {
        // Menu bar and background apps rarely have windows, so they don't count either way.
        let regular = apps.filter { !$0.isAccessory }
        let refused = refused.filter { !$0.isAccessory }
        if !isTrusted || (!refused.isEmpty && refused.count == regular.count) {
            self = .none
        } else {
            self = refused.isEmpty ? .all : .some(refused: refused)
        }
    }
}
