import DecampKit
import SwiftUI

private extension Color {
    init(_ hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xff) / 255, green: Double(hex >> 8 & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
    static let wall = Color(0x12343a)
    static let desk = Color(0x0c272c)
    static let chalk = Color(0xf3f7f4)
    static let mist = Color(0xa9c4c5)
    static let coral = Color(0xff7d5c)
}

private let wallpapers: [[Color]] = [
    [Color(0x2c7f86), Color(0x1b5560)], [Color(0xd9795b), Color(0xa84a45)],
    [Color(0xc9a24a), Color(0x8d6a2c)], [Color(0x7b83c4), Color(0x4a4f8a)],
]

public struct DecampPanel: View {
    let model: DecampModel

    public init(model: DecampModel) { self.model = model }

    public var body: some View {
        let layout = model.layout
        VStack(spacing: 0) {
            header
            if model.access == .none {
                permission
            } else {
                if let notice = model.accessNotice { limited(notice) }
                scene(layout)
            }
            footer
        }
        .frame(width: layout.bounds.width)
        .background(Color.wall)
        .foregroundStyle(Color.chalk)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(model.headline).font(.system(size: 21, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if model.canPutBack {
                    Button("Put back") { model.putBack() }
                        .buttonStyle(.plain)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(0xffa68e))
                        .fixedSize()
                        .frame(height: 32)
                        .contentShape(Rectangle())
                }
                Button { model.onClose() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(0xc4d6d6))
                        .frame(width: 28, height: 28)
                        .background(Color(0x2a5960), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            .frame(height: 32)
            // Only the resting text sets the height, so nothing below moves as the pointer does.
            Text(model.restingDetail)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .opacity(model.passingDetail == nil ? 1 : 0)
                .accessibilityHidden(model.passingDetail != nil)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .topLeading) {
                    if let passing = model.passingDetail { Text(passing).lineLimit(1).truncationMode(.middle) }
                }
                .font(.system(size: 13)).foregroundStyle(Color.mist)
                .padding(.trailing, 6)
        }
        .padding(EdgeInsets(top: 14, leading: 24, bottom: 8, trailing: 18))
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 18) {
            if DecampModel.choosesApps {
                HStack(alignment: .top, spacing: 12) {
                    choice(.everyApp, "Every app", "Everything Decamp can do, like clearing a whole monitor. Needs full access to your Mac.")
                    choice(.chosenApps, "Only apps I pick", "Moves those apps and leaves the rest behind. Needs access to those apps only.")
                }
                .fixedSize(horizontal: false, vertical: true)
                if let choice = model.accessChoice { steps(choice) }
            }
            if model.explainsAccess { explanation }
            if !DecampModel.choosesApps || model.accessChoice != nil {
                HStack(spacing: 20) {
                    Button { model.openAccessSettings() } label: {
                        Text("Open settings")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(0x2a0f08))
                            .padding(.horizontal, 20).padding(.vertical, 12)
                            .background(Color.coral, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    link(model.explainsAccess ? "Show less" : "What am I agreeing to?") { model.toggleExplanation() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 10, leading: 24, bottom: 26, trailing: 24))
    }

    private func choice(_ choice: DecampModel.AccessChoice, _ title: String, _ detail: String) -> some View {
        let isChosen = model.accessChoice == choice
        return Button { model.choose(choice) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title).font(.system(size: 15, weight: .semibold))
                    Spacer(minLength: 0)
                    Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isChosen ? Color.coral : Color.mist)
                }
                Text(detail).font(.system(size: 13)).foregroundStyle(Color.mist)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.desk, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isChosen ? Color.coral : Color(0x2a5960), lineWidth: isChosen ? 2 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func steps(_ choice: DecampModel.AccessChoice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            step(1, "Click **Open settings**, then **+**, and choose **Decamp**.")
            switch choice {
            case .everyApp:
                step(2, "Click **Override System Protections**.")
                step(3, "macOS warns you, and shows your own photos and message counts. **Your Mac adds those. "
                    + "Decamp hasn’t seen them.**")
                step(4, "Click **OK** beside each warning, then **Allow System & App Protection Override**.")
            case .chosenApps:
                step(2, "Click **Choose Apps** and pick the ones Decamp may move.")
                step(3, "Set each one to **Always**, so macOS doesn’t keep asking.")
            }
        }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !DecampModel.choosesApps {
                point("**This is a powerful permission.** macOS would let an app that has it read your screen and "
                    + "control your Mac.")
            } else if model.accessChoice == .chosenApps {
                point("**Full control of the apps you pick.** Decamp only needs to move their windows, but macOS has "
                    + "no permission for just that.")
            } else {
                point("**Far more than Decamp needs.** macOS has no permission for just moving windows, so every app "
                    + "that asks gets the same warnings.")
            }
            point("**What Decamp does:** sees which apps are open and where their windows are, and moves them. It looks "
                + "only while this panel is open or it’s moving windows.")
            point("**What it doesn’t do:** open your files, messages or photos, read web pages, window titles or what "
                + "you type, or connect to the internet.")
            point("**macOS can’t hold Decamp to that,** so you’re trusting the app. Its code is public.")
            if DecampModel.choosesApps {
                link("Compare Decamp with each warning") { model.openWarningsPage() }
            }
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: DecampModel.choosesApps ? 8 : 14, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.desk, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func point(_ text: String) -> some View {
        Text(LocalizedStringKey(text)).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(0xffa68e))
            .padding(.vertical, 6)
            .contentShape(Rectangle())
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)").font(.system(size: 13, weight: .bold).monospacedDigit()).foregroundStyle(Color(0xffa68e))
            Text(LocalizedStringKey(text)).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Shown while macOS lets Decamp control only some of the running apps.
    private func limited(_ notice: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color(0xffa68e)).accessibilityHidden(true)
            Text(notice).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Open settings") { model.openAccessSettings() }
                .buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(Color(0xffa68e))
                .padding(.vertical, 6).contentShape(Rectangle())
        }
        .font(.system(size: 13))
        .padding(.horizontal, 14).padding(.vertical, 5)
        .background(Color.desk, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(EdgeInsets(top: 4, leading: 20, bottom: 8, trailing: 20))
    }

