import Foundation
import SQLite3

enum StoreError: Error, LocalizedError {
    case openDatabase(String)
    case sqlite(String)
    case invalidInput(String)

    var errorDescription: String? {
        switch self {
        case .openDatabase(let message): return "无法打开数据库：\(message)"
        case .sqlite(let message): return "SQLite 错误：\(message)"
        case .invalidInput(let message): return message
        }
    }
}

final class PromptStore {
    private let databaseURL: URL
    private var db: OpaquePointer?

    init(databaseURL: URL) throws {
        self.databaseURL = databaseURL
        try FileManager.default.createDirectory(
            at: databaseURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if sqlite3_open(databaseURL.path, &db) != SQLITE_OK {
            defer { sqlite3_close(db) }
            throw StoreError.openDatabase(lastErrorMessage())
        }
        try runMigrations()
        try ensureDefaultAllowedApps()
    }

    deinit {
        sqlite3_close(db)
    }

    func fetchPrompts() throws -> [Prompt] {
        let sql = """
        SELECT id, title, folder, aliases, content, kind, component_prompt_ids, use_count, created_at, updated_at, sort_order
        FROM prompts
        ORDER BY sort_order ASC, title COLLATE NOCASE ASC
        """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try prepare(sql, into: &statement)

        var rawPrompts: [Prompt] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rawPrompts.append(
                Prompt(
                    id: sqlite3_column_int64(statement, 0),
                    title: string(statement, index: 1),
                    folder: normalizeFolderName(string(statement, index: 2)),
                    aliases: string(statement, index: 3),
                    content: string(statement, index: 4),
                    kind: PromptKind(rawValue: string(statement, index: 5)) ?? .plain,
                    componentPromptIDs: parsePromptIDList(string(statement, index: 6)),
                    useCount: Int(sqlite3_column_int(statement, 7)),
                    createdAt: sqlite3_column_int64(statement, 8),
                    updatedAt: sqlite3_column_int64(statement, 9),
                    sortOrder: sqlite3_column_int64(statement, 10)
                )
            )
        }
        return resolveCompositePrompts(rawPrompts)
    }

