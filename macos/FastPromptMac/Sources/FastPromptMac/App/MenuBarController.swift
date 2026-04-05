import AppKit

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let settingsAction: () -> Void
    private let allowFrontmostAppAction: () -> Void
    private let toggleLaunchAtLoginAction: () -> Void
    private let launchAtLoginEnabledProvider: () -> Bool
    private let quitAction: () -> Void
    private weak var launchAtLoginMenuItem: NSMenuItem?

    init(
        settingsAction: @escaping () -> Void,
        allowFrontmostAppAction: @escaping () -> Void,
        toggleLaunchAtLoginAction: @escaping () -> Void,
        launchAtLoginEnabledProvider: @escaping () -> Bool,
        quitAction: @escaping () -> Void
    ) {
        self.settingsAction = settingsAction
        self.allowFrontmostAppAction = allowFrontmostAppAction
        self.toggleLaunchAtLoginAction = toggleLaunchAtLoginAction
        self.launchAtLoginEnabledProvider = launchAtLoginEnabledProvider
        self.quitAction = quitAction
        super.init()
        configure()
    }

    private func configure() {
        statusItem.button?.title = "//"
        statusItem.button?.font = .monospacedSystemFont(ofSize: 14, weight: .semibold)

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(NSMenuItem(title: "打开设置", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "允许当前 App", action: #selector(allowFrontmostApp), keyEquivalent: "a"))
        let launchAtLoginItem = NSMenuItem(title: "登录时启动", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        menu.addItem(launchAtLoginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q"))

        menu.items.forEach { $0.target = self }
        launchAtLoginMenuItem = launchAtLoginItem
        refreshLaunchAtLoginState()
        statusItem.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshLaunchAtLoginState()
    }

    @objc private func openSettings() {
        settingsAction()
    }

    @objc private func allowFrontmostApp() {
        allowFrontmostAppAction()
    }

    @objc private func toggleLaunchAtLogin() {
        toggleLaunchAtLoginAction()
        refreshLaunchAtLoginState()
    }

    @objc private func quit() {
        quitAction()
    }

    func refreshLaunchAtLoginState() {
        launchAtLoginMenuItem?.state = launchAtLoginEnabledProvider() ? .on : .off
    }
}
