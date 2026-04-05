import Foundation
import XCTest
@testable import FastPromptMac

final class PromptStoreTests: XCTestCase {
    func testDefaultAllowedAppsIncludeChatGPTAndCodex() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))
        let bundleIDs = Set(try store.fetchAllowedApps().map(\.bundleID))

        XCTAssertTrue(bundleIDs.contains("com.openai.chat"))
        XCTAssertTrue(bundleIDs.contains("com.openai.codex"))
    }

    func testDefaultAllowedAppsDoNotOverrideExistingToggle() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let databaseURL = directoryURL.appendingPathComponent("prompts.sqlite3")
        do {
            let store = try PromptStore(databaseURL: databaseURL)
            try store.saveAllowedApp(bundleID: "com.openai.chat", displayName: "ChatGPT", enabled: false)
        }

        let reopenedStore = try PromptStore(databaseURL: databaseURL)
        let apps = try reopenedStore.fetchAllowedApps()

        XCTAssertEqual(apps.first(where: { $0.bundleID == "com.openai.chat" })?.enabled, false)
    }

    func testPromptTitleMustBeUnique() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))
        _ = try store.savePrompt(
            PromptDraft(id: nil, title: "总结代码", aliases: "", content: "A")
        )

        XCTAssertThrowsError(
            try store.savePrompt(
                PromptDraft(id: nil, title: "总结代码", aliases: "code-summary", content: "B")
            )
        ) { error in
            XCTAssertTrue(error.localizedDescription.contains("标题已存在"))
        }
    }

    func testPromptAliasCannotConflictWithExistingTitleOrAlias() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))
        _ = try store.savePrompt(
            PromptDraft(id: nil, title: "翻译英文", aliases: "translate, en", content: "A")
        )

        XCTAssertThrowsError(
            try store.savePrompt(
                PromptDraft(id: nil, title: "润色", aliases: "translate", content: "B")
            )
        ) { error in
            XCTAssertTrue(error.localizedDescription.contains("别名已存在"))
        }

        XCTAssertThrowsError(
            try store.savePrompt(
                PromptDraft(id: nil, title: "en", aliases: "polish", content: "C")
            )
        ) { error in
            XCTAssertTrue(error.localizedDescription.contains("标题和已有别名冲突"))
        }
    }

    func testUpdatingPromptWithSameTitleAndAliasesDoesNotConflictWithItself() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))
        let id = try store.savePrompt(
            PromptDraft(id: nil, title: "解释错误", aliases: "debug, diagnose", content: "A")
        )

        XCTAssertNoThrow(
            try store.savePrompt(
                PromptDraft(id: id, title: "解释错误", aliases: "debug, diagnose", content: "B")
            )
        )
    }

    func testPromptTitleCannotMatchOwnAlias() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))

        XCTAssertThrowsError(
            try store.savePrompt(
                PromptDraft(id: nil, title: "翻译", aliases: "翻译, translate", content: "A")
            )
        ) { error in
            XCTAssertTrue(error.localizedDescription.contains("标题和别名不能相同"))
        }
    }

    func testPromptAliasesCannotContainDuplicatesWithinSamePrompt() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))

        XCTAssertThrowsError(
            try store.savePrompt(
                PromptDraft(id: nil, title: "整理会议纪要", aliases: "minutes, Minutes", content: "A")
            )
        ) { error in
            XCTAssertTrue(error.localizedDescription.contains("别名里有重复项"))
        }
    }

    func testPromptOrderCanBeReorderedAndPersists() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))
        let first = try store.savePrompt(PromptDraft(id: nil, title: "第一个", aliases: "", content: "A"))
        let second = try store.savePrompt(PromptDraft(id: nil, title: "第二个", aliases: "", content: "B"))
        let third = try store.savePrompt(PromptDraft(id: nil, title: "第三个", aliases: "", content: "C"))

        try store.savePromptOrder([third, first, second])

        let reordered = try store.fetchPrompts()
        XCTAssertEqual(reordered.map(\.id), [third, first, second])
    }

    func testCompositePromptResolvesReferencedContents() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = try PromptStore(databaseURL: directoryURL.appendingPathComponent("prompts.sqlite3"))
        let first = try store.savePrompt(
            PromptDraft(id: nil, title: "开场", aliases: "", content: "第一段", kind: .plain, componentPromptIDs: [])
        )
        let second = try store.savePrompt(
            PromptDraft(id: nil, title: "结尾", aliases: "", content: "第二段", kind: .plain, componentPromptIDs: [])
        )
        let composite = try store.savePrompt(
            PromptDraft(
                id: nil,
                title: "组合版",
                aliases: "",
                content: "",
                kind: .composite,
                componentPromptIDs: [first, second]
            )
        )

        let prompts = try store.fetchPrompts()
        let resolved = try XCTUnwrap(prompts.first(where: { $0.id == composite }))
        XCTAssertEqual(resolved.kind, .composite)
        XCTAssertEqual(resolved.componentPromptIDs, [first, second])
        XCTAssertEqual(resolved.content, "第一段\n\n第二段")
    }

    private func makeTemporaryDirectory() -> URL {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("FastPromptMacTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return directoryURL
    }
}
