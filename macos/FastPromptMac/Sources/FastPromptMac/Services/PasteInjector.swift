import ApplicationServices
import AppKit
import Foundation

let fastPromptSyntheticEventTag: Int64 = 0x46505431

final class PasteInjector {
    private let keyEventDelay: useconds_t = 12_000
    private let restoreDelay: TimeInterval = 0.15

    func deleteBackward() {
        sendKey(keyCode: 51)
    }

    func typeText(_ text: String) {
        guard !text.isEmpty,
              let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) else {
            return
        }

        let payload = Array(text.utf16)
        keyDown.keyboardSetUnicodeString(stringLength: payload.count, unicodeString: payload)
        keyUp.keyboardSetUnicodeString(stringLength: payload.count, unicodeString: payload)
        tagSyntheticEvent(keyDown)
        tagSyntheticEvent(keyUp)
        keyDown.post(tap: .cghidEventTap)
        usleep(keyEventDelay)
        keyUp.post(tap: .cghidEventTap)
        usleep(keyEventDelay)
    }

    func pasteText(_ text: String) {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot.capture(from: pasteboard)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let injectedChangeCount = pasteboard.changeCount

        sendKey(keyCode: 9, flags: .maskCommand)

        DispatchQueue.main.asyncAfter(deadline: .now() + restoreDelay) {
            guard pasteboard.changeCount == injectedChangeCount else {
                return
            }
            snapshot.restore(to: pasteboard)
        }
    }

    private func sendKey(keyCode: CGKeyCode, flags: CGEventFlags = []) {
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
            return
        }

        keyDown.flags = flags
        keyUp.flags = flags
        tagSyntheticEvent(keyDown)
        tagSyntheticEvent(keyUp)
        keyDown.post(tap: .cghidEventTap)
        usleep(keyEventDelay)
        keyUp.post(tap: .cghidEventTap)
        usleep(keyEventDelay)
    }

    private func tagSyntheticEvent(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: fastPromptSyntheticEventTag)
    }
}

private struct PasteboardSnapshot {
    private struct Item {
        var payloads: [(NSPasteboard.PasteboardType, Data)]
    }

    private let items: [Item]

    static func capture(from pasteboard: NSPasteboard) -> PasteboardSnapshot {
        var items: [Item] = []
        for item in pasteboard.pasteboardItems ?? [] {
            let payloads = item.types.compactMap { type -> (NSPasteboard.PasteboardType, Data)? in
                guard let data = item.data(forType: type) else { return nil }
                return (type, data)
            }
            items.append(Item(payloads: payloads))
        }
        return PasteboardSnapshot(items: items)
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }

        let restoredItems = items.map { item -> NSPasteboardItem in
            let pasteboardItem = NSPasteboardItem()
            for (type, data) in item.payloads {
                pasteboardItem.setData(data, forType: type)
            }
            return pasteboardItem
        }
        pasteboard.writeObjects(restoredItems)
    }
}
