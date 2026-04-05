import Foundation
import ServiceManagement

enum LaunchAtLoginError: LocalizedError {
    case unavailableOutsideAppBundle

    var errorDescription: String? {
        switch self {
        case .unavailableOutsideAppBundle:
            return "只有打包后的 .app 才能注册登录项。请从 FastPromptMac.app 启动后再试。"
        }
    }
}

@MainActor
final class LaunchAtLoginService {
    enum ToggleOutcome: Equatable {
        case enabled
        case disabled
        case requiresApproval
    }

    private let appService: SMAppService

    init(appService: SMAppService = .mainApp) {
        self.appService = appService
    }

    var isEnabled: Bool {
        switch appService.status {
        case .enabled, .requiresApproval:
            return true
        case .notFound, .notRegistered:
            return false
        @unknown default:
            return false
        }
    }

    func toggle() throws -> ToggleOutcome {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            throw LaunchAtLoginError.unavailableOutsideAppBundle
        }

        if isEnabled {
            try unregisterIfNeeded()
            return .disabled
        }

        try registerIfNeeded()
        return appService.status == .requiresApproval ? .requiresApproval : .enabled
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func registerIfNeeded() throws {
        if appService.status == .enabled || appService.status == .requiresApproval {
            return
        }
        try appService.register()
    }

    private func unregisterIfNeeded() throws {
        if appService.status == .notRegistered || appService.status == .notFound {
            return
        }
        try appService.unregister()
    }
}
