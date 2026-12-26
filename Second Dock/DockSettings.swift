import AppKit
import Observation
import ServiceManagement
import SwiftUI

/// The Liquid Glass variant used for the dock background.
enum DockGlassStyle: String, CaseIterable, Identifiable {
    case regular, clear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .regular: "Regular"
        case .clear: "Clear"
        }
    }
}

/// User-adjustable appearance and behavior options. Every change is saved immediately.
@Observable
final class DockSettings {
    // MARK: Layout
    var iconSize: Double { didSet { save(iconSize, Keys.iconSize) } }
    var spacing: Double { didSet { save(spacing, Keys.spacing) } }
    var edgeMargin: Double { didSet { save(edgeMargin, Keys.edgeMargin) } }

    // MARK: Magnification
    var magnificationEnabled: Bool { didSet { save(magnificationEnabled, Keys.magnificationEnabled) } }
    var magnification: Double { didSet { save(magnification, Keys.magnification) } }

    // MARK: Appearance
    var glassStyle: DockGlassStyle { didSet { save(glassStyle.rawValue, Keys.glassStyle) } }
    var cornerRadius: Double { didSet { save(cornerRadius, Keys.cornerRadius) } }
    var tintEnabled: Bool { didSet { save(tintEnabled, Keys.tintEnabled) } }
    var tintColor: Color { didSet { save(Self.components(of: tintColor), Keys.tintColor) } }

    // MARK: Behavior
    var showRunningIndicators: Bool { didSet { save(showRunningIndicators, Keys.showRunningIndicators) } }
    var showRunningApps: Bool { didSet { save(showRunningApps, Keys.showRunningApps) } }
    /// Whether the floating dock is on screen. The app keeps running in the menu bar either way.
    var isDockVisible: Bool { didSet { save(isDockVisible, Keys.isDockVisible) } }

    /// Mirrors the system's login item state for this app.
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    /// Registers or unregisters the app as a login item, so it starts in the background at login.
    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Couldn't update login item: \(error.localizedDescription)")
        }
        // Read back the real state in case the change failed or needs user approval.
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// The magnification actually applied, taking the on/off switch into account.
    var effectiveMagnification: Double { magnificationEnabled ? magnification : 1 }

    /// The glass configuration for the dock background, including the optional tint.
    var glass: Glass {
        let base: Glass = glassStyle == .clear ? .clear : .regular
        return tintEnabled ? base.tint(tintColor) : base
    }

    private enum Defaults {
        static let iconSize = 48.0
        static let spacing = 6.0
        static let edgeMargin = 4.0
        static let magnificationEnabled = true
        static let magnification = 1.4
        static let glassStyle = DockGlassStyle.regular
        static let cornerRadius = 22.0
        static let tintEnabled = false
        static let tintColor = Color.blue.opacity(0.35)
        static let showRunningIndicators = true
        static let showRunningApps = true
    }

    private enum Keys {
        static let iconSize = "Settings.iconSize"
        static let spacing = "Settings.spacing"
        static let edgeMargin = "Settings.edgeMargin"
        static let magnificationEnabled = "Settings.magnificationEnabled"
        static let magnification = "Settings.magnification"
        static let glassStyle = "Settings.glassStyle"
        static let cornerRadius = "Settings.cornerRadius"
        static let tintEnabled = "Settings.tintEnabled"
        static let tintColor = "Settings.tintColor"
        static let showRunningIndicators = "Settings.showRunningIndicators"
        static let showRunningApps = "Settings.showRunningApps"
        static let isDockVisible = "Settings.isDockVisible"
    }

    init() {
        let d = UserDefaults.standard
        iconSize = d.object(forKey: Keys.iconSize) as? Double ?? Defaults.iconSize
        spacing = d.object(forKey: Keys.spacing) as? Double ?? Defaults.spacing
        edgeMargin = d.object(forKey: Keys.edgeMargin) as? Double ?? Defaults.edgeMargin
        magnificationEnabled = d.object(forKey: Keys.magnificationEnabled) as? Bool ?? Defaults.magnificationEnabled
        magnification = d.object(forKey: Keys.magnification) as? Double ?? Defaults.magnification
        glassStyle = DockGlassStyle(rawValue: d.string(forKey: Keys.glassStyle) ?? "") ?? Defaults.glassStyle
        cornerRadius = d.object(forKey: Keys.cornerRadius) as? Double ?? Defaults.cornerRadius
        tintEnabled = d.object(forKey: Keys.tintEnabled) as? Bool ?? Defaults.tintEnabled
        tintColor = Self.color(from: d.array(forKey: Keys.tintColor) as? [Double]) ?? Defaults.tintColor
        showRunningIndicators = d.object(forKey: Keys.showRunningIndicators) as? Bool ?? Defaults.showRunningIndicators
        showRunningApps = d.object(forKey: Keys.showRunningApps) as? Bool ?? Defaults.showRunningApps
        isDockVisible = d.object(forKey: Keys.isDockVisible) as? Bool ?? true
    }

    /// Restores every option to its default value.
    func resetToDefaults() {
        iconSize = Defaults.iconSize
        spacing = Defaults.spacing
        edgeMargin = Defaults.edgeMargin
        magnificationEnabled = Defaults.magnificationEnabled
        magnification = Defaults.magnification
        glassStyle = Defaults.glassStyle
        cornerRadius = Defaults.cornerRadius
        tintEnabled = Defaults.tintEnabled
        tintColor = Defaults.tintColor
        showRunningIndicators = Defaults.showRunningIndicators
        showRunningApps = Defaults.showRunningApps
    }

    // MARK: - Persistence helpers

    private func save(_ value: Any, _ key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }

    /// Colors aren't property-list types, so store them as sRGB [r, g, b, a].
    private static func components(of color: Color) -> [Double] {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return [] }
        return [rgb.redComponent, rgb.greenComponent, rgb.blueComponent, rgb.alphaComponent].map(Double.init)
    }

    private static func color(from components: [Double]?) -> Color? {
        guard let c = components, c.count == 4 else { return nil }
        return Color(.sRGB, red: c[0], green: c[1], blue: c[2], opacity: c[3])
    }
}
