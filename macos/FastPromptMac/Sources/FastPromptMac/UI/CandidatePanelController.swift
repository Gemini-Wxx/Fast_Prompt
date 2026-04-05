import AppKit
import Foundation

private enum CandidatePanelEnv {
    static let fixedWidth = double("FASTPROMPT_PANEL_WIDTH", default: 132)
    static let minWidth = double("FASTPROMPT_PANEL_MIN_WIDTH", default: 132)
    static let maxWidth = double("FASTPROMPT_PANEL_MAX_WIDTH", default: 132)
    static let searchFontSize = double("FASTPROMPT_PANEL_SEARCH_FONT_SIZE", default: 13)
    static let titleFontSize = double("FASTPROMPT_PANEL_TITLE_FONT_SIZE", default: 12)
    static let subtitleFontSize = double("FASTPROMPT_PANEL_SUBTITLE_FONT_SIZE", default: 10)
    static let indexFontSize = double("FASTPROMPT_PANEL_INDEX_FONT_SIZE", default: 10)

    private static func double(_ key: String, default defaultValue: Double) -> CGFloat {
        let raw = ProcessInfo.processInfo.environment[key]
        guard let raw, let value = Double(raw), value > 0 else {
            return defaultValue
        }
        return value
    }
}

@MainActor
final class CandidatePanelController {
    private let panel: FocusablePanel
    private let contentView: CandidatePanelView
    private let locator = AccessibilityLocator()
    private let session: PromptSearchSession
    private let onSelect: (Prompt) -> Void
    private let onCancel: (String) -> Void

    private var localKeyMonitor: Any?

    init(
        catalog: RuntimeCatalog,
        onSelect: @escaping (Prompt) -> Void,
        onCancel: @escaping (String) -> Void
    ) {
        self.session = PromptSearchSession(catalog: catalog)
        self.onSelect = onSelect
        self.onCancel = onCancel
        self.contentView = CandidatePanelView()
        self.panel = FocusablePanel(
            contentRect: NSRect(x: 0, y: 0, width: CandidatePanelEnv.fixedWidth, height: 300),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .modalPanel
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.contentView = contentView

        contentView.onQueryChanged = { [weak self] value in
            self?.session.updateQuery(value)
            self?.render()
        }
        contentView.onRowClicked = { [weak self] index in
            self?.selectShortcut(index)
        }
    }

    func show(query: String, results: [Prompt], selectedIndex: Int) {
        session.activate()
        session.updateQuery(query)
        if selectedIndex > 0 { session.moveSelection(delta: selectedIndex) }
        render(with: results)
        installLocalKeyMonitor()

        let size = contentView.preferredSize
        let frame = locator.centeredPanelFrame(panelSize: size)
        panel.setFrame(NSRect(origin: frame.origin, size: size), display: true)
        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        contentView.focusSearchField()
    }

    func hide() {
        removeLocalKeyMonitor()
        panel.orderOut(nil)
    }

    private func render(with overrideResults: [Prompt]? = nil) {
        let rows = overrideResults ?? session.results
        contentView.update(query: session.query, results: rows, selectedIndex: session.selectedIndex)
    }

    private func installLocalKeyMonitor() {
        guard localKeyMonitor == nil else { return }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            guard event.window === self.panel else { return event }
            return self.handleLocalKeyEvent(event)
        }
    }

    private func removeLocalKeyMonitor() {
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func handleLocalKeyEvent(_ event: NSEvent) -> NSEvent? {
        if contentView.hasMarkedText() {
            return event
        }

        switch event.keyCode {
        case 125:
            session.moveSelection(delta: 1)
            render()
            return nil
        case 126:
            session.moveSelection(delta: -1)
            render()
            return nil
        case 36, 76:
            selectCurrent()
            return nil
        case 51:
            if session.query.isEmpty {
                cancel()
                return nil
            }
        case 53:
            cancel()
            return nil
        default:
            break
        }

        if let digit = digitValue(from: event) {
            selectShortcut(digit - 1)
            return nil
        }

        return event
    }

    private func digitValue(from event: NSEvent) -> Int? {
        guard let characters = event.charactersIgnoringModifiers,
              let value = Int(characters),
              (1...5).contains(value) else {
            return nil
        }
        return value
    }

    private func selectCurrent() {
        guard let prompt = session.selectedPrompt() else {
            cancel()
            return
        }
        hide()
        onSelect(prompt)
    }

    private func selectShortcut(_ index: Int) {
        guard let prompt = session.selectShortcut(index) else { return }
        hide()
        onSelect(prompt)
    }

    private func cancel() {
        hide()
        onCancel(session.query)
    }
}

private final class FocusablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class CandidatePanelView: NSView, NSSearchFieldDelegate {
    var onQueryChanged: ((String) -> Void)?
    var onRowClicked: ((Int) -> Void)?

