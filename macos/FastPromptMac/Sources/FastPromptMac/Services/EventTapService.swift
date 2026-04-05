import ApplicationServices
import Foundation

final class EventTapService {
    private let engine: CaptureSessionEngine
    private let bundleIDProvider: () -> String?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    init(
        engine: CaptureSessionEngine,
        bundleIDProvider: @escaping () -> String?
    ) {
        self.engine = engine
        self.bundleIDProvider = bundleIDProvider
    }

    func start() -> Bool {
        let mask = (1 << CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else {
                return Unmanaged.passUnretained(event)
            }

            let service = Unmanaged<EventTapService>.fromOpaque(refcon).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                service.reenableTap()
                return nil
            }

            guard type == .keyDown else {
                return Unmanaged.passUnretained(event)
            }

            if event.getIntegerValueField(.eventSourceUserData) == fastPromptSyntheticEventTag {
                return Unmanaged.passUnretained(event)
            }

            let bundleID = service.bundleIDProvider()
            let input = service.sessionInput(from: event)
            let result = service.engine.process(input: input, bundleID: bundleID)

            if !result.commands.isEmpty {
                NotificationCenter.default.post(
                    name: .fastPromptCommands,
                    object: SessionCommandBox(commands: result.commands)
                )
            }

            if result.consumeEvent {
                return nil
            }
            return Unmanaged.passUnretained(event)
        }

        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        )

        guard let eventTap else {
            return false
        }

        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        guard let runLoopSource else {
            return false
        }

        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        return true
    }

    private func reenableTap() {
        guard let eventTap else { return }
        CGEvent.tapEnable(tap: eventTap, enable: true)
    }

    private func sessionInput(from event: CGEvent) -> SessionInput {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags

        // On some Chinese input sources the slash key does not yield "/" in unicode string.
        if keyCode == 44,
           !flags.contains(.maskCommand),
           !flags.contains(.maskControl),
           !flags.contains(.maskAlternate),
           !flags.contains(.maskShift) {
            return .printable("/")
        }

        switch keyCode {
        case 51:
            return .backspace
        case 125:
            return .downArrow
        case 126:
            return .upArrow
        case 36, 76:
            return .enter
        case 53:
            return .escape
        default:
            break
        }

        if flags.contains(.maskCommand) || flags.contains(.maskControl) || flags.contains(.maskAlternate) {
            return .unsupported
        }

        let text = event.unicodeString.trimmingCharacters(in: .newlines)
        guard !text.isEmpty else {
            return .unsupported
        }

        if let value = Int(text), (1...5).contains(value) {
            return .digit(value)
        }

        return .printable(text)
    }
}

extension Notification.Name {
    static let fastPromptCommands = Notification.Name("FastPromptCommandsNotification")
}

private extension CGEvent {
    var unicodeString: String {
        let maxLength = 8
        var buffer = [UniChar](repeating: 0, count: maxLength)
        var actualLength = 0
        keyboardGetUnicodeString(maxStringLength: maxLength, actualStringLength: &actualLength, unicodeString: &buffer)
        guard actualLength > 0 else { return "" }
        return String(utf16CodeUnits: buffer, count: actualLength)
    }
}
