import SwiftUI

/// The customization window, opened from the dock's right-click menu.
struct SettingsView: View {
    @Bindable var model: DockModel
    @Bindable var settings: DockSettings

    var body: some View {
        Form {
            Section {
                if model.pinnedItems.isEmpty {
                    Text("No apps added yet. Click Add App… or drag apps from Finder onto the dock.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.pinnedItems) { item in
                        PinnedAppRow(item: item) {
                            model.unpin(item)
                        }
                    }
                    .onMove { source, destination in
                        model.movePinned(fromOffsets: source, toOffset: destination)
                    }
                }
                HStack {
                    Spacer()
                    Button("Add App…", systemImage: "plus") {
                        model.chooseAppsToAdd()
                    }
                    .buttonStyle(.glass)
                }
            } header: {
                Text("Apps in Dock")
            } footer: {
                Text("Drag to reorder. Open apps that aren't in this list still appear in their own group.")
                    .foregroundStyle(.secondary)
            }

            Section("Layout") {
                Picker("Position on screen", selection: $model.position) {
                    ForEach(DockPosition.allCases) { position in
                        Text(position.title).tag(position)
                    }
                }
                LabeledSlider("Icon size", value: $settings.iconSize, in: 24...96, format: "%.0f pt")
                LabeledSlider("Icon spacing", value: $settings.spacing, in: 0...24, format: "%.0f pt")
                LabeledSlider("Distance from edge", value: $settings.edgeMargin, in: 0...40, format: "%.0f pt")
            }

            Section("Magnification") {
                Toggle("Magnify icons on hover", isOn: $settings.magnificationEnabled)
                LabeledSlider("Amount", value: $settings.magnification, in: 1.1...2.0, format: "%.1f×")
                    .disabled(!settings.magnificationEnabled)
            }

            Section("Appearance") {
                Picker("Glass style", selection: $settings.glassStyle) {
                    ForEach(DockGlassStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                LabeledSlider("Corner radius", value: $settings.cornerRadius, in: 0...40, format: "%.0f pt")
                Toggle("Tint the dock", isOn: $settings.tintEnabled)
                ColorPicker("Tint color", selection: $settings.tintColor)
                    .disabled(!settings.tintEnabled)
            }

            Section("Behavior") {
                Toggle("Show dock", isOn: $settings.isDockVisible)
                Toggle("Launch at login", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
                Toggle("Show dots under open apps", isOn: $settings.showRunningIndicators)
                Toggle("Show open apps that aren't pinned", isOn: $settings.showRunningApps)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset to Defaults") {
                        settings.resetToDefaults()
                    }
                    .buttonStyle(.glass)
                }
            }
        }
        .formStyle(.grouped)
        // Let the window's Liquid Glass show through the form.
        .scrollContentBackground(.hidden)
        .background {
            Color.clear
                // Concentric corners follow the window's own rounded corners.
                .glassEffect(.regular, in: ConcentricRectangle())
                .ignoresSafeArea()
        }
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// One pinned app in the "Apps in Dock" list, with a remove button.
private struct PinnedAppRow: View {
    let item: DockItem
    let onRemove: () -> Void

    var body: some View {
        HStack {
            Image(nsImage: item.icon)
                .resizable()
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            Text(item.name)
            if item.isRunning {
                Text("Open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Remove \(item.name)", systemImage: "minus.circle.fill", role: .destructive, action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
                .help("Remove from Dock")
        }
    }
}

/// A slider with a title and a live value readout.
private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: String

    init(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>, format: String) {
        self.title = title
        self._value = value
        self.range = range
        self.format = format
    }

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: $value, in: range)
                    .labelsHidden()
                    .accessibilityLabel(title)
                Text(String(format: format, value))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 48, alignment: .trailing)
            }
        }
    }
}
