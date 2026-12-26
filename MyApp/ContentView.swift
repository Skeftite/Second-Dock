import SwiftUI
import UniformTypeIdentifiers

/// The custom dock: pinned apps, a separator, then all other running apps.
struct DockView: View {
    let model: DockModel
    /// Called whenever the dock's size or position changes so the window can follow.
    let onLayoutChange: (CGSize?) -> Void
    /// Opens the customization window.
    let onOpenSettings: () -> Void

    @Namespace private var glassNamespace

    private var settings: DockSettings { model.settings }
    /// Unpinned running apps, unless the user turned them off.
    private var visibleRunningItems: [DockItem] { settings.showRunningApps ? model.runningItems : [] }

    /// Space between the pinned and running glass islands; it acts as the separator.
    private let islandGap: CGFloat = 14

    var body: some View {
        let position = model.position
        let iconSize = settings.iconSize
        let magnification = settings.effectiveMagnification
        let islands = stack(spacing: islandGap)

        // Pinned and running apps are two Liquid Glass "islands". The container lets them
        // blend and morph into each other as apps launch, quit, or get pinned.
        GlassEffectContainer(spacing: islandGap - 4) {
            islands {
                if !model.pinnedItems.isEmpty {
                    island(model.pinnedItems, id: "pinned")
                }
                if !visibleRunningItems.isEmpty {
                    island(visibleRunningItems, id: "running")
                }
                if model.pinnedItems.isEmpty && visibleRunningItems.isEmpty {
                    Text("Drop apps here")
                        .foregroundStyle(.secondary)
                        .frame(height: iconSize)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .glassEffect(settings.glass, in: .rect(cornerRadius: settings.cornerRadius))
                        .glassEffectID("empty", in: glassNamespace)
                }
            }
        }
        .contentShape(.rect)
        .dropDestination(for: URL.self) { urls, _ in
            model.pin(urls)
            return true
        }
        .contextMenu { DockOptionsMenu(model: model, onOpenSettings: onOpenSettings) }
        // Leave room on the inner side so magnified icons aren't clipped by the window.
        .padding(position.innerEdge, iconSize * (magnification - 1) + 6)
        .padding(position.outerEdge, settings.edgeMargin)
        .animation(.snappy, value: model.pinnedItems.map(\.id) + visibleRunningItems.map(\.id))
        .fixedSize()
        .onGeometryChange(for: CGSize.self, of: \.size) { size in
            onLayoutChange(size)
        }
        .onChange(of: model.position) {
            onLayoutChange(nil)
        }
    }

    /// A horizontal or vertical stack, depending on the dock's position.
    private func stack(spacing: CGFloat) -> AnyLayout {
        model.position.isVertical
            ? AnyLayout(VStackLayout(spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
    }

    /// A group of icons whose individual glass shapes are fused into one continuous piece of glass.
    private func island(_ items: [DockItem], id: String) -> some View {
        let isVertical = model.position.isVertical
        // Half the icon spacing on each side along the dock, so neighbouring glass shapes touch.
        let mainAxisPadding = settings.spacing / 2 + 2
        let row = stack(spacing: 0)

        return row {
            ForEach(items) { item in
                DockItemView(item: item, model: model, onOpenSettings: onOpenSettings)
                    .padding(isVertical ? .vertical : .horizontal, mainAxisPadding)
                    .padding(isVertical ? .horizontal : .vertical, 6)
                    .glassEffect(
                        settings.glass.interactive(),
                        in: .rect(cornerRadius: settings.cornerRadius)
                    )
                    .glassEffectUnion(id: id, namespace: glassNamespace)
                    .glassEffectID(item.id, in: glassNamespace)
            }
        }
    }
}

/// Dock-wide options, shown when right-clicking the dock or inside each icon's menu.
struct DockOptionsMenu: View {
    let model: DockModel
    let onOpenSettings: () -> Void

    var body: some View {
        Picker("Position on Screen", selection: Binding(
            get: { model.position },
            set: { model.position = $0 }
        )) {
            ForEach(DockPosition.allCases) { position in
                Text(position.title).tag(position)
            }
        }
        Button("Add App…") {
            model.chooseAppsToAdd()
        }
        Button("Customize Dock…") {
            onOpenSettings()
        }
        Button("Hide Dock") {
            // Bring it back from the menu bar icon.
            model.settings.isDockVisible = false
        }
        Button("Desktop & Dock Settings…") {
            if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
        }
        Divider()
        Button("Quit Custom Dock") {
            NSApp.terminate(nil)
        }
    }
}

/// A single app icon with hover magnification and a running indicator dot.
struct DockItemView: View {
    let item: DockItem
    let model: DockModel
    let onOpenSettings: () -> Void

    @State private var isHovering = false

    var body: some View {
        let position = model.position
        let settings = model.settings
        let iconSize = settings.iconSize
        let magnification = settings.effectiveMagnification

        Image(nsImage: item.icon)
            .resizable()
            .interpolation(.high)
            .frame(width: iconSize, height: iconSize)
            .scaleEffect(isHovering ? magnification : 1, anchor: position.edgeAnchor)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: isHovering)
            // Running indicator dot, placed on the screen-edge side like the system Dock.
            .padding(position.outerEdge, 8)
            .overlay(alignment: position.edgeAlignment) {
                if item.isRunning && settings.showRunningIndicators {
                    Circle()
                        .fill(.primary)
                        .frame(width: 5, height: 5)
                }
            }
            .contentShape(.rect)
            .help(item.name)
            .onHover { isHovering = $0 }
            .onTapGesture { model.open(item) }
            .contextMenu { itemMenu }
            .accessibilityElement()
            .accessibilityLabel(item.name)
            .accessibilityValue(item.isRunning ? "Running" : "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.open(item) }
    }

    @ViewBuilder
    private var itemMenu: some View {
        Button(item.isRunning ? "Show" : "Open") { model.open(item) }
        Button(item.isPinned ? "Remove from Dock" : "Keep in Dock") { model.togglePinned(item) }
        Button("Show in Finder") { model.showInFinder(item) }
        if item.isRunning {
            Divider()
            Button("Hide") { model.hide(item) }
            Button("Quit") { model.quit(item) }
        }
        Divider()
        // Icons now cover the whole dock, so dock options are also reachable from here.
        Menu("Dock") {
            DockOptionsMenu(model: model, onOpenSettings: onOpenSettings)
        }
    }
}

private extension DockPosition {
    /// The edge of the dock that touches the screen edge.
    var outerEdge: Edge.Set {
        switch self {
        case .top: .top
        case .bottom: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }

    /// The edge of the dock that faces the middle of the screen.
    var innerEdge: Edge.Set {
        switch self {
        case .top: .bottom
        case .bottom: .top
        case .left: .trailing
        case .right: .leading
        }
    }

    /// Icons magnify away from the screen edge.
    var edgeAnchor: UnitPoint {
        switch self {
        case .top: .top
        case .bottom: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }

    var edgeAlignment: Alignment {
        switch self {
        case .top: .top
        case .bottom: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }
}

#Preview("Dock") {
    DockView(model: DockModel(), onLayoutChange: { _ in }, onOpenSettings: {})
        .padding()
        .background(LinearGradient(colors: [.purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
}
