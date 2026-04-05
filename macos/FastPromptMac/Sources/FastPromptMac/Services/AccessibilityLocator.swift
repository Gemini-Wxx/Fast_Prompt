@preconcurrency import ApplicationServices
import Cocoa
import Foundation

@MainActor
final class AccessibilityLocator {
    func requestTrust(prompt: Bool) -> Bool {
        if prompt {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
        return AXIsProcessTrusted()
    }

    func preferredPanelFrame(panelSize: CGSize) -> NSRect {
        if let caretRect = caretRect() {
            return panelFrame(anchoredTo: caretRect, panelSize: panelSize, xStrategy: .caret)
        }
        if let focusedElementRect = focusedElementRect() {
            return panelFrame(anchoredTo: focusedElementRect, panelSize: panelSize, xStrategy: .input)
        }
        if let focusedWindow = focusedWindowRect() {
            let fallback = CGRect(
                x: focusedWindow.minX + 24,
                y: focusedWindow.maxY - panelSize.height - 24,
                width: panelSize.width,
                height: panelSize.height
            )
            return clampToScreen(fallback)
        }

        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let topCentered = CGRect(
            x: screen.midX - panelSize.width / 2,
            y: screen.maxY - panelSize.height - 48,
            width: panelSize.width,
            height: panelSize.height
        )
        return clampToScreen(topCentered)
    }

    func centeredPanelFrame(panelSize: CGSize) -> NSRect {
        if let focusedWindow = focusedWindowRect() {
            let targetScreen = screen(containing: CGPoint(x: focusedWindow.midX, y: focusedWindow.midY))
                ?? NSScreen.main?.visibleFrame
                ?? focusedWindow
            return centeredRect(in: focusedWindow, panelSize: panelSize, screenFrame: targetScreen)
        }

        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return centeredRect(in: screen, panelSize: panelSize, screenFrame: screen)
    }

    private func caretRect() -> CGRect? {
        let systemWide = AXUIElementCreateSystemWide()
        guard let focusedElement = copyElement(systemWide, attribute: kAXFocusedUIElementAttribute as CFString) else {
            return nil
        }

        guard let selectedRangeValue = copyValue(focusedElement, attribute: kAXSelectedTextRangeAttribute as CFString) else {
            return nil
        }

        var range = CFRange()
        guard AXValueGetType(selectedRangeValue) == .cfRange,
              AXValueGetValue(selectedRangeValue, .cfRange, &range) else {
            return nil
        }

        var boundsRef: CFTypeRef?
        let error = AXUIElementCopyParameterizedAttributeValue(
            focusedElement,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            selectedRangeValue,
            &boundsRef
        )
        guard error == .success,
              let boundsValue = boundsRef,
              CFGetTypeID(boundsValue) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = unsafeDowncast(boundsValue, to: AXValue.self)
        var rect = CGRect.zero
        guard AXValueGetType(axValue) == .cgRect,
              AXValueGetValue(axValue, .cgRect, &rect) else {
            return nil
        }
        return convertAXRectToCocoaCoordinates(rect)
    }

    private func focusedElementRect() -> CGRect? {
        let systemWide = AXUIElementCreateSystemWide()
        guard let focusedElement = copyElement(systemWide, attribute: kAXFocusedUIElementAttribute as CFString) else {
            return nil
        }

        guard let positionValue = copyValue(focusedElement, attribute: kAXPositionAttribute as CFString),
              let sizeValue = copyValue(focusedElement, attribute: kAXSizeAttribute as CFString) else {
            return nil
        }

        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetType(positionValue) == .cgPoint,
              AXValueGetValue(positionValue, .cgPoint, &origin),
              AXValueGetType(sizeValue) == .cgSize,
              AXValueGetValue(sizeValue, .cgSize, &size),
              size.width > 0,
              size.height > 0 else {
            return nil
        }
        return convertAXRectToCocoaCoordinates(CGRect(origin: origin, size: size))
    }

    private func focusedWindowRect() -> CGRect? {
        let systemWide = AXUIElementCreateSystemWide()
        guard let focusedWindow = copyElement(systemWide, attribute: kAXFocusedWindowAttribute as CFString) else {
            return nil
        }

        guard let positionValue = copyValue(focusedWindow, attribute: kAXPositionAttribute as CFString),
              let sizeValue = copyValue(focusedWindow, attribute: kAXSizeAttribute as CFString) else {
            return nil
        }

        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetType(positionValue) == .cgPoint,
              AXValueGetValue(positionValue, .cgPoint, &origin),
              AXValueGetType(sizeValue) == .cgSize,
              AXValueGetValue(sizeValue, .cgSize, &size) else {
            return nil
        }
        return convertAXRectToCocoaCoordinates(CGRect(origin: origin, size: size))
    }

    private func panelFrame(anchoredTo rect: CGRect, panelSize: CGSize, xStrategy: AnchorXStrategy) -> NSRect {
        let screenRect = screen(containing: CGPoint(x: rect.midX, y: rect.midY))
            ?? NSScreen.main?.visibleFrame
            ?? rect

        let preferredAboveY = rect.maxY + 10
        let fallbackBelowY = rect.minY - panelSize.height - 10
        let y: CGFloat
        if preferredAboveY + panelSize.height <= screenRect.maxY - 8 {
            y = preferredAboveY
        } else {
            y = max(fallbackBelowY, screenRect.minY + 8)
        }

        let preferredX: CGFloat
        switch xStrategy {
        case .caret:
            preferredX = rect.minX - 18
        case .input:
            preferredX = rect.minX + 8
        }

        return clampToScreen(
            CGRect(
                x: preferredX,
                y: y,
                width: panelSize.width,
                height: panelSize.height
            )
        )
    }

    private func clampToScreen(_ rect: CGRect) -> NSRect {
        let screen = screen(containing: rect.origin) ?? NSScreen.main?.visibleFrame ?? rect
        let x = min(max(rect.origin.x, screen.minX + 8), screen.maxX - rect.width - 8)
        let y = min(max(rect.origin.y, screen.minY + 8), screen.maxY - rect.height - 8)
        return NSRect(x: x, y: y, width: rect.width, height: rect.height)
    }

    private func screen(containing point: CGPoint) -> CGRect? {
        NSScreen.screens
            .map(\.visibleFrame)
            .first(where: { $0.contains(point) })
    }

    private func convertAXRectToCocoaCoordinates(_ rect: CGRect) -> CGRect {
        guard let screen = screenForAXRect(rect) else {
            return rect
        }
        return cocoaRectFromAXRect(rect, in: screen.frame)
    }

    private func screenForAXRect(_ rect: CGRect) -> NSScreen? {
        NSScreen.screens.first { screen in
            let converted = cocoaRectFromAXRect(rect, in: screen.frame)
            return screen.frame.intersects(converted.insetBy(dx: -2, dy: -2))
        }
    }

    private func copyElement(_ element: AXUIElement, attribute: CFString) -> AXUIElement? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard error == .success, let value else {
            return nil
        }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private func copyValue(_ element: AXUIElement, attribute: CFString) -> AXValue? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard error == .success, let value else {
            return nil
        }
        guard CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }
        return unsafeDowncast(value, to: AXValue.self)
    }
}

func cocoaRectFromAXRect(_ rect: CGRect, in screenFrame: CGRect) -> CGRect {
    CGRect(
        x: rect.minX,
        y: screenFrame.maxY - rect.maxY,
        width: rect.width,
        height: rect.height
    )
}

func centeredRect(in rect: CGRect, panelSize: CGSize, screenFrame: CGRect? = nil) -> CGRect {
    let target = CGRect(
        x: rect.midX - panelSize.width / 2,
        y: rect.midY - panelSize.height / 2,
        width: panelSize.width,
        height: panelSize.height
    )

    guard let screenFrame else {
        return target
    }

    let x = min(max(target.origin.x, screenFrame.minX + 8), screenFrame.maxX - panelSize.width - 8)
    let y = min(max(target.origin.y, screenFrame.minY + 8), screenFrame.maxY - panelSize.height - 8)
    return CGRect(x: x, y: y, width: panelSize.width, height: panelSize.height)
}

private enum AnchorXStrategy {
    case caret
    case input
}
