import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    init(viewModel: SettingsViewModel) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 980, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Fast Prompt 设置"
        window.center()
        window.titleVisibility = .visible
        window.titlebarAppearsTransparent = false
        window.toolbarStyle = .unifiedCompact
        window.isMovableByWindowBackground = false
        window.backgroundColor = SettingsChrome.Palette.background.nsColorValue
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = NSHostingView(
            rootView: SettingsRootView(viewModel: viewModel)
        )
        super.init(window: window)
        shouldCascadeWindows = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showWindowAndActivate() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

private extension Color {
    var nsColorValue: NSColor {
        NSColor(self)
    }
}
