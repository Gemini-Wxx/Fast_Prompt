import AppKit
import SwiftUI
import WebKit

private enum SettingsSection: String, CaseIterable, Identifiable {
    case prompts
    case apps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .prompts: return "提示词"
        case .apps: return "触发范围"
        }
    }

    var icon: String {
        switch self {
        case .prompts: return "note.text"
        case .apps: return "app.badge"
        }
    }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var prompts: [Prompt] = []
    @Published var selectedPromptID: Int64?
    @Published var draft: PromptDraft = .empty
    @Published var expandedPromptFolders: Set<String> = []
    @Published var expandedCompositeFolders: Set<String> = []
    @Published var customFolders: [String] = []
    @Published var allowedApps: [AllowedApp] = []
    @Published var appCandidates: [AppCandidate] = []
    @Published var selectedAppCandidateID = ""
    @Published var newBundleID = ""
    @Published var newDisplayName = ""
    @Published var statusMessage = ""
    @Published var renamingPromptID: Int64?
    @Published var pendingPromptTitle = ""
    @Published var renamingFolderName: String?
    @Published var pendingFolderTitle = ""

    private let store: PromptStore
    private let catalog: RuntimeCatalog
    private let customFoldersKey = "fastprompt.custom_folders"

    init(store: PromptStore, catalog: RuntimeCatalog) {
        self.store = store
        self.catalog = catalog
        loadCustomFolders()
        reload()
        reloadAppCandidates()
    }

    func reload() {
        do {
            prompts = try store.fetchPrompts()
            allowedApps = try store.fetchAllowedApps()
            syncFolderOrdering()
            catalog.replace(prompts: prompts, allowedApps: allowedApps)
            syncExpandedFolders()

            if let selectedPromptID,
               let selected = prompts.first(where: { $0.id == selectedPromptID }) {
                apply(prompt: selected)
            } else if selectedPromptID != nil,
                      let first = prompts.first {
                apply(prompt: first)
            } else if prompts.isEmpty {
                draft = .empty
                self.selectedPromptID = nil
            }
            statusMessage = ""
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func reloadAppCandidates() {
        let ownBundleID = Bundle.main.bundleIdentifier
        var merged: [String: AppCandidate] = [:]

        for candidate in runningApplications() + installedApplications() {
            guard candidate.bundleID != ownBundleID else { continue }
            merged[candidate.bundleID] = candidate
        }

        appCandidates = merged.values.sorted {
            if $0.displayName.localizedCaseInsensitiveCompare($1.displayName) != .orderedSame {
                return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
            }
            return $0.bundleID.localizedCaseInsensitiveCompare($1.bundleID) == .orderedAscending
        }

        if !appCandidates.contains(where: { $0.bundleID == selectedAppCandidateID }) {
            selectedAppCandidateID = appCandidates.first?.bundleID ?? ""
        }
    }

    func selectPrompt(_ prompt: Prompt?) {
        selectedPromptID = prompt?.id
        draft = prompt.map {
            PromptDraft(
                id: $0.id,
                title: $0.title,
                folder: $0.folder,
                aliases: $0.aliases,
                content: $0.kind == .plain ? $0.content : "",
                kind: $0.kind,
                componentPromptIDs: $0.componentPromptIDs
            )
        } ?? .empty
    }

    func newPrompt() {
        startCreatingPrompt()
    }

    func savePrompt() {
        do {
            let savedID = try store.savePrompt(draft)
            reload()
            if let matching = prompts.first(where: { $0.id == savedID }) {
                selectPrompt(matching)
            }
            statusMessage = "已保存提示词"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func deleteSelectedPrompt() {
        guard let id = selectedPromptID else {
            statusMessage = "当前没有可删除的提示词"
            return
        }
        do {
            let remainingSelectionID = nextSelectionID(afterDeleting: id)
            try store.deletePrompt(id: id)
            reload()
            selectPrompt(prompts.first(where: { $0.id == remainingSelectionID }))
            statusMessage = "已删除提示词"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func deletePrompt(_ prompt: Prompt) {
        do {
            let remainingSelectionID = nextSelectionID(afterDeleting: prompt.id)
            try store.deletePrompt(id: prompt.id)
            if selectedPromptID == prompt.id {
                selectedPromptID = remainingSelectionID
            }
            reload()
            if selectedPromptID == remainingSelectionID {
                selectPrompt(prompts.first(where: { $0.id == remainingSelectionID }))
            }
            statusMessage = "已删除提示词"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func movePromptToFolder(draggedID: Int64, folder: String) {
        let normalizedFolder = normalizeFolderName(folder)
        guard let sourceIndex = prompts.firstIndex(where: { $0.id == draggedID }) else {
            return
        }

        var reordered = prompts
        var movedPrompt = reordered.remove(at: sourceIndex)
        movedPrompt.folder = normalizedFolder

        let destinationIndex = insertionIndex(for: normalizedFolder, after: nil, in: reordered)
        reordered.insert(movedPrompt, at: destinationIndex)

        do {
            try store.updatePromptFolder(id: draggedID, folder: normalizedFolder)
            try store.savePromptOrder(reordered.map(\.id))
            reload()
            if let moved = prompts.first(where: { $0.id == draggedID }) {
                selectPrompt(moved)
            }
            statusMessage = normalizedFolder.isEmpty ? "已移到文件夹外" : "已移入 \(normalizedFolder)"
        } catch {
            reload()
            statusMessage = error.localizedDescription
        }
    }

    func duplicatePrompt(_ prompt: Prompt) {
        let copyTitle = uniqueCopyTitle(basedOn: prompt.title)
        let duplicateDraft = PromptDraft(
            id: nil,
            title: copyTitle,
            folder: prompt.folder,
            aliases: "",
            content: prompt.kind == .plain ? prompt.content : "",
            kind: prompt.kind,
            componentPromptIDs: prompt.componentPromptIDs
        )

        do {
            let savedID = try store.savePrompt(duplicateDraft)
            reload()
            if let createdIndex = prompts.firstIndex(where: { $0.id == savedID }) {
                var reordered = prompts
                let created = reordered.remove(at: createdIndex)
                let insertionIndex = insertionIndex(for: prompt.folder, after: prompt.id, in: reordered)
                reordered.insert(created, at: insertionIndex)
                try store.savePromptOrder(reordered.map(\.id))
                reload()
            }
            if let created = prompts.first(where: { $0.id == savedID }) {
                selectPrompt(created)
                renamingFolderName = nil
                pendingFolderTitle = ""
                renamingPromptID = created.id
                pendingPromptTitle = created.title
            }
            statusMessage = "已创建副本"
        } catch {
            reload()
            statusMessage = error.localizedDescription
        }
    }

    func copyPromptTitle(_ prompt: Prompt) {
        copyToPasteboard(prompt.title, successMessage: "已复制标题")
    }

    func copyPromptAliases(_ prompt: Prompt) {
        guard !prompt.aliases.isEmpty else {
            statusMessage = "当前提示词没有别名"
            return
        }
        copyToPasteboard(prompt.aliases, successMessage: "已复制别名")
    }

    func copyPromptContent(_ prompt: Prompt) {
        copyToPasteboard(prompt.content, successMessage: "已复制内容")
    }

    func startRenamingPrompt(_ prompt: Prompt) {
        renamingFolderName = nil
        pendingFolderTitle = ""
        renamingPromptID = prompt.id
        pendingPromptTitle = prompt.title
        statusMessage = ""
    }

    func commitRenamingPrompt(_ prompt: Prompt) {
        let title = pendingPromptTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            statusMessage = "标题不能为空"
            return
        }

        do {
            let savedID = try store.savePrompt(
                PromptDraft(
                    id: prompt.id,
                    title: title,
                    folder: prompt.folder,
                    aliases: prompt.aliases,
                    content: prompt.kind == .plain ? prompt.content : "",
                    kind: prompt.kind,
                    componentPromptIDs: prompt.componentPromptIDs
                )
            )
            renamingPromptID = nil
            pendingPromptTitle = ""
            reload()
            if let renamed = prompts.first(where: { $0.id == savedID }) {
                selectPrompt(renamed)
            }
            statusMessage = "已更新标题"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func cancelRenamingPrompt() {
        renamingPromptID = nil
        pendingPromptTitle = ""
    }

    func startRenamingFolder(_ folder: String) {
        renamingPromptID = nil
        pendingPromptTitle = ""
        renamingFolderName = folder
        pendingFolderTitle = folder
        statusMessage = ""
    }

    func commitRenamingFolder(_ folder: String) {
        let sourceFolder = normalizeFolderName(folder)
        let targetFolder = normalizeFolderName(pendingFolderTitle)
        guard !sourceFolder.isEmpty else { return }
        guard !targetFolder.isEmpty else {
            statusMessage = "文件夹名称不能为空"
            return
        }
        if sourceFolder == targetFolder {
            cancelRenamingFolder()
            return
        }
        if customFolders.contains(targetFolder) || prompts.contains(where: { normalizeFolderName($0.folder) == targetFolder }) {
            statusMessage = "文件夹名称已存在"
            return
        }

        do {
            try store.renameFolder(from: sourceFolder, to: targetFolder)
            if let index = customFolders.firstIndex(of: sourceFolder) {
                customFolders[index] = targetFolder
            } else {
                customFolders.append(targetFolder)
            }
            persistCustomFolders()
            if expandedPromptFolders.remove(sourceFolder) != nil {
                expandedPromptFolders.insert(targetFolder)
            }
            if expandedCompositeFolders.remove(sourceFolder) != nil {
                expandedCompositeFolders.insert(targetFolder)
            }
            if draft.folder == sourceFolder {
                draft.folder = targetFolder
            }
            renamingFolderName = nil
            pendingFolderTitle = ""
            reload()
            statusMessage = "已更新文件夹名称"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func cancelRenamingFolder() {
        renamingFolderName = nil
        pendingFolderTitle = ""
    }

    func addAllowedApp() {
        do {
            try saveAllowedApp(bundleID: newBundleID, displayName: newDisplayName)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func addSelectedAppCandidate() {
        guard let candidate = appCandidates.first(where: { $0.bundleID == selectedAppCandidateID }) else {
            statusMessage = "当前没有可加入的应用"
            return
        }
        do {
            try saveAllowedApp(bundleID: candidate.bundleID, displayName: candidate.displayName)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func addFrontmostApp() {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier else {
            statusMessage = "当前前台应用没有可用的 bundle id"
            return
        }

        let displayName = app.localizedName ?? bundleID
        do {
            try saveAllowedApp(bundleID: bundleID, displayName: displayName)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func toggleAllowedApp(_ app: AllowedApp, enabled: Bool) {
        do {
            try store.saveAllowedApp(bundleID: app.bundleID, displayName: app.displayName, enabled: enabled)
            reload()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func deleteAllowedApp(_ app: AllowedApp) {
        do {
            try store.deleteAllowedApp(bundleID: app.bundleID)
            reload()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func copyAllowedAppBundleID(_ app: AllowedApp) {
        copyToPasteboard(app.bundleID, successMessage: "已复制 Bundle ID")
    }

    private func apply(prompt: Prompt) {
        selectedPromptID = prompt.id
        draft = PromptDraft(
            id: prompt.id,
            title: prompt.title,
            folder: prompt.folder,
            aliases: prompt.aliases,
            content: prompt.kind == .plain ? prompt.content : "",
            kind: prompt.kind,
            componentPromptIDs: prompt.componentPromptIDs
        )
    }

    var availableComponentPrompts: [Prompt] {
        prompts.filter { $0.id != draft.id }
    }

    var promptFolderSections: [PromptFolderSection] {
        groupedSections(from: prompts, includeCustomFolders: true)
    }

    var ungroupedPrompts: [Prompt] {
        prompts.filter { normalizeFolderName($0.folder).isEmpty }
    }

    var componentFolderSections: [PromptFolderSection] {
        groupedSections(from: availableComponentPrompts, includeCustomFolders: false)
    }

    var ungroupedComponentPrompts: [Prompt] {
        availableComponentPrompts.filter { normalizeFolderName($0.folder).isEmpty }
    }

    var selectedPrompt: Prompt? {
        prompts.first(where: { $0.id == selectedPromptID })
    }

    var resolvedDraftContent: String {
        switch draft.kind {
        case .plain:
            return draft.content
        case .composite:
            return prompts
                .filter { draft.componentPromptIDs.contains($0.id) }
                .sorted { lhs, rhs in
                    guard let lhsIndex = draft.componentPromptIDs.firstIndex(of: lhs.id),
                          let rhsIndex = draft.componentPromptIDs.firstIndex(of: rhs.id) else {
                        return lhs.sortOrder < rhs.sortOrder
                    }
                    return lhsIndex < rhsIndex
                }
                .map(\.content)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n\n")
        }
    }

    func toggleCompositePrompt(_ promptID: Int64, enabled: Bool) {
        if enabled {
            if !draft.componentPromptIDs.contains(promptID) {
                draft.componentPromptIDs.append(promptID)
            }
        } else {
            draft.componentPromptIDs.removeAll { $0 == promptID }
        }
    }

    func startCreatingFolder() {
        let folder = nextUntitledFolderName()
        insertFolder(named: folder, after: selectedPrompt?.folder)
        expandedPromptFolders.insert(folder)
        expandedCompositeFolders.insert(folder)
        draft.folder = folder
        renamingPromptID = nil
        pendingPromptTitle = ""
        renamingFolderName = folder
        pendingFolderTitle = folder
        statusMessage = "已创建文件夹"
    }

    func startCreatingPrompt() {
        startCreatingPrompt(after: selectedPromptID, in: selectedPrompt?.folder)
    }

    func startCreatingPrompt(after anchorID: Int64? = nil, in folder: String?) {
        let normalizedFolder = normalizeFolderName(folder ?? "")
        let draftToSave = PromptDraft(
            id: nil,
            title: nextUntitledPromptName(),
            folder: normalizedFolder,
            aliases: "",
            content: "",
            kind: .plain,
            componentPromptIDs: []
        )
        do {
            let savedID = try store.savePrompt(draftToSave)
            reload()
            if let createdIndex = prompts.firstIndex(where: { $0.id == savedID }) {
                var reordered = prompts
                let created = reordered.remove(at: createdIndex)
                let insertionIndex = insertionIndex(for: normalizedFolder, after: anchorID, in: reordered)
                reordered.insert(created, at: insertionIndex)
                try store.savePromptOrder(reordered.map(\.id))
                reload()
            }
            if let created = prompts.first(where: { $0.id == savedID }) {
                selectPrompt(created)
                renamingFolderName = nil
                pendingFolderTitle = ""
                renamingPromptID = created.id
                pendingPromptTitle = created.title
            }
            statusMessage = "已新建提示词"
        } catch {
            reload()
            statusMessage = error.localizedDescription
        }
    }

    func deleteFolder(_ folder: String) {
        let normalized = normalizeFolderName(folder)
        guard !normalized.isEmpty else { return }
        do {
            try store.clearFolder(named: normalized)
            customFolders.removeAll { $0 == normalized }
            persistCustomFolders()
            reload()
            statusMessage = "已删除文件夹，原有提示词已移到文件夹外"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func togglePromptFolder(_ folder: String) {
        if expandedPromptFolders.contains(folder) {
            expandedPromptFolders.remove(folder)
        } else {
            expandedPromptFolders.insert(folder)
        }
    }

    func toggleCompositeFolder(_ folder: String) {
        if expandedCompositeFolders.contains(folder) {
            expandedCompositeFolders.remove(folder)
        } else {
            expandedCompositeFolders.insert(folder)
        }
    }

    var movableFolders: [String] {
        customFolders.filter { !$0.isEmpty }
    }

    private func saveAllowedApp(bundleID: String, displayName: String) throws {
        try store.saveAllowedApp(bundleID: bundleID, displayName: displayName, enabled: true)
        newBundleID = ""
        newDisplayName = ""
        reload()
        reloadAppCandidates()
        statusMessage = "已加入允许列表"
    }

    private func uniqueCopyTitle(basedOn title: String) -> String {
        let existingTitles = Set(
            prompts.map {
                $0.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            }
        )

        let base = "\(title) 副本"
        var candidate = base
        var index = 2

        while existingTitles.contains(
            candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        ) {
            candidate = "\(base) \(index)"
            index += 1
        }
        return candidate
    }

    private func copyToPasteboard(_ text: String, successMessage: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        statusMessage = successMessage
    }

    private func runningApplications() -> [AppCandidate] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard !app.isTerminated,
                  let bundleID = app.bundleIdentifier,
                  let displayName = app.localizedName else {
                return nil
            }
            return AppCandidate(bundleID: bundleID, displayName: displayName)
        }
    }

    private func installedApplications() -> [AppCandidate] {
        applicationSearchRoots()
            .flatMap(scanApplicationURLs)
            .compactMap(appCandidate(from:))
    }

    private func applicationSearchRoots() -> [URL] {
        var roots = [URL(fileURLWithPath: "/Applications", isDirectory: true)]
        let userApplications = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        if FileManager.default.fileExists(atPath: userApplications.path) {
            roots.append(userApplications)
        }
        return roots
    }

    private func scanApplicationURLs(in root: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var applicationURLs: [URL] = []
        while let url = enumerator.nextObject() as? URL {
            guard url.pathExtension == "app" else { continue }
            applicationURLs.append(url)
            enumerator.skipDescendants()
        }
        return applicationURLs
    }

    private func appCandidate(from appURL: URL) -> AppCandidate? {
        guard let bundle = Bundle(url: appURL),
              let bundleID = bundle.bundleIdentifier else {
            return nil
        }

        let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: kCFBundleNameKey as String) as? String)
            ?? appURL.deletingPathExtension().lastPathComponent

        return AppCandidate(bundleID: bundleID, displayName: displayName)
    }

    private func groupedSections(from source: [Prompt], includeCustomFolders: Bool) -> [PromptFolderSection] {
        var orderedFolders: [String] = []
        var grouped: [String: [Prompt]] = [:]

        for prompt in source {
            let folder = normalizeFolderName(prompt.folder)
            guard !folder.isEmpty else { continue }
            grouped[folder, default: []].append(prompt)
        }

        if includeCustomFolders {
            for folder in customFolders where grouped[folder] != nil || !orderedFolders.contains(folder) {
                orderedFolders.append(folder)
                if grouped[folder] == nil {
                    grouped[folder] = []
                }
            }
            for prompt in source {
                let folder = normalizeFolderName(prompt.folder)
                guard !folder.isEmpty, !orderedFolders.contains(folder) else { continue }
                orderedFolders.append(folder)
            }
        } else {
            for prompt in source {
                let folder = normalizeFolderName(prompt.folder)
                guard !folder.isEmpty, !orderedFolders.contains(folder) else { continue }
                orderedFolders.append(folder)
            }
        }

        return orderedFolders.map { folder in
            PromptFolderSection(folder: folder, prompts: grouped[folder] ?? [])
        }
    }

    private func syncExpandedFolders() {
        let folders = Set((prompts.map { normalizeFolderName($0.folder) } + customFolders).filter { !$0.isEmpty })
        expandedPromptFolders.formUnion(folders)
        expandedCompositeFolders.formUnion(folders)
        expandedPromptFolders = expandedPromptFolders.intersection(folders)
        expandedCompositeFolders = expandedCompositeFolders.intersection(folders)
        if expandedPromptFolders.isEmpty, !folders.isEmpty {
            expandedPromptFolders = folders
        }
        if expandedCompositeFolders.isEmpty, !folders.isEmpty {
            expandedCompositeFolders = folders
        }
    }

    private func syncFolderOrdering() {
        var merged = customFolders
        for prompt in prompts {
            let folder = normalizeFolderName(prompt.folder)
            guard !folder.isEmpty, !merged.contains(folder) else { continue }
            merged.append(folder)
        }
        if merged != customFolders {
            customFolders = merged
            persistCustomFolders()
        }
    }

    private func normalizeFolderName(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func nextSelectionID(afterDeleting id: Int64) -> Int64? {
        guard let index = prompts.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        if prompts.indices.contains(index + 1) {
            return prompts[index + 1].id
        }
        if prompts.indices.contains(index - 1) {
            return prompts[index - 1].id
        }
        return nil
    }

    private func insertionIndex(for folder: String, after anchorID: Int64?, in source: [Prompt]) -> Int {
        let normalizedFolder = normalizeFolderName(folder)

        if let anchorID,
           let anchorIndex = source.firstIndex(where: {
               $0.id == anchorID && normalizeFolderName($0.folder) == normalizedFolder
           }) {
            return anchorIndex + 1
        }

        let folderIndices = source.indices.filter {
            normalizeFolderName(source[$0].folder) == normalizedFolder
        }
        if let lastIndex = folderIndices.last {
            return lastIndex + 1
        }

        return source.count
    }

    private func insertFolder(named folder: String, after anchorFolder: String?) {
        let normalizedFolder = normalizeFolderName(folder)
        guard !normalizedFolder.isEmpty else { return }
        guard !customFolders.contains(normalizedFolder) else { return }

        let anchor = normalizeFolderName(anchorFolder ?? "")
        if anchor.isEmpty || !customFolders.contains(anchor) {
            customFolders.append(normalizedFolder)
        } else if let anchorIndex = customFolders.firstIndex(of: anchor) {
            customFolders.insert(normalizedFolder, at: anchorIndex + 1)
        } else {
            customFolders.append(normalizedFolder)
        }
        persistCustomFolders()
    }

    private func nextUntitledFolderName() -> String {
        let existing = Set((prompts.map { normalizeFolderName($0.folder) } + customFolders).filter { !$0.isEmpty })
        return nextUntitledName(base: "未命名文件夹", existing: existing)
    }

    private func nextUntitledPromptName() -> String {
        let existing = Set(prompts.map { $0.title.trimmingCharacters(in: .whitespacesAndNewlines) })
        return nextUntitledName(base: "未命名提示词", existing: existing)
    }

    private func nextUntitledName(base: String, existing: Set<String>) -> String {
        if !existing.contains(base) { return base }
        var index = 2
        while existing.contains("\(base) \(index)") {
            index += 1
        }
        return "\(base) \(index)"
    }

    private func loadCustomFolders() {
        let raw = UserDefaults.standard.array(forKey: customFoldersKey) as? [String] ?? []
        customFolders = raw
            .map { normalizeFolderName($0) }
            .filter { !$0.isEmpty }
    }

    private func persistCustomFolders() {
        UserDefaults.standard.set(customFolders, forKey: customFoldersKey)
    }
}

struct SettingsRootView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var section: SettingsSection = .prompts
    @State private var contentMode: ContentMode = .preview

    var body: some View {
        VStack(spacing: 0) {
            topBar

            Group {
                switch section {
                case .prompts:
                    promptWorkspace
                case .apps:
                    appWorkspace
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(SettingsChrome.Palette.background)
        .frame(minWidth: SettingsChrome.Metrics.minWindowWidth, minHeight: SettingsChrome.Metrics.minWindowHeight)
        .onChange(of: viewModel.selectedPromptID) { _, newValue in
            let prompt = viewModel.prompts.first(where: { $0.id == newValue })
            viewModel.selectPrompt(prompt)
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Fast Prompt")
                .font(.system(size: 15, weight: .semibold))

            Picker("", selection: $section) {
                ForEach(SettingsSection.allCases) { item in
                    Label(item.title, systemImage: item.icon)
                        .tag(item)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 220)

            Spacer()

            if !viewModel.statusMessage.isEmpty {
                Text(viewModel.statusMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(SettingsChrome.Palette.secondaryText)
                    .lineLimit(1)
            }

            if section == .prompts {
                Button("保存") {
                    viewModel.savePrompt()
                }
            } else {
                Button("刷新") {
                    viewModel.reloadAppCandidates()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(SettingsChrome.Palette.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(SettingsChrome.Palette.divider)
                .frame(height: 1)
        }
    }

    private var promptWorkspace: some View {
        HSplitView {
            promptListPane
            promptEditorPane
        }
    }

    private var promptListPane: some View {
        Group {
            if viewModel.prompts.isEmpty {
                EmptyStateLabel(text: "还没有提示词，先在右侧写一条。")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
                    .contextMenu {
                        Button("新建") {
                            viewModel.newPrompt()
                        }
                    }
            } else {
                List(selection: $viewModel.selectedPromptID) {
                    ForEach(viewModel.ungroupedPrompts) { prompt in
                        PromptRowView(
                            prompt: prompt,
                            onNew: { viewModel.startCreatingPrompt(after: prompt.id, in: nil) },
                            isRenaming: viewModel.renamingPromptID == prompt.id,
                            pendingTitle: $viewModel.pendingPromptTitle,
                            onBeginRename: { viewModel.startRenamingPrompt(prompt) },
                            onCommitRename: { viewModel.commitRenamingPrompt(prompt) },
                            onCancelRename: { viewModel.cancelRenamingPrompt() },
                            onCopyTitle: { viewModel.copyPromptTitle(prompt) },
                            onCopyAliases: { viewModel.copyPromptAliases(prompt) },
                            onCopyContent: { viewModel.copyPromptContent(prompt) },
                            moveTargets: viewModel.movableFolders.filter { $0 != prompt.folder.trimmingCharacters(in: .whitespacesAndNewlines) },
                            onMoveToFolder: { viewModel.movePromptToFolder(draggedID: prompt.id, folder: $0) },
                            onDuplicate: { viewModel.duplicatePrompt(prompt) },
                            onDelete: { viewModel.deletePrompt(prompt) }
                        )
                        .tag(prompt.id)
                    }

                    ForEach(viewModel.promptFolderSections) { section in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { viewModel.expandedPromptFolders.contains(section.folder) },
                                set: { isExpanded in
                                    if isExpanded {
                                        viewModel.expandedPromptFolders.insert(section.folder)
                                    } else {
                                        viewModel.expandedPromptFolders.remove(section.folder)
                                    }
                                }
                            )
                        ) {
                            ForEach(section.prompts) { prompt in
                                PromptRowView(
                                    prompt: prompt,
                                    onNew: { viewModel.startCreatingPrompt(after: prompt.id, in: section.folder) },
                                    isRenaming: viewModel.renamingPromptID == prompt.id,
                                    pendingTitle: $viewModel.pendingPromptTitle,
                                    onBeginRename: { viewModel.startRenamingPrompt(prompt) },
                                    onCommitRename: { viewModel.commitRenamingPrompt(prompt) },
                                    onCancelRename: { viewModel.cancelRenamingPrompt() },
                                    onCopyTitle: { viewModel.copyPromptTitle(prompt) },
                                    onCopyAliases: { viewModel.copyPromptAliases(prompt) },
                                    onCopyContent: { viewModel.copyPromptContent(prompt) },
                                    moveTargets: viewModel.movableFolders.filter { $0 != prompt.folder.trimmingCharacters(in: .whitespacesAndNewlines) },
                                    onMoveToFolder: { viewModel.movePromptToFolder(draggedID: prompt.id, folder: $0) },
                                    onDuplicate: { viewModel.duplicatePrompt(prompt) },
                                    onDelete: { viewModel.deletePrompt(prompt) }
                                )
                                .tag(prompt.id)
                            }
                        } label: {
                            FolderHeaderView(
                                folder: section.folder,
                                count: section.prompts.count,
                                isRenaming: viewModel.renamingFolderName == section.folder,
                                pendingTitle: $viewModel.pendingFolderTitle,
                                onCommitRename: { viewModel.commitRenamingFolder(section.folder) },
                                onCancelRename: { viewModel.cancelRenamingFolder() }
                            )
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("新建提示词") {
                                    viewModel.startCreatingPrompt(after: nil, in: section.folder)
                                }
                                Button("重命名文件夹") {
                                    viewModel.startRenamingFolder(section.folder)
                                }
                                Divider()
                                Button("删除文件夹", role: .destructive) {
                                    viewModel.deleteFolder(section.folder)
                                }
                            }
                        }
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: false))
                .contentShape(Rectangle())
                .contextMenu {
                    Button("新建") {
                        viewModel.startCreatingPrompt()
                    }
                    Button("新建文件夹") {
                        viewModel.startCreatingFolder()
                    }
                }
            }
        }
        .frame(minWidth: 220, idealWidth: SettingsChrome.Metrics.sidebarWidth, maxWidth: 420, maxHeight: .infinity)
    }

    private var promptEditorPane: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    alignedFieldRow(title: "标题") {
                        TextField("例如：解释一段 Swift 报错", text: $viewModel.draft.title)
                            .textFieldStyle(.roundedBorder)
                    }

                    alignedFieldRow(title: "类型") {
                        Picker("", selection: $viewModel.draft.kind) {
                            ForEach(PromptKind.allCases, id: \.self) { kind in
                                Text(kind.title).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 180, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    alignedFieldRow(title: "别名") {
                        TextField("例如：swift, 编译器", text: $viewModel.draft.aliases)
                            .textFieldStyle(.roundedBorder)
                    }

                    alignedFieldRow(title: "文件夹") {
                        TextField("留空表示文件夹外", text: $viewModel.draft.folder)
                            .textFieldStyle(.roundedBorder)
                    }

                    if viewModel.draft.kind == .composite {
                        alignedFieldSection(title: "组合") {
                            VStack(alignment: .leading, spacing: 10) {
                                if !viewModel.ungroupedComponentPrompts.isEmpty {
                                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], alignment: .leading, spacing: 10) {
                                        ForEach(viewModel.ungroupedComponentPrompts) { prompt in
                                            Toggle(
                                                isOn: Binding(
                                                    get: { viewModel.draft.componentPromptIDs.contains(prompt.id) },
                                                    set: { viewModel.toggleCompositePrompt(prompt.id, enabled: $0) }
                                                )
                                            ) {
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(prompt.title)
                                                        .font(.system(size: 13, weight: .medium))
                                                        .lineLimit(1)
                                                }
                                            }
                                            .toggleStyle(.checkbox)
                                            .padding(10)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: SettingsChrome.Metrics.fieldCornerRadius, style: .continuous)
                                                    .stroke(SettingsChrome.Palette.border, lineWidth: 1)
                                            )
                                        }
                                    }
                                }

                                ForEach(viewModel.componentFolderSections) { section in
                                    DisclosureGroup(
                                        isExpanded: Binding(
                                            get: { viewModel.expandedCompositeFolders.contains(section.folder) },
                                            set: { isExpanded in
                                                if isExpanded {
                                                    viewModel.expandedCompositeFolders.insert(section.folder)
                                                } else {
                                                    viewModel.expandedCompositeFolders.remove(section.folder)
                                                }
                                            }
                                        )
                                    ) {
                                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], alignment: .leading, spacing: 10) {
                                            ForEach(section.prompts) { prompt in
                                                Toggle(
                                                    isOn: Binding(
                                                        get: { viewModel.draft.componentPromptIDs.contains(prompt.id) },
                                                        set: { viewModel.toggleCompositePrompt(prompt.id, enabled: $0) }
                                                    )
                                                ) {
                                                    VStack(alignment: .leading, spacing: 2) {
                                                        Text(prompt.title)
                                                            .font(.system(size: 13, weight: .medium))
                                                            .lineLimit(1)
                                                    }
                                                }
                                                .toggleStyle(.checkbox)
                                                .padding(10)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: SettingsChrome.Metrics.fieldCornerRadius, style: .continuous)
                                                        .stroke(SettingsChrome.Palette.border, lineWidth: 1)
                                                )
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: "folder")
                                                .foregroundStyle(SettingsChrome.Palette.secondaryText)
                                            Text(section.folder)
                                                .font(.system(size: 13, weight: .semibold))
                                            Spacer()
                                            Text("\(section.prompts.count)")
                                                .font(.system(size: 12))
                                                .foregroundStyle(SettingsChrome.Palette.secondaryText)
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        alignedFieldRow(title: "内容") {
                            Picker("", selection: $contentMode) {
                                Text("编辑").tag(ContentMode.edit)
                                Text("预览").tag(ContentMode.preview)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 160, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        let editorHeight = max(320, proxy.size.height - 240)

                        if contentMode == .edit, viewModel.draft.kind == .plain {
                            PlainTextEditor(text: $viewModel.draft.content)
                                .frame(minHeight: editorHeight)
                                .overlay(
                                    RoundedRectangle(cornerRadius: SettingsChrome.Metrics.fieldCornerRadius, style: .continuous)
                                        .stroke(SettingsChrome.Palette.border, lineWidth: 1)
                                )
                        } else if contentMode == .edit, viewModel.draft.kind == .composite {
                            ScrollView {
                                Text(viewModel.resolvedDraftContent.isEmpty ? "至少选择 2 条提示词后，这里会显示组合结果。" : viewModel.resolvedDraftContent)
                                    .font(.system(size: 13))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                            }
                            .frame(minHeight: editorHeight)
                            .overlay(
                                RoundedRectangle(cornerRadius: SettingsChrome.Metrics.fieldCornerRadius, style: .continuous)
                                    .stroke(SettingsChrome.Palette.border, lineWidth: 1)
                            )
                        } else {
                            MarkdownPreview(html: MarkdownPreviewRenderer.renderHTML(from: viewModel.resolvedDraftContent))
                                .frame(minHeight: editorHeight)
                                .overlay(
                                    RoundedRectangle(cornerRadius: SettingsChrome.Metrics.fieldCornerRadius, style: .continuous)
                                        .stroke(SettingsChrome.Palette.border, lineWidth: 1)
                                )
                        }
                    }

                    HStack {
                        Spacer()
                        if viewModel.draft.id == nil {
                            Text("未保存草稿")
                                .font(.system(size: 12))
                                .foregroundStyle(SettingsChrome.Palette.secondaryText)
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: SettingsLayout.editorReadableWidth, alignment: .leading)
                .frame(minHeight: proxy.size.height, alignment: .top)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var appWorkspace: some View {
        HSplitView {
            Form {
                Section("快速加入") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("可选 App", selection: $viewModel.selectedAppCandidateID) {
                            ForEach(viewModel.appCandidates) { app in
                                Text("\(app.displayName) · \(app.bundleID)")
                                    .tag(app.bundleID)
                            }
                        }

                        HStack {
                            Button("加入所选 App") {
                                viewModel.addSelectedAppCandidate()
                            }

                            Button("使用当前前台 App") {
                                viewModel.addFrontmostApp()
                            }
                        }
                    }
                }

                Section("手动添加") {
                    TextField("Bundle ID，例如 com.apple.Safari", text: $viewModel.newBundleID)
                        .textFieldStyle(.roundedBorder)

                    TextField("显示名称，可选", text: $viewModel.newDisplayName)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Button("添加") {
                            viewModel.addAllowedApp()
                        }
                        Spacer()
                    }
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 300, idealWidth: 340, maxWidth: 420, maxHeight: .infinity)

            Group {
                if viewModel.allowedApps.isEmpty {
                    EmptyStateLabel(text: "当前还没有允许的应用。")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    List {
                        ForEach(viewModel.allowedApps) { app in
                            AllowedAppRowView(
                                app: app,
                                onToggle: { viewModel.toggleAllowedApp(app, enabled: $0) },
                                onDelete: { viewModel.deleteAllowedApp(app) },
                                onCopyBundleID: { viewModel.copyAllowedAppBundleID(app) }
                            )
                        }
                    }
                    .listStyle(.inset(alternatesRowBackgrounds: false))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func fieldBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SettingsChrome.Palette.tertiaryText)
            content()
        }
    }

    private func alignedFieldRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SettingsChrome.Palette.tertiaryText)
                .frame(width: 52, alignment: .leading)

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func alignedFieldSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SettingsChrome.Palette.tertiaryText)
                .frame(width: 52, alignment: .leading)
                .padding(.top, 6)

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

}

private enum ContentMode: Hashable {
    case edit
    case preview
}

private enum SettingsLayout {
    static let editorReadableWidth: CGFloat = 860
}

struct PromptFolderSection: Identifiable {
    let folder: String
    let prompts: [Prompt]

    var id: String { folder }
}

private struct PromptRowView: View {
    let prompt: Prompt
    let onNew: () -> Void
    let isRenaming: Bool
    @Binding var pendingTitle: String
    let onBeginRename: () -> Void
    let onCommitRename: () -> Void
    let onCancelRename: () -> Void
    let onCopyTitle: () -> Void
    let onCopyAliases: () -> Void
    let onCopyContent: () -> Void
    let moveTargets: [String]
    let onMoveToFolder: (String) -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    @FocusState private var isRenameFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            if isRenaming {
                TextField("", text: $pendingTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($isRenameFocused)
                    .onSubmit(onCommitRename)
                    .onAppear { isRenameFocused = true }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text(prompt.title)
                        .font(.system(size: 14, weight: .regular))
                        .lineLimit(1)

                    if !prompt.aliases.isEmpty {
                        Text(prompt.aliases)
                            .font(.system(size: 12))
                            .foregroundStyle(SettingsChrome.Palette.secondaryText)
                            .lineLimit(1)
                    }
                }
            }
            Spacer()
            if isRenaming {
                Button("取消", role: .cancel, action: onCancelRename)
                    .buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .padding(.vertical, 2)
        .contextMenu {
            Button("新建") { onNew() }
            Button("重命名标题") { onBeginRename() }
            Menu("移动到") {
                Button("移出文件夹") { onMoveToFolder("") }
                ForEach(moveTargets, id: \.self) { folder in
                    Button(folder) { onMoveToFolder(folder) }
                }
            }
            Divider()
            Button("生成副本") { onDuplicate() }
            Button("删除", role: .destructive) { onDelete() }
        }
    }

}

private struct FolderHeaderView: View {
    let folder: String
    let count: Int
    let isRenaming: Bool
    @Binding var pendingTitle: String
    let onCommitRename: () -> Void
    let onCancelRename: () -> Void
    @FocusState private var isRenameFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder")
                .foregroundStyle(SettingsChrome.Palette.secondaryText)
            if isRenaming {
                TextField("", text: $pendingTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($isRenameFocused)
                    .onSubmit(onCommitRename)
                    .onAppear { isRenameFocused = true }
            } else {
                Text(folder)
                    .font(.system(size: 13, weight: .semibold))
            }
            Spacer()
            if isRenaming {
                Button("取消", role: .cancel, action: onCancelRename)
                    .buttonStyle(.borderless)
            } else {
                Text("\(count)")
                    .font(.system(size: 12))
                    .foregroundStyle(SettingsChrome.Palette.secondaryText)
            }
        }
    }
}

private struct MarkdownPreview: NSViewRepresentable {
    let html: String

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        webView.loadHTMLString(html, baseURL: nil)
    }
}

private struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false

        let textView = ShortcutTextView()
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.usesFindBar = true
        textView.font = .systemFont(ofSize: 13)
        textView.textColor = .labelColor
        textView.backgroundColor = .clear
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.delegate = context.coordinator
        textView.string = text

        scrollView.documentView = textView
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = context.coordinator.textView else { return }
        if textView.string != text {
            textView.string = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        @Binding var text: String
        weak var textView: NSTextView?

        init(text: Binding<String>) {
            self._text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            text = textView.string
        }
    }
}

private final class ShortcutTextView: NSTextView {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown else {
            return super.performKeyEquivalent(with: event)
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }

        switch key {
        case "a":
            selectAll(nil)
            return true
        case "c":
            copy(nil)
            return true
        case "v":
            paste(nil)
            return true
        case "x":
            cut(nil)
            return true
        case "z":
            if flags.contains(.shift) {
                undoManager?.redo()
            } else {
                undoManager?.undo()
            }
            return true
        default:
            return super.performKeyEquivalent(with: event)
        }
    }
}

private struct AllowedAppRowView: View {
    let app: AllowedApp
    let onToggle: (Bool) -> Void
    let onDelete: () -> Void
    let onCopyBundleID: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Toggle("", isOn: Binding(get: { app.enabled }, set: { onToggle($0) }))
                .labelsHidden()
                .toggleStyle(.switch)

            VStack(alignment: .leading, spacing: 4) {
                Text(app.displayName)
                    .font(.system(size: 14, weight: .semibold))
                Text(app.bundleID)
                    .font(.system(size: 12))
                    .foregroundStyle(SettingsChrome.Palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer()

            Button("移除") {
                onDelete()
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button(app.enabled ? "停用" : "启用") {
                onToggle(!app.enabled)
            }
            Button("复制 Bundle ID") {
                onCopyBundleID()
            }
            Divider()
            Button("移除", role: .destructive) {
                onDelete()
            }
        }
    }
}

private struct EmptyStateLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(SettingsChrome.Palette.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
    }
}
