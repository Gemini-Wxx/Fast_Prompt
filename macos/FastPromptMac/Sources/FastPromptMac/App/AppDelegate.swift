import AppKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let triggerCleanupDelay: TimeInterval = 0.03
    private let panelShowDelay: TimeInterval = 0.06
    private let restoreTypingDelay: TimeInterval = 0.08

    private var store: PromptStore!
    private var catalog: RuntimeCatalog!
    private var settingsViewModel: SettingsViewModel!
    private var settingsWindowController: SettingsWindowController?
    private var menuBarController: MenuBarController!
    private var candidatePanelController: CandidatePanelController?
    private var pasteInjector: PasteInjector!
    private var accessibilityLocator: AccessibilityLocator!
    private var captureEngine: CaptureSessionEngine!
    private var eventTapService: EventTapService!
    private var frontmostAppTracker: FrontmostAppTracker!
    private var launchAtLoginService: LaunchAtLoginService!
    private var pendingTargetApp: NSRunningApplication?

    private var commandObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try bootstrap()
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let commandObserver {
            NotificationCenter.default.removeObserver(commandObserver)
        }
    }

    private func bootstrap() throws {
        let databaseURL = try resolveDatabaseURL()
        store = try PromptStore(databaseURL: databaseURL)
        catalog = RuntimeCatalog()
        settingsViewModel = SettingsViewModel(store: store, catalog: catalog)
        pasteInjector = PasteInjector()
        accessibilityLocator = AccessibilityLocator()
        captureEngine = CaptureSessionEngine(catalog: catalog)
        frontmostAppTracker = FrontmostAppTracker()
        launchAtLoginService = LaunchAtLoginService()

        commandObserver = NotificationCenter.default.addObserver(
            forName: .fastPromptCommands,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let box = notification.object as? SessionCommandBox else { return }
            let commands = box.commands
            Task { @MainActor [weak self] in
                self?.handle(commands: commands)
            }
        }

        menuBarController = MenuBarController(
            settingsAction: { [weak self] in self?.openSettings() },
            allowFrontmostAppAction: { [weak self] in self?.allowFrontmostApp() },
            toggleLaunchAtLoginAction: { [weak self] in self?.toggleLaunchAtLogin() },
            launchAtLoginEnabledProvider: { [weak self] in self?.launchAtLoginService.isEnabled ?? false },
            quitAction: { NSApp.terminate(nil) }
        )

        let trusted = accessibilityLocator.requestTrust(prompt: true)
        let tracker = frontmostAppTracker!
        eventTapService = EventTapService(
            engine: captureEngine,
            bundleIDProvider: { tracker.currentBundleID() }
        )

        guard trusted else {
            openSettings()
            showPermissionAlert()
            return
        }

        guard eventTapService.start() else {
            openSettings()
            showEventTapAlert()
            return
        }

        if settingsViewModel.prompts.isEmpty {
            openSettings()
        }
    }

    private func handle(commands: [SessionCommand]) {
        for command in commands {
            switch command {
            case .deleteTriggerPrefix:
                DispatchQueue.main.asyncAfter(deadline: .now() + triggerCleanupDelay) { [weak self] in
                    self?.pasteInjector.deleteBackward()
                }

            case .showPanel(let query, let results, let selectedIndex),
                 .updatePanel(let query, let results, let selectedIndex):
                pendingTargetApp = NSWorkspace.shared.frontmostApplication
                let delay = query.isEmpty ? panelShowDelay : 0
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    self?.ensureCandidatePanelController().show(query: query, results: results, selectedIndex: selectedIndex)
                }

            case .hidePanel:
                candidatePanelController?.hide()

            case .insertPrompt(let prompt):
                insertPrompt(prompt)

            case .restoreRawText(let text):
                candidatePanelController?.hide()
                restoreTargetApplicationFocus()
                if !text.isEmpty {
                    DispatchQueue.main.asyncAfter(deadline: .now() + restoreTypingDelay) { [weak self] in
                        self?.pasteInjector.typeText(text)
                    }
                }
            }
        }
    }

    private func openSettings() {
        settingsViewModel.reload()
        ensureSettingsWindowController().showWindowAndActivate()
    }

    private func reloadData() {
        settingsViewModel.reload()
    }

    private func allowFrontmostApp() {
        settingsViewModel.addFrontmostApp()
    }

    private func toggleLaunchAtLogin() {
        do {
            let outcome = try launchAtLoginService.toggle()
            menuBarController.refreshLaunchAtLoginState()
            switch outcome {
            case .enabled, .disabled:
                return
            case .requiresApproval:
                showLaunchAtLoginApprovalAlert()
            }
        } catch {
            menuBarController.refreshLaunchAtLoginState()
            showLaunchAtLoginErrorAlert(error)
        }
    }

    private func insertPrompt(_ prompt: Prompt) {
        candidatePanelController?.hide()
        restoreTargetApplicationFocus()
        DispatchQueue.main.asyncAfter(deadline: .now() + restoreTypingDelay) { [weak self] in
            guard let self else { return }
            self.pasteInjector.pasteText(prompt.content)
            try? self.store.recordUsage(prompt: prompt)
            self.reloadData()
        }
    }

    private func restoreTargetApplicationFocus() {
        pendingTargetApp?.activate()
    }

    private func ensureSettingsWindowController() -> SettingsWindowController {
        if let settingsWindowController {
            return settingsWindowController
        }
        let controller = SettingsWindowController(viewModel: settingsViewModel)
        settingsWindowController = controller
        return controller
    }

    private func ensureCandidatePanelController() -> CandidatePanelController {
        if let candidatePanelController {
            return candidatePanelController
        }
        let controller = CandidatePanelController(
            catalog: catalog,
            onSelect: { [weak self] prompt in
                self?.insertPrompt(prompt)
            },
            onCancel: { [weak self] query in
                guard let self else { return }
                self.candidatePanelController?.hide()
                self.restoreTargetApplicationFocus()
                guard !query.isEmpty else { return }
                let rawText = "//" + query
                DispatchQueue.main.asyncAfter(deadline: .now() + self.restoreTypingDelay) { [weak self] in
                    self?.pasteInjector.typeText(rawText)
                }
            }
        )
        candidatePanelController = controller
        return controller
    }

    private func showPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "需要辅助功能权限"
        alert.informativeText = "请在“系统设置 > 隐私与安全性 > 辅助功能”中允许 FastPromptMac 或当前运行宿主，然后重新启动应用。"
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func showEventTapAlert() {
        let alert = NSAlert()
        alert.messageText = "无法启动输入监听"
        alert.informativeText = "辅助功能权限可能已经开启，但事件监听仍未成功启动。请重启应用后重试；如果问题持续，先关闭同类输入增强工具再试。"
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func showLaunchAtLoginApprovalAlert() {
        let alert = NSAlert()
        alert.messageText = "需要在系统设置中确认登录项"
        alert.informativeText = "FastPrompt 已请求“登录时启动”，但系统仍需要你在“系统设置 > 通用 > 登录项”中确认允许。"
        alert.addButton(withTitle: "打开登录项设置")
        alert.addButton(withTitle: "稍后")
        alert.alertStyle = .informational
        if alert.runModal() == .alertFirstButtonReturn {
            launchAtLoginService.openSystemSettings()
        }
    }

    private func showLaunchAtLoginErrorAlert(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "无法切换登录时启动"
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func resolveDatabaseURL() throws -> URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let appDirectory = root.appendingPathComponent("FastPrompt", isDirectory: true)
        return appDirectory.appendingPathComponent("prompts.sqlite3")
    }
}
