import Foundation

enum PromptKind: String, CaseIterable, Equatable, Sendable {
    case plain
    case composite

    var title: String {
        switch self {
        case .plain: return "普通"
        case .composite: return "组合"
        }
    }
}

final class SessionCommandBox: NSObject {
    let commands: [SessionCommand]

    init(commands: [SessionCommand]) {
        self.commands = commands
    }
}

struct Prompt: Identifiable, Equatable, Sendable {
    let id: Int64
    var title: String
    var folder: String = ""
    var aliases: String
    var content: String
    var kind: PromptKind = .plain
    var componentPromptIDs: [Int64] = []
    var useCount: Int
    var createdAt: Int64
    var updatedAt: Int64
    var sortOrder: Int64 = 0
}

struct PromptDraft: Equatable, Sendable {
    var id: Int64?
    var title: String
    var folder: String = ""
    var aliases: String
    var content: String
    var kind: PromptKind = .plain
    var componentPromptIDs: [Int64] = []

    static let empty = PromptDraft(id: nil, title: "", folder: "", aliases: "", content: "", kind: .plain, componentPromptIDs: [])
}

struct AllowedApp: Identifiable, Equatable, Sendable {
    var id: String { bundleID }
    var bundleID: String
    var displayName: String
    var enabled: Bool
}

struct AppCandidate: Identifiable, Equatable, Sendable {
    var id: String { bundleID }
    var bundleID: String
    var displayName: String
}

struct SearchMatch: Equatable, Sendable {
    var prompt: Prompt
    var titlePrefix: Bool
    var titleContains: Bool
    var aliasPrefix: Bool
    var aliasContains: Bool
    var contentContains: Bool
}

enum SessionCommand: Equatable, Sendable {
    case deleteTriggerPrefix
    case showPanel(query: String, results: [Prompt], selectedIndex: Int)
    case updatePanel(query: String, results: [Prompt], selectedIndex: Int)
    case hidePanel
    case insertPrompt(Prompt)
    case restoreRawText(String)
}

struct SessionResult: Equatable, Sendable {
    var consumeEvent: Bool
    var commands: [SessionCommand]

    static let passThrough = SessionResult(consumeEvent: false, commands: [])
}

enum SessionInput: Equatable, Sendable {
    case printable(String)
    case backspace
    case upArrow
    case downArrow
    case enter
    case escape
    case digit(Int)
    case unsupported
}