    private let backgroundView = NSVisualEffectView()
    private let searchField = NSSearchField()
    private let stackView = NSStackView()
    private var rowViews: [CandidateRowView] = []
    private var preferredContentWidth: CGFloat = 240

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        backgroundView.material = .hudWindow
        backgroundView.blendingMode = .behindWindow
        backgroundView.state = .active
        backgroundView.wantsLayer = true
        backgroundView.layer?.cornerRadius = 12
        backgroundView.layer?.masksToBounds = true
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backgroundView)

        searchField.placeholderString = "输入以筛选"
        searchField.font = .systemFont(ofSize: CandidatePanelEnv.searchFontSize + 1)
        searchField.focusRingType = .default
        searchField.controlSize = .regular
        searchField.sendsSearchStringImmediately = true
        searchField.delegate = self
        searchField.translatesAutoresizingMaskIntoConstraints = false

        stackView.orientation = .vertical
        stackView.spacing = 3
        stackView.alignment = .leading
        stackView.distribution = .fillEqually

        let chromeStack = NSStackView(views: [searchField, stackView])
        chromeStack.orientation = .vertical
        chromeStack.spacing = 6
        chromeStack.edgeInsets = NSEdgeInsets(top: 7, left: 4, bottom: 0, right: 4)
        chromeStack.translatesAutoresizingMaskIntoConstraints = false

