import SwiftUI

/// The menu shown from the menu bar icon, with quick access to common settings.
struct MenuBarMenu: View {
    @Bindable var model: DockModel
    @Bindable var settings: DockSettings
    let openSettings: () -> Void

    /// Preset icon sizes; finer control is available in the Customize window.
    private let iconSizes: [(title: LocalizedStringKey, size: Double)] = [
        ("Small", 36), ("Medium", 48), ("Large", 64), ("Extra Large", 80),
    ]

    var body: some View {
        Toggle("Show Dock", isOn: $settings.isDockVisible)

        Button("Add App to Dock…") {
            model.chooseAppsToAdd()
        }

        Divider()

        Picker("Position on Screen", selection: $model.position) {
            ForEach(DockPosition.allCases) { position in
                Text(position.title).tag(position)
            }
        }

        Picker("Icon Size", selection: $settings.iconSize) {
            ForEach(iconSizes, id: \.size) { preset in
                Text(preset.title).tag(preset.size)
            }
        }

        Picker("Glass Style", selection: $settings.glassStyle) {
            ForEach(DockGlassStyle.allCases) { style in
                Text(style.title).tag(style)
            }
        }

        Toggle("Magnify Icons on Hover", isOn: $settings.magnificationEnabled)
        Toggle("Show Open Apps That Aren't Pinned", isOn: $settings.showRunningApps)
        Toggle("Show Dots Under Open Apps", isOn: $settings.showRunningIndicators)

        Divider()

        Button("Customize Dock…", action: openSettings)
            .keyboardShortcut(",")

        Toggle("Launch at Login", isOn: Binding(
            get: { settings.launchAtLogin },
            set: { settings.setLaunchAtLogin($0) }
        ))

        Divider()

        Button("Quit Custom Dock") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
