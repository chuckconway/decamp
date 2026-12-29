import AppKit
import ApplicationServices
import DecampKit
import Observation
import ServiceManagement
import SwiftUI

@MainActor @Observable
public final class DecampModel {
    /// What will move: everything on a monitor, or one app's windows on it.
    struct Cargo: Equatable {
        let source: Display
        var app: TargetApp?
    }

    public private(set) var displays: [Display] = []
    private(set) var windows: [WindowInfo] = []
    public private(set) var access = Access.all
    private(set) var isMoving = false
    private(set) var hasLoaded = false
    private(set) var opensAtLogin = false
    /// Chosen but waiting for a destination, when there are more than two monitors.
    private(set) var picked: Cargo?
    var hovered: Cargo?
    struct Drag {
        let cargo: Cargo
        var location: CGPoint
        var target: Display?
    }
    /// An app being dragged to another monitor.
    private(set) var drag: Drag?
    /// What the panel should point out: the app being dragged, pointed at or picked.
    var highlighted: Cargo? { drag?.cargo ?? hovered ?? picked }
    enum AccessChoice: CaseIterable { case everyApp, chosenApps }
    /// How much someone wants to allow, where macOS lets them choose. Kept while Decamp runs, so the
    /// steps are still there if the panel is opened again halfway.
    private(set) var accessChoice: AccessChoice?
    /// The panel stays open next to settings, so the steps can be read while following them.
    public var isSettingUp: Bool { openedSettings && access == .none }
    private var openedSettings = false
    /// Whether the permission screen also explains what allowing Decamp means.
    private(set) var explainsAccess = false
    private(set) var result: String?
    private(set) var problem: String?
    /// Moves that can still be put back, latest last.
    var history: [[MovedWindow]] = []
    @ObservationIgnored public var onResize: () -> Void = {}
    @ObservationIgnored var icon: (TargetApp) -> NSImage? = {
        NSRunningApplication(processIdentifier: $0.pid)?.icon
    }
    @ObservationIgnored public var onClose: () -> Void = {}

    public init() {}

    public init(sample displays: [Display], windows: [WindowInfo], access: Access = .all) {
        self.displays = displays
        self.windows = windows
        self.access = access
        hasLoaded = true
    }

    var layout: SceneLayout {
        SceneLayout(displays: displays, iconCounts: Dictionary(uniqueKeysWithValues: displays.map {
            ($0.id, apps(on: $0).count)
        }))
    }

    var canPutBack: Bool { !history.isEmpty && !isMoving }

    func windows(on display: Display) -> [WindowInfo] { windows.filter { $0.displayID == display.id } }

    func apps(on display: Display) -> [TargetApp] {
        Set(windows(on: display).map(\.app)).sorted {
            ($0.name.localizedLowercase, $0.pid) < ($1.name.localizedLowercase, $1.pid)
        }
    }

    var headline: String {
        if access == .none { return "Decamp needs your permission" }
        if displays.count < 2 { return "Only one monitor is connected" }
        if isMoving { return "Moving…" }
        if let app = drag?.cargo.app { return "Moving \(app.name)" }
        if let picked { return "Where should \(picked.app?.name ?? "they") go?" }
        return result ?? "What do you want to move?"
    }

    /// What the panel says while nothing is pointed at, picked or dragged.
    var restingDetail: String {
        if access == .none {
            return Self.choosesApps
                ? "How much do you want to allow? You can change it later."
                : "Turn it on in Accessibility settings to move windows."
        }
        if displays.count < 2 { return "Connect another one to move windows between them." }
        return problem ?? "Click a monitor to move everything, or click or drag one app."
    }

    /// Takes the resting detail's place while something is pointed at, picked or dragged.
    var passingDetail: String? {
        guard access != .none, displays.count > 1 else { return nil }
        if let drag { return drag.target.map { "Let go to move it to \($0.name)." } ?? "Drop it on another monitor." }
        if picked != nil { return "Click a monitor to send \(picked?.app == nil ? "everything" : "it") there." }
        if let hovered, !isMoving { return describe(hovered) }
        return nil
    }

    /// Since 27.3, macOS lists this permission as System & App Protection Override. Apps are added to
    /// it by hand, for every app or only chosen ones.
    static let choosesApps = if #available(macOS 27.3, *) { true } else { false }

    /// Says which apps' windows stay behind when macOS only lets Decamp control some apps.
    var accessNotice: String? {
        guard case .some(let refused) = access else { return nil }
        let names = refused.map(\.name).sorted()
        let rest = names.count - 2
        let listed = names.prefix(2) + (rest > 0 ? ["\(rest) other app\(rest == 1 ? "" : "s")"] : [])
        let list = listed.count == 1 ? listed[0] : "\(listed.dropLast().joined(separator: ", ")) and \(listed.last!)"
        return "Decamp isn’t allowed to move \(list)."
    }

    private func describe(_ cargo: Cargo) -> String {
        let what = cargo.app?.name ?? "everything on \(cargo.source.name)"
        guard displays.count == 2, let other = displays.first(where: { $0.id != cargo.source.id }) else {
            return "Move \(what)"
        }
        return "Move \(what) to \(other.name)"
    }

    // MARK: Actions

