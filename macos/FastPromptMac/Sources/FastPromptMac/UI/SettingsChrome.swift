import AppKit
import SwiftUI

enum SettingsChrome {
    enum Layout {
        static let showsEditorHeader = false
        static let showsPromptRowGlyph = false
        static let usesTintedSidebarBackground = false
        static let usesAccentToolbarFill = false
        static let usesSystemSegmentedControl = true
        static let usesFlatTopBar = true
        static let usesPaneCards = false
        static let usesListRowDividers = true
    }

    enum Metrics {
        static let minWindowWidth: CGFloat = 920
        static let minWindowHeight: CGFloat = 620
        static let toolbarCornerRadius: CGFloat = 12
        static let contentCornerRadius: CGFloat = 12
        static let fieldCornerRadius: CGFloat = 8
        static let sidebarWidth: CGFloat = 300
        static let promptRowSpacing: CGFloat = 0
        static let promptRowCornerRadius: CGFloat = 6
        static let sectionAnimationDuration: Double = 0
        static let pressScale: CGFloat = 1
    }

    enum Palette {
        static let background = Color(nsColor: .windowBackgroundColor)
        static let sidebarBackground = Color(nsColor: .controlBackgroundColor)
        static let contentBackground = Color(nsColor: .controlBackgroundColor)
        static let surfaceBackground = Color(nsColor: .controlBackgroundColor)
        static let fieldBackground = Color.white
        static let border = Color.black.opacity(0.08)
        static let divider = Color.black.opacity(0.06)
        static let subtleFill = Color.black.opacity(0.035)
        static let secondaryText = Color.secondary
        static let tertiaryText = Color.secondary.opacity(0.74)
        static let toolbarText = Color.primary
        static let toolbarSecondaryText = Color.secondary
        static let primaryText = Color.primary
        static let sidebarText = Color.primary
        static let sidebarSecondaryText = Color.secondary
        static let sidebarStroke = Color.black.opacity(0.08)
        static let shadow = Color.black.opacity(0.08)
        static let accentGlow = Color.clear

        static let toolbarBlueStart = NSColor(srgbRed: 0.07, green: 0.39, blue: 0.93, alpha: 1)
        static let toolbarBlueEnd = NSColor(srgbRed: 0.07, green: 0.39, blue: 0.93, alpha: 1)
        static let selectionBlue = NSColor.unemphasizedSelectedContentBackgroundColor
        static let selectionBlueHighlight = NSColor.unemphasizedSelectedContentBackgroundColor
        static let commandPanelBackground = NSColor.windowBackgroundColor
        static let commandPanelSurface = NSColor.controlBackgroundColor
        static let commandPanelStroke = NSColor.black.withAlphaComponent(0.08)

        static var toolbarBlueStartColor: Color { Color(nsColor: toolbarBlueStart) }
        static var toolbarBlueEndColor: Color { Color(nsColor: toolbarBlueEnd) }
        static var selectionBlueColor: Color { Color(nsColor: selectionBlue) }
        static var selectionBlueHighlightColor: Color { Color(nsColor: selectionBlueHighlight) }
        static var promptSelectionGradient: LinearGradient {
            LinearGradient(colors: [selectionBlueColor, selectionBlueColor], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        static var heroGradient: LinearGradient {
            LinearGradient(colors: [toolbarBlueStartColor, toolbarBlueEndColor], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}
