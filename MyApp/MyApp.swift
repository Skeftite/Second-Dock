import SwiftUI

@main struct MyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The app runs in the background (no default Dock icon, see LSUIElement);
        // this menu bar icon is the way to control it.
        MenuBarExtra("Custom Dock", systemImage: "dock.rectangle") {
            MenuBarMenu(
                model: appDelegate.model,
                settings: appDelegate.model.settings,
                openSettings: { appDelegate.showSettings() }
            )
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = DockModel()
    private var dockController: DockPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        dockController = DockPanelController(model: model)
    }

    func showSettings() {
        dockController?.showSettings()
    }
}
