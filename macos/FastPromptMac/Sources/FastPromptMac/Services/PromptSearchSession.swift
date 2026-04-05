import Foundation

final class PromptSearchSession {
    private let catalog: RuntimeCatalog
    private let limit: Int

    private(set) var query = ""
    private(set) var results: [Prompt] = []
    private(set) var selectedIndex = 0

    init(catalog: RuntimeCatalog, limit: Int = 5) {
        self.catalog = catalog
        self.limit = limit
    }

    func activate() {
        updateQuery("")
    }

    func updateQuery(_ value: String) {
        query = value
        results = catalog.searchPrompts(query: value, limit: limit)
        selectedIndex = min(selectedIndex, max(results.count - 1, 0))
        if results.isEmpty {
            selectedIndex = 0
        }
    }

    func moveSelection(delta: Int) {
        guard !results.isEmpty else {
            selectedIndex = 0
            return
        }
        selectedIndex = min(max(selectedIndex + delta, 0), results.count - 1)
    }

    func selectShortcut(_ index: Int) -> Prompt? {
        guard results.indices.contains(index) else {
            return nil
        }
        selectedIndex = index
        return results[index]
    }

    func selectedPrompt() -> Prompt? {
        guard results.indices.contains(selectedIndex) else {
            return nil
        }
        return results[selectedIndex]
    }
}
