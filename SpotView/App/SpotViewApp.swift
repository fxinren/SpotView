import SwiftUI

@main
struct SpotViewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var container = AppContainer(context: PersistenceController.shared.mainContext)
    @StateObject private var localization = LocalizationManager.shared

    @AppStorage("colorScheme") private var colorSchemeString: String = "system"

    var colorScheme: ColorScheme? {
        switch colorSchemeString {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    // Minimum deployment target: macOS 13.0
    var body: some Scene {
        MenuBarExtra("SpotView", systemImage: "photo.tv") {
            PanelView()
                .environmentObject(container)
                .environmentObject(localization)
                .preferredColorScheme(colorScheme)
                .id(localization.language)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(container)
                .environmentObject(localization)
                .preferredColorScheme(colorScheme)
                .id(localization.language)
        }
        .windowStyle(.hiddenTitleBar)

        Window(L("image_manager.title"), id: "imageManager") {
            ImageManagerView()
                .environmentObject(container)
                .environmentObject(localization)
                .preferredColorScheme(colorScheme)
                .id(localization.language)
        }
    }
}
