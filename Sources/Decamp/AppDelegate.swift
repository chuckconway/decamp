import AppKit
import ApplicationServices
import DecampUI
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = DecampModel()
    private var statusItem: NSStatusItem!
    private var outsideClicks: Any?
    private var accessCheck: Timer?
    private var lastClosed = Date.distantPast

    private lazy var hosting = NSHostingView(rootView: DecampPanel(model: model))
    private lazy var panel: NSPanel = {
        let panel = KeyablePanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.contentView = hosting
        panel.onCancel = { [weak self] in self?.close() }
        return panel
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = MenuBarIcon.make()
            button.toolTip = "Decamp: move windows between monitors"
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        model.onResize = { [weak self] in self?.fit() }
        model.onClose = { [weak self] in self?.close() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    /// Opening Decamp again from Finder or Spotlight shows the panel, in case its icon is hard to reach.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !panel.isVisible { show() }
        return false
    }

    @objc private func toggle() {
        // The click that closed the panel as an outside click can also arrive here.
        if panel.isVisible { close() } else if Date().timeIntervalSince(lastClosed) > 0.3 { show() }
    }

    private func show() {
        model.open()
        fit()
        panel.makeKeyAndOrderFront(nil)
        closeOnOutsideClick()
        Task {
            await model.refresh()
            if panel.isVisible, model.access == .none { waitForAccess() }
        }
    }

    private func closeOnOutsideClick() {
        guard outsideClicks == nil else { return }
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.model.isSettingUp else { return }
                self.close()
            }
        }
    }

    private func close() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        lastClosed = Date()
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        accessCheck?.invalidate()
    }

    /// Fills the panel in as soon as access is granted.
    private func waitForAccess() {
        accessCheck?.invalidate()
        accessCheck = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, AXIsProcessTrusted() else { return }
                Task {
                    await self.model.refresh()
                    if self.model.access != .none { self.accessCheck?.invalidate() }
                }
            }
        }
    }

    @objc private func displaysChanged() {
        if panel.isVisible { Task { await model.refresh() } }
    }

    /// Sizes the panel to its content and hangs it under the menu bar icon.
    private func fit() {
        guard let anchor = statusItem.button?.window?.frame,
              let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize
        let x = min(max(anchor.midX - size.width / 2, screen.frame.minX + 8), screen.frame.maxX - size.width - 8)
        // An auto-hidden menu bar parks the icon above the screen, so stay below the bar either way.
        let top = min(anchor.minY, screen.frame.maxY - NSStatusBar.system.thickness) - 6
        panel.setFrame(NSRect(x: x, y: top - size.height, width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }
}

private final class KeyablePanel: NSPanel {
    var onCancel: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel() }
}
