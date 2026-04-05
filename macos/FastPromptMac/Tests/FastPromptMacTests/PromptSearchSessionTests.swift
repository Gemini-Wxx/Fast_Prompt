import XCTest
@testable import FastPromptMac

final class PromptSearchSessionTests: XCTestCase {
    func testActivateShowsOnlyFirstFiveResults() {
        let session = makeSession(
            prompts: (1...7).map {
                Prompt(id: Int64($0), title: "提示词\($0)", aliases: "", content: "C\($0)", useCount: 0, createdAt: 1, updatedAt: Int64($0), sortOrder: Int64($0))
            }
        )

        session.activate()

        XCTAssertEqual(session.results.map(\.id), [1, 2, 3, 4, 5])
        XCTAssertEqual(session.selectedIndex, 0)
    }

    func testChineseQueryFiltersResults() {
        let session = makeSession(
            prompts: [
                Prompt(id: 1, title: "总结会议", aliases: "", content: "A", useCount: 0, createdAt: 1, updatedAt: 1, sortOrder: 1),
                Prompt(id: 2, title: "润色英文", aliases: "", content: "B", useCount: 0, createdAt: 1, updatedAt: 1, sortOrder: 2),
                Prompt(id: 3, title: "总结代码", aliases: "", content: "C", useCount: 0, createdAt: 1, updatedAt: 1, sortOrder: 3)
            ]
        )

        session.updateQuery("总结")

        XCTAssertEqual(session.results.map(\.id), [1, 3])
        XCTAssertEqual(session.selectedIndex, 0)
    }

    func testSelectionMovementClampsWithinVisibleResults() {
        let session = makeSession(
            prompts: [
                Prompt(id: 1, title: "A", aliases: "", content: "A", useCount: 0, createdAt: 1, updatedAt: 1, sortOrder: 1),
                Prompt(id: 2, title: "B", aliases: "", content: "B", useCount: 0, createdAt: 1, updatedAt: 1, sortOrder: 2)
            ]
        )

        session.activate()
        session.moveSelection(delta: 1)
        session.moveSelection(delta: 1)
        XCTAssertEqual(session.selectedIndex, 1)

        session.moveSelection(delta: -1)
        session.moveSelection(delta: -1)
        XCTAssertEqual(session.selectedIndex, 0)
    }

    private func makeSession(prompts: [Prompt]) -> PromptSearchSession {
        let catalog = RuntimeCatalog()
        catalog.replace(prompts: prompts, allowedApps: [])
        return PromptSearchSession(catalog: catalog)
    }
}
