import CoreGraphics
import Foundation

final class CaptureSessionEngine: @unchecked Sendable {
    private let lock = NSLock()
    private let catalog: RuntimeCatalog
    private let triggerInterval: TimeInterval = 0.42

    private var lastSlashAt: Date?
    private var lastSlashBundleID: String?

    init(catalog: RuntimeCatalog) {
        self.catalog = catalog
    }

    func process(input: SessionInput, bundleID: String?) -> SessionResult {
        lock.lock()
        defer { lock.unlock() }

        guard catalog.isAllowed(bundleID: bundleID), let bundleID else {
            resetTriggerTracking()
            return .passThrough
        }

        switch input {
        case .printable("/"):
            let now = Date()
            let shouldTrigger = lastSlashBundleID == bundleID &&
                lastSlashAt.map { now.timeIntervalSince($0) <= triggerInterval } == true

            if shouldTrigger {
                let results = catalog.searchPrompts(query: "")
                resetTriggerTracking()
                return SessionResult(
                    consumeEvent: true,
                    commands: [.deleteTriggerPrefix, .showPanel(query: "", results: results, selectedIndex: 0)]
                )
            }

            lastSlashAt = now
            lastSlashBundleID = bundleID
            return .passThrough

        default:
            resetTriggerTracking()
            return .passThrough
        }
    }

    private func resetTriggerTracking() {
        lastSlashAt = nil
        lastSlashBundleID = nil
    }
}