        backgroundView.addSubview(chromeStack)
        NSLayoutConstraint.activate([
            backgroundView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundView.topAnchor.constraint(equalTo: topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: bottomAnchor),
            chromeStack.leadingAnchor.constraint(equalTo: backgroundView.leadingAnchor),
            chromeStack.trailingAnchor.constraint(equalTo: backgroundView.trailingAnchor),
            chromeStack.topAnchor.constraint(equalTo: backgroundView.topAnchor),
            chromeStack.bottomAnchor.constraint(equalTo: backgroundView.bottomAnchor),
            searchField.heightAnchor.constraint(equalToConstant: 22)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var preferredSize: CGSize {
        let topChromeHeight: CGFloat = 35
        let rowSpacing = stackView.spacing * CGFloat(max(rowViews.count - 1, 0))
        let rowsHeight = max(rowViews.reduce(CGFloat.zero) { $0 + $1.preferredHeight }, 28)
        return CGSize(width: preferredContentWidth, height: topChromeHeight + rowSpacing + rowsHeight)
    }

    func update(query: String, results: [Prompt], selectedIndex: Int) {
        if searchField.stringValue != query {
            searchField.stringValue = query
        }

        stackView.arrangedSubviews.forEach {
            stackView.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        rowViews.removeAll()

        let visibleResults = Array(results.prefix(5))

        if visibleResults.isEmpty {
            let empty = CandidateRowView()
            empty.configure(index: nil, title: "没有匹配项", subtitle: "继续输入缩小范围", selected: false)
            rowViews = [empty]
        } else {
            rowViews = visibleResults.enumerated().map { offset, prompt in
                let row = CandidateRowView()
                row.configure(
                    index: offset + 1,
                    title: prompt.title,
                    subtitle: prompt.aliases,
                    selected: offset == selectedIndex
                )
                row.onClick = { [weak self] in
                    self?.onRowClicked?(offset)
                }
                return row
            }
        }

        preferredContentWidth = measuredPreferredWidth(for: visibleResults)
        rowViews.forEach {
            stackView.addArrangedSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.widthAnchor.constraint(equalTo: stackView.widthAnchor).isActive = true
        }
    }

    func focusSearchField() {
        window?.makeFirstResponder(searchField)
    }

    func hasMarkedText() -> Bool {
        guard let editor = window?.fieldEditor(false, for: searchField) as? NSTextView else {
            return false
        }
        return editor.hasMarkedText()
    }

    func controlTextDidChange(_ obj: Notification) {
        onQueryChanged?(searchField.stringValue)
    }

    private func measuredPreferredWidth(for results: [Prompt]) -> CGFloat {
        if CandidatePanelEnv.fixedWidth > 0 {
            return CandidatePanelEnv.fixedWidth
        }

        let titleFont = NSFont.systemFont(ofSize: CandidatePanelEnv.titleFontSize + 1, weight: .semibold)
        let subtitleFont = NSFont.systemFont(ofSize: CandidatePanelEnv.subtitleFontSize + 1)
        let indexFont = NSFont.monospacedDigitSystemFont(ofSize: CandidatePanelEnv.indexFontSize + 1, weight: .semibold)

        let searchWidth: CGFloat = 116
        let emptyWidth = max(
            textWidth("没有匹配项", font: titleFont),
            textWidth("继续输入缩小范围", font: subtitleFont)
        ) + 56

        let rowWidth = results.prefix(5).enumerated().map { offset, prompt in
            let titleWidth = textWidth(prompt.title, font: titleFont)
            let subtitleWidth = textWidth(prompt.aliases, font: subtitleFont)
            let indexWidth = textWidth("\(offset + 1)", font: indexFont)
            return max(titleWidth, subtitleWidth) + indexWidth + 52
        }.max() ?? emptyWidth

        return min(max(max(searchWidth, rowWidth), CandidatePanelEnv.minWidth), CandidatePanelEnv.maxWidth)
    }

    private func textWidth(_ text: String, font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}

private final class CandidateRowView: NSView {
    var onClick: (() -> Void)?

    private let badge = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private var showsSubtitle = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 6

        badge.font = .monospacedDigitSystemFont(ofSize: CandidatePanelEnv.indexFontSize + 1, weight: .semibold)
        badge.alignment = .right
        badge.textColor = .secondaryLabelColor

        titleLabel.font = .systemFont(ofSize: CandidatePanelEnv.titleFontSize + 1, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail

        subtitleLabel.font = .systemFont(ofSize: CandidatePanelEnv.subtitleFontSize + 1)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.lineBreakMode = .byTruncatingTail

        let textStack = NSStackView(views: [titleLabel, subtitleLabel])
        textStack.orientation = .vertical
        textStack.spacing = 1
        textStack.alignment = .leading

        let rowStack = NSStackView(views: [badge, textStack])
        rowStack.orientation = .horizontal
        rowStack.spacing = 6
        rowStack.alignment = .centerY
        rowStack.edgeInsets = NSEdgeInsets(top: 3, left: 0, bottom: 3, right: 0)
        rowStack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(rowStack)
        NSLayoutConstraint.activate([
            rowStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            rowStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            rowStack.topAnchor.constraint(equalTo: topAnchor),
            rowStack.bottomAnchor.constraint(equalTo: bottomAnchor),
            badge.widthAnchor.constraint(equalToConstant: 10)
        ])

        let click = NSClickGestureRecognizer(target: self, action: #selector(handleClick))
        addGestureRecognizer(click)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(index: Int?, title: String, subtitle: String, selected: Bool) {
        badge.stringValue = index.map(String.init) ?? "·"
        titleLabel.stringValue = title
        subtitleLabel.stringValue = subtitle
        showsSubtitle = !subtitle.isEmpty
        subtitleLabel.isHidden = !showsSubtitle

        layer?.backgroundColor = selected
            ? NSColor.controlAccentColor.withAlphaComponent(0.18).cgColor
            : NSColor.clear.cgColor
        layer?.borderWidth = 1
        layer?.borderColor = selected
            ? NSColor.controlAccentColor.withAlphaComponent(0.42).cgColor
            : NSColor.clear.cgColor
    }

    var preferredHeight: CGFloat {
        showsSubtitle ? 35 : 24
    }

    @objc
    private func handleClick() {
        onClick?()
    }
}
