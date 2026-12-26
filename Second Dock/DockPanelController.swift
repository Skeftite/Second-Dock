import AppKit
import SwiftUI

/// A borderless floating panel that can receive mouse events without activating the app.
private final class DockPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Owns the floating dock window and keeps it pinned to the chosen screen edge.
final class DockPanelController {
    private let panel: DockPanel
    private let model: DockModel
    private var contentSize: CGSize = .zero
    private var settingsWindow: NSWindow?

    init(model: DockModel) {
        self.model = model
        panel = DockPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false

        let rootView = DockView(
            model: model,
            onLayoutChange: { [weak self] size in self?.updateLayout(contentSize: size) },
            onOpenSettings: { [weak self] in self?.showSettings() }
        )
        let hostingView = NSHostingView(rootView: rootView)
        // The controller sizes the panel itself, based on the SwiftUI content's ideal size.
        hostingView.sizingOptions = []
        panel.contentView = hostingView

        observeScreenChanges()
        observeVisibility()
    }

    /// Shows or hides the dock panel whenever the "Show Dock" setting changes
    /// (from the menu bar, the settings window, or the dock's own menu).
    private func observeVisibility() {
        let settings = model.settings
        Task { [weak self] in
            for await isVisible in Observations({ settings.isDockVisible }) {
                if isVisible {
                    self?.panel.orderFrontRegardless()
                } else {
                    self?.panel.orderOut(nil)
                }
            }
        }
    }

    /// Resizes and repositions the panel along the selected screen edge.
    /// Pass `nil` to re-position using the last known size (e.g. after a screen change).
    func updateLayout(contentSize newSize: CGSize?) {
        if let newSize { contentSize = newSize }
        guard contentSize != .zero, let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        // visibleFrame excludes the menu bar and the system Dock, so the two docks never overlap.
        let visible = screen.visibleFrame
        let size = contentSize
        let origin: CGPoint
        switch model.position {
        case .top:
            origin = CGPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height)
        case .bottom:
            origin = CGPoint(x: visible.midX - size.width / 2, y: visible.minY)
        case .left:
            origin = CGPoint(x: visible.minX, y: visible.midY - size.height / 2)
        case .right:
            origin = CGPoint(x: visible.maxX - size.width, y: visible.midY - size.height / 2)
        }
        panel.setFrame(CGRect(origin: origin, size: size).integral, display: true)
    }

    /// Shows the customization window, creating it on first use.
    func showSettings() {
        if settingsWindow == nil {
            let hostingController = NSHostingController(rootView: SettingsView(model: model, settings: model.settings))
            hostingController.sizingOptions = [.preferredContentSize]
            let window = NSWindow(contentViewController: hostingController)
            window.title = String(localized: "Customize Dock")
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            // A transparent window lets the SwiftUI Liquid Glass background sample the desktop behind it.
            window.titlebarAppearsTransparent = true
            window.isOpaque = false
            window.backgroundColor = .clear
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        // The app has no Dock icon, so explicitly bring it forward to show the window on top.
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func observeScreenChanges() {
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification) {
                self?.updateLayout(contentSize: nil)
            }
        }
    }
}