    private var footer: some View {
        HStack {
            Toggle("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { _ in model.toggleLogin() }))
                .toggleStyle(.switch).controlSize(.small).tint(Color.coral)
            Spacer()
            Button("Quit Decamp") { NSApp.terminate(nil) }
                .buttonStyle(.plain).padding(.vertical, 8).contentShape(Rectangle())
        }
        .font(.system(size: 13))
        .foregroundStyle(Color(0xc4d6d6))
        .padding(.horizontal, 24)
        .frame(height: 52)
        .background(Color.desk)
        .overlay(alignment: .top) { Color(0x1f464c).frame(height: 1) }
    }

    private func scene(_ layout: SceneLayout) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.desks.indices, id: \.self) { Color.desk.placed(layout.desks[$0]) }
            ForEach(Array(layout.monitors.enumerated()), id: \.element.display.id) { index, monitor in
                hardware(monitor, colors: wallpapers[index % wallpapers.count])
            }
            // Drawn in one layer above every monitor, so a window can fly from one to another.
            ForEach(model.windows) { window in
                if let monitor = layout.monitors.first(where: { $0.display.id == window.displayID }) {
                    miniature(window, on: monitor)
                }
            }
            ForEach(layout.monitors, id: \.display.id) { monitor in
                clickTarget(monitor)
                caption(monitor)
                tray(monitor)
            }
            if let drag = model.drag, let app = drag.cargo.app {
                AppIcon(image: model.icon(app))
                    .shadow(color: .black.opacity(0.5), radius: 8, y: 5)
                    .placed(CGRect(x: drag.location.x - 24, y: drag.location.y - 24, width: 48, height: 48))
                    .allowsHitTesting(false)
            }
        }
        .frame(width: layout.bounds.width, height: layout.bounds.height, alignment: .topLeading)
        .contentShape(Rectangle())
        // High priority, so a drag that starts on an icon or a monitor isn't also a click on it.
        .highPriorityGesture(
            DragGesture(minimumDistance: 5, coordinateSpace: .local)
                .onChanged { model.dragged(from: $0.startLocation, to: $0.location) }
                .onEnded { _ in model.dropped() })
        .disabled(model.isMoving)
    }

    private func hardware(_ monitor: SceneLayout.Monitor, colors: [Color]) -> some View {
        let s = monitor.screen
        return ZStack(alignment: .topLeading) {
            Color(0x7d9698).placed(CGRect(x: s.midX - 13, y: s.maxY + 5, width: 26, height: 15))
            RoundedRectangle(cornerRadius: 2).fill(Color(0xb9cbca))
                .placed(CGRect(x: s.midX - 32, y: s.maxY + 19, width: 64, height: 5))
            RoundedRectangle(cornerRadius: 10).fill(Color(0x05161a))
                .strokeBorder(Color(0x5b7679), lineWidth: 1).placed(s.insetBy(dx: -6, dy: -6))
            RoundedRectangle(cornerRadius: 5)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)).placed(s)
        }
    }

    private func miniature(_ window: WindowInfo, on monitor: SceneLayout.Monitor) -> some View {
        let rect = monitor.miniature(of: window.frame)
        let active = model.highlighted
        let dimmed = active?.app != nil && (active?.app != window.app || active?.source.id != window.displayID)
        let icon = min(26, rect.width * 0.6, rect.height * 0.6)
        return RoundedRectangle(cornerRadius: 4)
            .fill(Color(0xf6f4ee))
            .strokeBorder(.black.opacity(0.18), lineWidth: 0.5)
            .overlay { AppIcon(image: model.icon(window.app)).frame(width: icon, height: icon) }
            .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
            .opacity(dimmed ? 0.3 : window.isMinimized ? 0.45 : 1)
            .placed(rect)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func clickTarget(_ monitor: SceneLayout.Monitor) -> some View {
        let display = monitor.display
        let cargo = DecampModel.Cargo(source: display)
        let isDropTarget = model.drag?.target?.id == display.id
        let ring: Color = isDropTarget ? .coral : model.picked.map { $0.source.id == display.id ? .chalk : .coral }
            ?? (model.hovered == cargo ? .chalk : .clear)
        return Button { model.click(display) } label: {
            RoundedRectangle(cornerRadius: 11).strokeBorder(ring, lineWidth: 3).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover($0, cargo) }
        .accessibilityLabel(model.picked == nil ? "Move everything on \(display.name)" : display.name)
        .placed(monitor.screen.insetBy(dx: -8, dy: -8))
    }

    private func caption(_ monitor: SceneLayout.Monitor) -> some View {
        let display = monitor.display
        let count = model.windows(on: display).count
        let isTarget = model.drag?.target?.id == display.id || (model.picked != nil && model.picked?.source.id != display.id)
        let text = isTarget ? (model.drag == nil ? "Send here" : "Drop here") : !model.hasLoaded ? "Looking…" : count == 0 ? (model.access == .all ? "Clear" : "None it can move") : count == 1 ? "1 window" : "\(count) windows"
        return VStack(spacing: 1) {
            Text(display.name).font(.system(size: 15, weight: .semibold))
            Text(text).font(.system(size: 13)).foregroundStyle(isTarget ? Color(0xffa68e) : Color.mist)
        }
        .placed(monitor.caption)
    }

    private func tray(_ monitor: SceneLayout.Monitor) -> some View {
        let apps = model.apps(on: monitor.display)
        let rows = stride(from: 0, to: apps.count, by: monitor.iconsPerRow).map {
            Array(apps[$0..<min($0 + monitor.iconsPerRow, apps.count)])
        }
        return VStack(spacing: 0) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row, id: \.pid) { app in
                        let cargo = DecampModel.Cargo(source: monitor.display, app: app)
                        let lit = model.highlighted == cargo || model.picked == cargo
                        Button { model.click(app, on: monitor.display) } label: {
                            AppIcon(image: model.icon(app)).padding(4)
                                .frame(width: SceneLayout.iconCell, height: SceneLayout.iconCell)
                                .background(lit ? Color(0x2a5960) : .clear, in: RoundedRectangle(cornerRadius: 9))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .onHover { hover($0, cargo) }
                        .accessibilityLabel("Move \(app.name) from \(monitor.display.name)")
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .placed(monitor.tray)
    }

    private func hover(_ inside: Bool, _ cargo: DecampModel.Cargo) {
        guard model.drag == nil else { return }
        if inside { model.hovered = cargo } else if model.hovered == cargo { model.hovered = nil }
    }
}

private struct AppIcon: View {
    let image: NSImage?

    var body: some View {
        if let image {
            Image(nsImage: image).resizable().interpolation(.high)
        } else {
            Image(systemName: "macwindow").resizable().scaledToFit().foregroundStyle(Color.mist)
        }
    }
}

private extension View {
    /// Puts the view at `rect` in a top-leading ZStack.
    func placed(_ rect: CGRect) -> some View {
        frame(width: rect.width, height: rect.height).offset(x: rect.minX, y: rect.minY)
    }
}
