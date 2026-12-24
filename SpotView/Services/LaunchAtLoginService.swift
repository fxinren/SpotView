import Foundation
import ServiceManagement

class LaunchAtLoginService {

    // Returns true if the app is registered to launch at login
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    // Register app to launch at login
    func enable() {
        try? SMAppService.mainApp.register()
    }

    // Unregister app from launch at login
    func disable() {
        try? SMAppService.mainApp.unregister()
    }
}
