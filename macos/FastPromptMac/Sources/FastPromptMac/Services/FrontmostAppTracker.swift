import AppKit
import Foundation

final class FrontmostAppTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var bundleID: String?
    private var observer: NSObjectProtocol?

    init() {
        bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.set(bundleID: app?.bundleIdentifier)
        }
    }

    deinit {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    func currentBundleID() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return bundleID
    }

    private func set(bundleID: String?) {
        lock.lock()
        self.bundleID = bundleID
        lock.unlock()
    }
}
