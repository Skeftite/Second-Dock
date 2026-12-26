import AppKit
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Where the custom dock is placed on screen.
enum DockPosition: String, CaseIterable, Identifiable {
    case top, bottom, left, right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .top: "Top"
        case .bottom: "Bottom"
        case .left: "Left"
        case .right: "Right"
        }
    }

    var isVertical: Bool { self == .left || self == .right }
}

/// A single icon shown in the custom dock.
struct DockItem: Identifiable {
    /// The standardized bundle path, used as a stable identity.
    let id: String
    let url: URL
    let name: String
    let icon: NSImage
    let runningApp: NSRunningApplication?
    let isPinned: Bool

    var isRunning: Bool { runningApp.map { !$0.isTerminated } ?? false }
}

/// Tracks pinned apps and currently running apps, and performs dock actions.
@Observable
final class DockModel {
    /// Apps the user chose to keep in the dock (running or not).
    private(set) var pinnedItems: [DockItem] = []
    /// Running apps that are not pinned.
    private(set) var runningItems: [DockItem] = []

    var position: DockPosition {
        didSet { UserDefaults.standard.set(position.rawValue, forKey: Keys.position) }
    }

    /// Appearance and behavior customization.
    let settings = DockSettings()

    @ObservationIgnored private var pinnedURLs: [URL]

    private enum Keys {
        static let pinned = "PinnedAppPaths"
        static let position = "DockPosition"
    }

    init() {
        let defaults = UserDefaults.standard
        pinnedURLs = (defaults.stringArray(forKey: Keys.pinned) ?? []).map { URL(fileURLWithPath: $0) }
        position = DockPosition(rawValue: defaults.string(forKey: Keys.position) ?? "") ?? .top
        refresh()
        startObservingWorkspace()
    }

    // MARK: - Updating

    /// Rebuilds the pinned and running lists from the current workspace state.
    func refresh() {
        let ownPID = ProcessInfo.processInfo.processIdentifier

        // Only "regular" apps appear in the Dock (no background agents or menu bar extras).
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != ownPID && $0.bundleURL != nil
        }

        // Map bundle path -> running app, keeping launch order and de-duplicating multiple instances.
        var runningByPath: [String: NSRunningApplication] = [:]
        var orderedPaths: [String] = []
        for app in apps {
            guard let path = app.bundleURL?.standardizedFileURL.path, runningByPath[path] == nil else { continue }
            runningByPath[path] = app
            orderedPaths.append(path)
        }

        pinnedItems = pinnedURLs.map { url in
            let path = url.standardizedFileURL.path
            return makeItem(path: path, runningApp: runningByPath[path], isPinned: true)
        }

        let pinnedPaths = Set(pinnedItems.map(\.id))
        runningItems = orderedPaths
            .filter { !pinnedPaths.contains($0) }
            .compactMap { path in
                runningByPath[path].map { makeItem(path: path, runningApp: $0, isPinned: false) }
            }
    }

    private func makeItem(path: String, runningApp: NSRunningApplication?, isPinned: Bool) -> DockItem {
        let fallbackName = FileManager.default.displayName(atPath: path)
            .replacingOccurrences(of: ".app", with: "")
        return DockItem(
            id: path,
            url: URL(fileURLWithPath: path),
            name: runningApp?.localizedName ?? fallbackName,
            icon: runningApp?.icon ?? NSWorkspace.shared.icon(forFile: path),
            runningApp: runningApp,
            isPinned: isPinned
        )
    }

    /// Listens for apps launching, quitting, hiding, etc. and refreshes the dock.
    private func startObservingWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
        ]
        for name in names {
            Task { [weak self] in
                for await _ in center.notifications(named: name) {
                    self?.refresh()
                }
            }
        }
    }

    // MARK: - Actions

    /// Launches the app, or brings it to the front (un-hiding it) if it's already running.
    func open(_ item: DockItem) {
        item.runningApp?.unhide()
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        // Opening an already-running app activates it and reopens a window, just like the system Dock.
        NSWorkspace.shared.openApplication(at: item.url, configuration: configuration) { _, _ in }
    }

    func hide(_ item: DockItem) {
        item.runningApp?.hide()
    }

    func quit(_ item: DockItem) {
        item.runningApp?.terminate()
    }

    func showInFinder(_ item: DockItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func togglePinned(_ item: DockItem) {
        if item.isPinned {
            pinnedURLs.removeAll { $0.standardizedFileURL.path == item.id }
        } else {
            pinnedURLs.append(item.url)
        }
        savePinned()
    }

    /// Pins apps dropped onto the dock from Finder.
    func pin(_ urls: [URL]) {
        let existing = Set(pinnedURLs.map { $0.standardizedFileURL.path })
        let newApps = urls.filter {
            $0.pathExtension == "app" && !existing.contains($0.standardizedFileURL.path)
        }
        guard !newApps.isEmpty else { return }
        pinnedURLs.append(contentsOf: newApps)
        savePinned()
    }

    /// Shows an Open panel (starting in /Applications) so the user can pick apps to add to the dock.
    func chooseAppsToAdd() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Add Apps to Dock")
        panel.prompt = String(localized: "Add to Dock")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        // The app has no Dock icon, so bring it forward or the panel would open behind other windows.
        NSApp.activate()
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            self?.pin(panel.urls)
        }
    }

    /// Removes a pinned app from the dock (it still shows as an open app while running).
    func unpin(_ item: DockItem) {
        pinnedURLs.removeAll { $0.standardizedFileURL.path == item.id }
        savePinned()
    }

    /// Reorders pinned apps, e.g. from the list in the Customize window.
    func movePinned(fromOffsets source: IndexSet, toOffset destination: Int) {
        pinnedURLs.move(fromOffsets: source, toOffset: destination)
        savePinned()
    }

    private func savePinned() {
        UserDefaults.standard.set(pinnedURLs.map { $0.standardizedFileURL.path }, forKey: Keys.pinned)
        refresh()
    }
}