    func fetchAllowedApps() throws -> [AllowedApp] {
        let sql = """
        SELECT bundle_id, display_name, enabled
        FROM allowed_apps
        ORDER BY display_name COLLATE NOCASE ASC, bundle_id COLLATE NOCASE ASC
        """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try prepare(sql, into: &statement)

        var apps: [AllowedApp] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            apps.append(
                AllowedApp(
                    bundleID: string(statement, index: 0),
                    displayName: string(statement, index: 1),
                    enabled: sqlite3_column_int(statement, 2) == 1
                )
            )
        }
        return apps
    }

    func savePrompt(_ draft: PromptDraft) throws -> Int64 {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = normalizeFolderName(draft.folder)
        let content = draft.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let aliases = try normalizeAliases(draft.aliases)
        let componentPromptIDs = normalizePromptIDList(draft.componentPromptIDs)

        guard !title.isEmpty else {
            throw StoreError.invalidInput("标题不能为空")
        }

        switch draft.kind {
        case .plain:
            break
        case .composite:
            guard componentPromptIDs.count >= 2 else {
                throw StoreError.invalidInput("组合提示词至少要选择 2 条提示词")
            }
            if let id = draft.id, componentPromptIDs.contains(id) {
                throw StoreError.invalidInput("组合提示词不能包含自己")
            }
        }

        try validatePromptIdentity(title: title, aliases: aliases, excludingID: draft.id)

        let now = Int64(Date().timeIntervalSince1970)
        if let id = draft.id {
            let sql = """
            UPDATE prompts
            SET title = ?, folder = ?, aliases = ?, content = ?, kind = ?, component_prompt_ids = ?, updated_at = ?
            WHERE id = ?
            """
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            try prepare(sql, into: &statement)
            bind(title, to: statement, index: 1)
            bind(folder, to: statement, index: 2)
            bind(aliases, to: statement, index: 3)
            bind(content, to: statement, index: 4)
            bind(draft.kind.rawValue, to: statement, index: 5)
            bind(serializePromptIDList(componentPromptIDs), to: statement, index: 6)
            sqlite3_bind_int64(statement, 7, now)
            sqlite3_bind_int64(statement, 8, id)
            try stepDone(statement)
            return id
        } else {
            let nextSortOrder = try nextPromptSortOrder()
            let sql = """
            INSERT INTO prompts(title, folder, trigger, tags, aliases, content, kind, component_prompt_ids, use_count, created_at, updated_at, sort_order)
            VALUES (?, ?, ?, '', ?, ?, ?, ?, 0, ?, ?, ?)
            """
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            try prepare(sql, into: &statement)
            bind(title, to: statement, index: 1)
            bind(folder, to: statement, index: 2)
            bind(hiddenTrigger(for: title), to: statement, index: 3)
            bind(aliases, to: statement, index: 4)
            bind(content, to: statement, index: 5)
            bind(draft.kind.rawValue, to: statement, index: 6)
            bind(serializePromptIDList(componentPromptIDs), to: statement, index: 7)
            sqlite3_bind_int64(statement, 8, now)
            sqlite3_bind_int64(statement, 9, now)
            sqlite3_bind_int64(statement, 10, nextSortOrder)
            try stepDone(statement)
            return sqlite3_last_insert_rowid(db)
        }
    }

    func savePromptOrder(_ orderedIDs: [Int64]) throws {
        let existingPrompts = try fetchPrompts()
        let existingIDs = existingPrompts.map(\.id)
        guard orderedIDs.count == existingIDs.count,
              Set(orderedIDs) == Set(existingIDs) else {
            throw StoreError.invalidInput("提示词排序数据不完整")
        }

        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            for (index, id) in orderedIDs.enumerated() {
                try execute(
                    "UPDATE prompts SET sort_order = ?, updated_at = updated_at WHERE id = ?",
                    bind: { statement in
                        sqlite3_bind_int64(statement, 1, Int64(index + 1))
                        sqlite3_bind_int64(statement, 2, id)
                    }
                )
            }
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    func deletePrompt(id: Int64) throws {
        try execute("DELETE FROM prompts WHERE id = ?", bind: { statement in
            sqlite3_bind_int64(statement, 1, id)
        })
    }

    func clearFolder(named folder: String) throws {
        try execute("UPDATE prompts SET folder = '' WHERE folder = ?", bind: { statement in
            self.bind(folder, to: statement, index: 1)
        })
    }

    func updatePromptFolder(id: Int64, folder: String) throws {
        let normalizedFolder = normalizeFolderName(folder)
        let now = Int64(Date().timeIntervalSince1970)
        try execute(
            "UPDATE prompts SET folder = ?, updated_at = ? WHERE id = ?",
            bind: { statement in
                self.bind(normalizedFolder, to: statement, index: 1)
                sqlite3_bind_int64(statement, 2, now)
                sqlite3_bind_int64(statement, 3, id)
            }
        )
    }

    func renameFolder(from oldFolder: String, to newFolder: String) throws {
        let sourceFolder = normalizeFolderName(oldFolder)
        let targetFolder = normalizeFolderName(newFolder)
        let now = Int64(Date().timeIntervalSince1970)
        try execute(
            "UPDATE prompts SET folder = ?, updated_at = ? WHERE folder = ?",
            bind: { statement in
                self.bind(targetFolder, to: statement, index: 1)
                sqlite3_bind_int64(statement, 2, now)
                self.bind(sourceFolder, to: statement, index: 3)
            }
        )
    }

    func recordUsage(prompt: Prompt) throws {
        let now = Int64(Date().timeIntervalSince1970)
        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            try execute("UPDATE prompts SET use_count = use_count + 1 WHERE id = ?", bind: { statement in
                sqlite3_bind_int64(statement, 1, prompt.id)
            })
            try execute(
                "INSERT INTO history(prompt_id, copied_content, used_at) VALUES (?, ?, ?)",
                bind: { statement in
                    sqlite3_bind_int64(statement, 1, prompt.id)
                    self.bind(prompt.content, to: statement, index: 2)
                    sqlite3_bind_int64(statement, 3, now)
                }
            )
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    func saveAllowedApp(bundleID: String, displayName: String, enabled: Bool) throws {
        let normalizedBundleID = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedBundleID.isEmpty else {
            throw StoreError.invalidInput("Bundle ID 不能为空")
        }
        let fallbackName = normalizedDisplayName.isEmpty ? normalizedBundleID : normalizedDisplayName
        try execute(
            """
            INSERT INTO allowed_apps(bundle_id, display_name, enabled)
            VALUES (?, ?, ?)
            ON CONFLICT(bundle_id) DO UPDATE SET display_name = excluded.display_name, enabled = excluded.enabled
            """,
            bind: { statement in
                self.bind(normalizedBundleID, to: statement, index: 1)
                self.bind(fallbackName, to: statement, index: 2)
                sqlite3_bind_int(statement, 3, enabled ? 1 : 0)
            }
        )
    }

    func deleteAllowedApp(bundleID: String) throws {
        try execute("DELETE FROM allowed_apps WHERE bundle_id = ?", bind: { statement in
            self.bind(bundleID, to: statement, index: 1)
        })
    }

    private func runMigrations() throws {
        try execute("PRAGMA foreign_keys = ON")
        try execute("PRAGMA journal_mode = WAL")
        try execute(
            """
            CREATE TABLE IF NOT EXISTS prompts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                folder TEXT NOT NULL DEFAULT '默认',
                trigger TEXT NOT NULL COLLATE NOCASE UNIQUE,
                tags TEXT NOT NULL DEFAULT '',
                aliases TEXT NOT NULL DEFAULT '',
                content TEXT NOT NULL,
                kind TEXT NOT NULL DEFAULT 'plain',
                component_prompt_ids TEXT NOT NULL DEFAULT '',
                use_count INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL,
                sort_order INTEGER NOT NULL DEFAULT 0
            )
            """
        )
        try ensureColumnExists(
            table: "prompts",
            column: "sort_order",
            definition: "INTEGER NOT NULL DEFAULT 0"
        )
        try ensureColumnExists(
            table: "prompts",
            column: "kind",
            definition: "TEXT NOT NULL DEFAULT 'plain'"
        )
        try ensureColumnExists(
            table: "prompts",
            column: "component_prompt_ids",
            definition: "TEXT NOT NULL DEFAULT ''"
        )
        try execute(
            """
            CREATE TABLE IF NOT EXISTS history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                prompt_id INTEGER NOT NULL REFERENCES prompts(id) ON DELETE CASCADE,
                copied_content TEXT NOT NULL,
                used_at INTEGER NOT NULL
            )
            """
        )
        try execute(
            """
            CREATE TABLE IF NOT EXISTS app_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            )
            """
        )
        try execute(
            """
            CREATE TABLE IF NOT EXISTS allowed_apps (
                bundle_id TEXT PRIMARY KEY,
                display_name TEXT NOT NULL,
                enabled INTEGER NOT NULL DEFAULT 1
            )
            """
        )
        try normalizePromptSortOrder()
    }

    private func ensureDefaultAllowedApps() throws {
        let defaults = [
            AllowedApp(bundleID: "com.apple.Safari", displayName: "Safari", enabled: true),
            AllowedApp(bundleID: "com.google.Chrome", displayName: "Google Chrome", enabled: true),
            AllowedApp(bundleID: "com.microsoft.edgemac", displayName: "Microsoft Edge", enabled: true),
            AllowedApp(bundleID: "com.microsoft.VSCode", displayName: "Visual Studio Code", enabled: true),
            AllowedApp(bundleID: "com.todesktop.230313mzl4w4u92", displayName: "Cursor", enabled: true),
            AllowedApp(bundleID: "com.openai.chat", displayName: "ChatGPT", enabled: true),
            AllowedApp(bundleID: "com.openai.codex", displayName: "Codex", enabled: true)
        ]
        for app in defaults {
            try execute(
                """
                INSERT OR IGNORE INTO allowed_apps(bundle_id, display_name, enabled)
                VALUES (?, ?, ?)
                """,
                bind: { statement in
                    self.bind(app.bundleID, to: statement, index: 1)
                    self.bind(app.displayName, to: statement, index: 2)
                    sqlite3_bind_int(statement, 3, app.enabled ? 1 : 0)
                }
            )
        }
    }

    private func normalizeFolderName(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func hiddenTrigger(for title: String) -> String {
        let slug = title.lowercased()
            .map { $0.isLetter || $0.isNumber ? String($0) : "-" }
            .joined()
            .split(separator: "-")
            .joined(separator: "-")
        let base = slug.isEmpty ? "prompt" : slug
        return "__swift_auto__/\(base)-\(Int(Date().timeIntervalSince1970 * 1000))"
    }

    private func normalizeAliases(_ rawAliases: String) throws -> String {
        let pieces = rawAliases
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var normalized: [String] = []
        var seen: Set<String> = []

        for alias in pieces {
            let key = alias.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            guard !seen.contains(key) else {
                throw StoreError.invalidInput("别名里有重复项：\(alias)")
            }
            seen.insert(key)
            normalized.append(alias)
        }

        return normalized.joined(separator: ", ")
    }

    private func validatePromptIdentity(title: String, aliases: String, excludingID: Int64?) throws {
        let normalizedTitle = normalizedIdentityToken(title)
        let aliasTokens = aliases
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if aliasTokens.contains(where: { normalizedIdentityToken($0) == normalizedTitle }) {
            throw StoreError.invalidInput("标题和别名不能相同")
        }

        for prompt in try fetchPrompts() {
            if let excludingID, prompt.id == excludingID {
                continue
            }

            let existingTitle = normalizedIdentityToken(prompt.title)
            let existingAliases = prompt.aliases
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .map(normalizedIdentityToken)

            if existingTitle == normalizedTitle {
                throw StoreError.invalidInput("标题已存在：\(title)")
            }

            if existingAliases.contains(normalizedTitle) {
                throw StoreError.invalidInput("标题和已有别名冲突：\(title)")
            }

            for alias in aliasTokens {
                let normalizedAlias = normalizedIdentityToken(alias)
                if normalizedAlias == existingTitle {
                    throw StoreError.invalidInput("别名和已有标题冲突：\(alias)")
                }
                if existingAliases.contains(normalizedAlias) {
                    throw StoreError.invalidInput("别名已存在：\(alias)")
                }
            }
        }
    }

    private func normalizedIdentityToken(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    private func nextPromptSortOrder() throws -> Int64 {
        let sql = "SELECT COALESCE(MAX(sort_order), 0) FROM prompts"
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try prepare(sql, into: &statement)
        if sqlite3_step(statement) == SQLITE_ROW {
            return sqlite3_column_int64(statement, 0) + 1
        }
        return 1
    }

    private func resolveCompositePrompts(_ prompts: [Prompt]) -> [Prompt] {
        let promptByID = Dictionary(uniqueKeysWithValues: prompts.map { ($0.id, $0) })
        var cache: [Int64: String] = [:]

        func resolvedContent(for prompt: Prompt, visited: Set<Int64>) -> String {
            if prompt.kind == .plain {
                return prompt.content
            }
            if let cached = cache[prompt.id] {
                return cached
            }
            if visited.contains(prompt.id) {
                return ""
            }

            let fragments = prompt.componentPromptIDs.compactMap { componentID -> String? in
                guard let component = promptByID[componentID] else { return nil }
                let content = resolvedContent(for: component, visited: visited.union([prompt.id]))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return content.isEmpty ? nil : content
            }

            let joined = fragments.joined(separator: "\n\n")
            cache[prompt.id] = joined
            return joined
        }

        return prompts.map { prompt in
            guard prompt.kind == .composite else { return prompt }
            var resolved = prompt
            resolved.content = resolvedContent(for: prompt, visited: [])
            return resolved
        }
    }

    private func parsePromptIDList(_ raw: String) -> [Int64] {
        raw.split(separator: ",")
            .compactMap { Int64($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    private func normalizePromptIDList(_ ids: [Int64]) -> [Int64] {
        var seen: Set<Int64> = []
        return ids.filter { seen.insert($0).inserted }
    }

    private func serializePromptIDList(_ ids: [Int64]) -> String {
        ids.map(String.init).joined(separator: ",")
    }

    private func ensureColumnExists(table: String, column: String, definition: String) throws {
        guard !columnExists(table: table, column: column) else {
            return
        }
        try execute("ALTER TABLE \(table) ADD COLUMN \(column) \(definition)")
    }

    private func columnExists(table: String, column: String) -> Bool {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &statement, nil) == SQLITE_OK else {
            return false
        }

        while sqlite3_step(statement) == SQLITE_ROW {
            if string(statement, index: 1) == column {
                return true
            }
        }
        return false
    }

    private func normalizePromptSortOrder() throws {
        let sql = """
        SELECT id
        FROM prompts
        ORDER BY
            CASE WHEN sort_order > 0 THEN 0 ELSE 1 END,
            sort_order ASC,
            created_at ASC,
            id ASC
        """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try prepare(sql, into: &statement)

        var orderedIDs: [Int64] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            orderedIDs.append(sqlite3_column_int64(statement, 0))
        }

        guard !orderedIDs.isEmpty else { return }

        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            for (index, id) in orderedIDs.enumerated() {
                try execute(
                    "UPDATE prompts SET sort_order = ? WHERE id = ?",
                    bind: { statement in
                        sqlite3_bind_int64(statement, 1, Int64(index + 1))
                        sqlite3_bind_int64(statement, 2, id)
                    }
                )
            }
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func prepare(_ sql: String, into statement: inout OpaquePointer?) throws {
        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) != SQLITE_OK {
            throw StoreError.sqlite(lastErrorMessage())
        }
    }

    private func execute(_ sql: String, bind: ((OpaquePointer?) -> Void)? = nil) throws {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try prepare(sql, into: &statement)
        bind?(statement)
        try stepDone(statement)
    }

    private func stepDone(_ statement: OpaquePointer?) throws {
        while true {
            let result = sqlite3_step(statement)
            switch result {
            case SQLITE_DONE:
                return
            case SQLITE_ROW:
                continue
            default:
                throw StoreError.sqlite(lastErrorMessage())
            }
        }
    }

    private func string(_ statement: OpaquePointer?, index: Int32) -> String {
        guard let pointer = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: pointer)
    }

    private func bind(_ value: String, to statement: OpaquePointer?, index: Int32) {
        sqlite3_bind_text(statement, index, value, -1, SQLITE_TRANSIENT)
    }

    private func lastErrorMessage() -> String {
        guard let db, let message = sqlite3_errmsg(db) else { return "未知错误" }
        return String(cString: message)
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
