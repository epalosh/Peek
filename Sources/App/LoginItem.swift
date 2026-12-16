import Foundation
import ServiceManagement

/// Settings → Enable at Login: start Peek when you log in. Off until you turn it on.
enum LoginItem {
    static var isOn: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func set(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Peek: could not change Enable at Login: %@", error.localizedDescription)
        }
    }
}