    /// Gets ready to be shown right away, with the windows seen last time. Follow with `refresh()`.
    public func open() {
        (picked, hovered, drag, result, problem) = (nil, nil, nil, nil, nil)
        opensAtLogin = SMAppService.mainApp.status == .enabled
        (explainsAccess, openedSettings) = (false, false)
        if !AXIsProcessTrusted() { access = .none }
        displays = Display.connected()
    }

    public func refresh() async {
        let isTrusted = AXIsProcessTrusted()
        let displays = Display.connected()
        let apps = isTrusted ? TargetApp.running() : []
        let survey = await Task.detached(priority: .userInitiated) {
            WindowMover.survey(displays: displays, apps: apps)
        }.value
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .snappy(duration: 0.5)) {
            self.displays = displays
            windows = survey.windows
            access = Access(isTrusted: isTrusted, apps: apps, refused: survey.refused)
            hasLoaded = true
        }
        onResize()
    }

    func click(_ display: Display) {
        if let picked {
            if picked.source.id == display.id { self.picked = nil } else { send(picked, to: display) }
        } else {
            choose(Cargo(source: display))
        }
    }

    func click(_ app: TargetApp, on display: Display) {
        let cargo = Cargo(source: display, app: app)
        if picked == cargo { picked = nil } else { choose(cargo) }
    }

    /// Follows a drag, in the scene's coordinates. One that didn't start on an app does nothing.
    func dragged(from start: CGPoint, to location: CGPoint) {
        guard !isMoving, displays.count > 1 else { return }
        let layout = layout
        if drag == nil, let cargo = app(at: start, in: layout) {
            (picked, hovered) = (nil, nil)
            drag = Drag(cargo: cargo, location: location)
        }
        drag?.location = location
        drag?.target = layout.monitors.first { $0.dropArea.contains(location) }?.display
        if drag?.target?.id == drag?.cargo.source.id { drag?.target = nil }
    }

    func dropped() {
        guard let drag else { return }
        self.drag = nil
        if let target = drag.target { send(drag.cargo, to: target) }
    }

    /// The app whose icon or frontmost little window is at `point`.
    private func app(at point: CGPoint, in layout: SceneLayout) -> Cargo? {
        for monitor in layout.monitors {
            let apps = apps(on: monitor.display)
            if let index = monitor.iconIndex(at: point, count: apps.count) {
                return Cargo(source: monitor.display, app: apps[index])
            }
            if monitor.screen.contains(point), let window = windows(on: monitor.display).last(where: {
                monitor.miniature(of: $0.frame).contains(point)
            }) {
                return Cargo(source: monitor.display, app: window.app)
            }
        }
        return nil
    }

    private func choose(_ cargo: Cargo) {
        guard !isMoving, displays.count > 1 else { return }
        // Without a visible window there may still be some behind a full-screen one, so two monitors always try.
        if displays.count == 2, let other = displays.first(where: { $0.id != cargo.source.id }) {
            send(cargo, to: other)
        } else {
            picked = cargo
        }
    }

    private func send(_ cargo: Cargo, to destination: Display) {
        picked = nil
        let displays = displays
        let apps = cargo.app.map { [$0] } ?? TargetApp.running()
        run {
            WindowMover.move(from: cargo.source, to: destination, displays: displays, apps: apps)
        } then: { [self] outcome in
            if !outcome.moved.isEmpty { history.append(outcome.moved) }
            if outcome.moved.isEmpty, outcome.failed.isEmpty {
                result = access == .all
                    ? "\(cargo.source.name) is already clear" : "Nothing Decamp can move on \(cargo.source.name)"
            } else if let app = cargo.app, outcome.failed.isEmpty {
                result = "\(app.name) moved to \(destination.name)"
            } else {
                result = "\(Self.count(outcome.moved.count)) moved to \(destination.name)"
            }
        }
    }

    func putBack() {
        guard !isMoving, let last = history.popLast() else { return }
        picked = nil
        let displays = displays
        run {
            WindowMover.putBack(last, displays: displays)
        } then: { [self] outcome in
            result = "\(Self.count(outcome.moved.count)) put back"
        }
    }

    private func run(_ work: @escaping @Sendable () -> MoveResult, then finish: @escaping (MoveResult) -> Void) {
        isMoving = true
        Task {
            let outcome = await Task.detached(priority: .userInitiated, operation: work).value
            await refresh()
            isMoving = false
            finish(outcome)
            problem = outcome.failed.isEmpty
                ? nil : "Couldn't move \(Set(outcome.failed).sorted().formatted(.list(type: .and)))"
            onResize()  // a long message wraps
        }
    }

    private static func count(_ n: Int) -> String { n == 1 ? "1 window" : "\(n) windows" }

    func openAccessSettings() {
        openedSettings = true
        // Asking adds Decamp to the list, or since 27.3 to Recently Requested in its + menu. The value
        // is that of kAXTrustedCheckOptionPrompt.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }

    func choose(_ choice: AccessChoice) {
        accessChoice = choice
        onResize()
    }

    func toggleExplanation() {
        explainsAccess.toggle()
        onResize()
    }

    func openWarningsPage() {
        if let url = URL(string: "https://chuckconway.github.io/decamp/#permission") { NSWorkspace.shared.open(url) }
    }

    func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            problem = "Couldn't change Open at login: \(error.localizedDescription)"
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}
