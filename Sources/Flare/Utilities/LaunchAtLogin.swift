import AppKit
import ServiceManagement

/// 开机 / 登录时自动启动（macOS 13+ SMAppService）
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status == .enabled { return true }
                try SMAppService.mainApp.register()
            } else {
                if SMAppService.mainApp.status == .notRegistered { return true }
                try SMAppService.mainApp.unregister()
            }
            return isEnabled == enabled || (enabled && SMAppService.mainApp.status == .requiresApproval)
        } catch {
            return false
        }
    }

    /// 用户在系统设置里关掉登录项时，状态会变成 requiresApproval / notRegistered
    static var needsSystemApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    static func openLoginItemsSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
