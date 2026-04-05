import XCTest
@testable import FastPromptMac

final class CaptureSessionEngineTests: XCTestCase {
    func testDoubleSlashStartsPanelSession() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [
                Prompt(id: 1, title: "你看", aliases: "", content: "Prompt A", useCount: 0, createdAt: 1, updatedAt: 1)
            ],
            allowedApps: [
                AllowedApp(bundleID: "com.apple.Safari", displayName: "Safari", enabled: true)
            ]
        )
        let engine = CaptureSessionEngine(catalog: catalog)

        XCTAssertFalse(engine.process(input: .printable("/"), bundleID: "com.apple.Safari").consumeEvent)

        let result = engine.process(input: .printable("/"), bundleID: "com.apple.Safari")
        XCTAssertEqual(
            result,
            SessionResult(
                consumeEvent: true,
                commands: [.deleteTriggerPrefix, .showPanel(query: "", results: catalog.searchPrompts(query: ""), selectedIndex: 0)]
            )
        )
    }

    func testNonAllowedAppNeverTriggersPanel() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [
                Prompt(id: 1, title: "你看", aliases: "", content: "Prompt A", useCount: 0, createdAt: 1, updatedAt: 1)
            ],
            allowedApps: []
        )
        let engine = CaptureSessionEngine(catalog: catalog)

        XCTAssertEqual(engine.process(input: .printable("/"), bundleID: "com.apple.Safari"), .passThrough)
        XCTAssertEqual(engine.process(input: .printable("/"), bundleID: "com.apple.Safari"), .passThrough)
    }

    func testPrintableInputAfterTriggerDoesNotEnterLegacyGlobalSession() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [
                Prompt(id: 1, title: "你看", aliases: "", content: "Prompt A", useCount: 0, createdAt: 1, updatedAt: 1)
            ],
            allowedApps: [
                AllowedApp(bundleID: "com.apple.Safari", displayName: "Safari", enabled: true)
            ]
        )
        let engine = CaptureSessionEngine(catalog: catalog)

        _ = engine.process(input: .printable("/"), bundleID: "com.apple.Safari")
        _ = engine.process(input: .printable("/"), bundleID: "com.apple.Safari")

        let followUp = engine.process(input: .printable("你"), bundleID: "com.apple.Safari")
        XCTAssertEqual(followUp, .passThrough)
    }
}
