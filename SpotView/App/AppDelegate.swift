import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Ensure agent mode (menu bar only, no Dock icon)
        NSApp.setActivationPolicy(.accessory)
        // Clear any legacy AppleLanguages override so runtime LocalizationManager controls language cleanly
        UserDefaults.standard.removeObject(forKey: "AppleLanguages")
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Save Core Data main context before termination
        PersistenceController.shared.save()
    }
}
