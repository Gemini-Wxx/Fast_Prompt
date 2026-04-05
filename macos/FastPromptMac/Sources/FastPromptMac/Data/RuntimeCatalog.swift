import Foundation

final class RuntimeCatalog: @unchecked Sendable {
    private let lock = NSLock()
    private var prompts: [Prompt] = []
    private var indexedPrompts: [IndexedPrompt] = []
    private var allowedApps: [String: Bool] = [:]

    func replace(prompts: [Prompt], allowedApps: [AllowedApp]) {
        lock.lock()
        self.prompts = prompts
        self.indexedPrompts = prompts.map(IndexedPrompt.init)
        self.allowedApps = Dictionary(uniqueKeysWithValues: allowedApps.map { ($0.bundleID, $0.enabled) })
        lock.unlock()
    }

    func isAllowed(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        lock.lock()
        defer { lock.unlock() }
        return allowedApps[bundleID] ?? false
    }

    func searchPrompts(query rawQuery: String, limit: Int = 5) -> [Prompt] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        lock.lock()
        let snapshot = prompts
        let indexedSnapshot = indexedPrompts
        lock.unlock()

        if query.isEmpty {
            return Array(snapshot.prefix(limit))
        }

        var matches = indexedSnapshot.compactMap { indexedPrompt -> SearchMatch? in
            let titlePrefix = indexedPrompt.normalizedTitle.hasPrefix(query)
            let titleContains = indexedPrompt.normalizedTitle.contains(query)
            let aliasPrefix = indexedPrompt.normalizedAliases.contains(where: { $0.hasPrefix(query) })
            let aliasContains = indexedPrompt.normalizedAliases.contains(where: { $0.contains(query) })
            let contentContains = indexedPrompt.normalizedContent.contains(query)

            guard titleContains || aliasContains || contentContains else {
                return nil
            }

            return SearchMatch(
                prompt: indexedPrompt.prompt,
                titlePrefix: titlePrefix,
                titleContains: titleContains,
                aliasPrefix: aliasPrefix,
                aliasContains: aliasContains,
                contentContains: contentContains
            )
        }

        matches.sort { lhs, rhs in
            if lhs.titlePrefix != rhs.titlePrefix { return lhs.titlePrefix && !rhs.titlePrefix }
            if lhs.aliasPrefix != rhs.aliasPrefix { return lhs.aliasPrefix && !rhs.aliasPrefix }
            if lhs.titleContains != rhs.titleContains { return lhs.titleContains && !rhs.titleContains }
            if lhs.aliasContains != rhs.aliasContains { return lhs.aliasContains && !rhs.aliasContains }
            if lhs.contentContains != rhs.contentContains { return lhs.contentContains && !rhs.contentContains }
            if lhs.prompt.useCount != rhs.prompt.useCount { return lhs.prompt.useCount > rhs.prompt.useCount }
            if lhs.prompt.updatedAt != rhs.prompt.updatedAt { return lhs.prompt.updatedAt > rhs.prompt.updatedAt }
            if lhs.prompt.sortOrder != rhs.prompt.sortOrder { return lhs.prompt.sortOrder < rhs.prompt.sortOrder }
            return lhs.prompt.title.localizedCaseInsensitiveCompare(rhs.prompt.title) == .orderedAscending
        }

        return Array(matches.prefix(limit).map(\.prompt))
    }
}

private struct IndexedPrompt {
    let prompt: Prompt
    let normalizedTitle: String
    let normalizedAliases: [String]
    let normalizedContent: String

    init(prompt: Prompt) {
        self.prompt = prompt
        self.normalizedTitle = prompt.title.lowercased()
        self.normalizedAliases = prompt.aliases
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        self.normalizedContent = prompt.content.lowercased()
    }
}
