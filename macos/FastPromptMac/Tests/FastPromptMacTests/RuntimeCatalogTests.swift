import XCTest
@testable import FastPromptMac

final class RuntimeCatalogTests: XCTestCase {
    func testSearchPrioritizesTitlePrefixThenUsage() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [
                Prompt(id: 1, title: "你看", aliases: "看看", content: "A", useCount: 1, createdAt: 1, updatedAt: 10),
                Prompt(id: 2, title: "你快看", aliases: "", content: "B", useCount: 9, createdAt: 1, updatedAt: 9),
                Prompt(id: 3, title: "马上看", aliases: "你看", content: "C", useCount: 99, createdAt: 1, updatedAt: 8)
            ],
            allowedApps: []
        )

        let result = catalog.searchPrompts(query: "你看")
        XCTAssertEqual(result.map(\.id), [1, 3])
    }

    func testAllowedAppUsesBundleID() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [],
            allowedApps: [
                AllowedApp(bundleID: "com.apple.Safari", displayName: "Safari", enabled: true),
                AllowedApp(bundleID: "com.google.Chrome", displayName: "Google Chrome", enabled: false)
            ]
        )

        XCTAssertTrue(catalog.isAllowed(bundleID: "com.apple.Safari"))
        XCTAssertFalse(catalog.isAllowed(bundleID: "com.google.Chrome"))
        XCTAssertFalse(catalog.isAllowed(bundleID: "com.microsoft.edgemac"))
    }

    func testEmptyQueryPreservesManualPromptOrder() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [
                Prompt(id: 3, title: "第三个", aliases: "", content: "C", useCount: 1, createdAt: 1, updatedAt: 3, sortOrder: 1),
                Prompt(id: 1, title: "第一个", aliases: "", content: "A", useCount: 99, createdAt: 1, updatedAt: 10, sortOrder: 2),
                Prompt(id: 2, title: "第二个", aliases: "", content: "B", useCount: 10, createdAt: 1, updatedAt: 9, sortOrder: 3)
            ],
            allowedApps: []
        )

        let result = catalog.searchPrompts(query: "")
        XCTAssertEqual(result.map(\.id), [3, 1, 2])
    }

    func testSearchMatchesAliasAndContentAfterIndexing() {
        let catalog = RuntimeCatalog()
        catalog.replace(
            prompts: [
                Prompt(id: 1, title: "写日报", aliases: "日报,日报总结", content: "整理今天完成的工作", useCount: 1, createdAt: 1, updatedAt: 1, sortOrder: 1),
                Prompt(id: 2, title: "翻译邮件", aliases: "", content: "把中文邮件翻译成英文", useCount: 1, createdAt: 1, updatedAt: 1, sortOrder: 2)
            ],
            allowedApps: []
        )

        XCTAssertEqual(catalog.searchPrompts(query: "日报").map(\.id), [1])
        XCTAssertEqual(catalog.searchPrompts(query: "翻译成英文").map(\.id), [2])
    }
}
