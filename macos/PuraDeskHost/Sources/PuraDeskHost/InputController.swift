import ApplicationServices
import AppKit
import Carbon.HIToolbox
import Foundation

enum InputError: Int32, Error {
    case accessibilityPermissionRequired = 2
    case invalidInput = 3
    case displayUnavailable = 4
    case focusOutsideDisplay = 5
}

struct InputAction: Decodable {
    let kind: String
    let code: String?
    let modifiers: Int?
    let x: Double?
    let y: Double?
    let button: String?
    let count: Int?
    let application: String?
}

struct InputBatch: Decodable {
    let device: UUID
    let display: UInt32
    let identity: String
    let events: [InputAction]
}

final class InputController {
    private var controllingDevice: UUID?
    private var lastClick: (display: UInt32, time: TimeInterval, location: CGPoint)?
    var hasPermission: Bool { AXIsProcessTrusted() }

    @MainActor func perform(_ actions: [InputAction], on display: UInt32, identity: String, device: UUID? = nil) throws {
        guard hasPermission else { throw InputError.accessibilityPermissionRequired }
        let bounds = try displayBounds(display, identity: identity)
        if controllingDevice != device {
            controllingDevice = device
            lastClick = nil
        }
        guard (1...12).contains(actions.count), actions.allSatisfy(Self.valid) else { throw InputError.invalidInput }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        var pointer = CGEvent(source: nil)?.location ?? center
        var typingPID: pid_t?
        for action in actions {
            switch action.kind {
            case "move":
                if !bounds.contains(pointer) { pointer = center }
                pointer = CGPoint(x: pointer.x + (action.x ?? 0), y: pointer.y + (action.y ?? 0))
                pointer.x = min(max(pointer.x, bounds.minX), bounds.maxX - 1)
                pointer.y = min(max(pointer.y, bounds.minY), bounds.maxY - 1)
                postMouse(.mouseMoved, at: pointer, button: .left)
            case "click":
                typingPID = nil
                let right = action.button == "right"
                if !bounds.contains(pointer) {
                    pointer = center
                    postMouse(.mouseMoved, at: pointer, button: .left)
                    continue
                }
                let now = ProcessInfo.processInfo.systemUptime
                let doubleClick = !right && lastClick.map { previous in
                    previous.display == display && now - previous.time <= NSEvent.doubleClickInterval &&
                        abs(previous.location.x - pointer.x) <= 6 && abs(previous.location.y - pointer.y) <= 6
                } == true
                let firstCount = doubleClick ? 2 : 1
                let count = action.count ?? 1
                lastClick = !right && !doubleClick && count == 1 ? (display, now, pointer) : nil
                for index in firstCount..<firstCount + count {
                    let clickCount = min(index, 2)
                    postMouse(right ? .rightMouseDown : .leftMouseDown, at: pointer, button: right ? .right : .left, clicks: clickCount)
                    postMouse(right ? .rightMouseUp : .leftMouseUp, at: pointer, button: right ? .right : .left, clicks: clickCount)
                }
            case "scroll":
                if !bounds.contains(pointer) {
                    pointer = center
                    postMouse(.mouseMoved, at: pointer, button: .left)
                }
                let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                    wheel1: Int32((action.y ?? 0).rounded()), wheel2: Int32((action.x ?? 0).rounded()), wheel3: 0)
                wheel?.location = pointer
                wheel?.post(tap: .cghidEventTap)
            case "key":
                let bits = action.modifiers ?? 0
                if let name = action.code, bits == 2, action.application == nil,
                   Self.spaceShortcuts.contains(name), let code = Self.codes[name] {
                    typingPID = nil
                    guard bounds.contains(pointer), focusedApplication(in: bounds, matching: nil, allowDesktop: true) != nil
                    else { throw InputError.focusOutsideDisplay }
                    for down in [true, false] {
                        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
                        event?.flags = [.maskControl, .maskSecondaryFn]
                        event?.post(tap: .cghidEventTap)
                    }
                    continue
                }
                // One focus check for a short run of plain typing in the same foreground app.
                let plain = action.application == nil && (bits & 30) == 0
                let cached = plain && NSWorkspace.shared.frontmostApplication?.processIdentifier == typingPID ? typingPID : nil
                guard let code = action.code.flatMap({ Self.codes[$0] }),
                      let pid = cached ?? focusedApplication(in: bounds, matching: action.application) else {
                    throw InputError.focusOutsideDisplay
                }
                typingPID = plain ? pid : nil
                let flags = Self.flags(bits)
                for down in [true, false] {
                    let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
                    event?.flags = flags
                    event?.postToPid(pid)
                }
            default:
                throw InputError.invalidInput
            }
        }
    }

    @MainActor private func displayBounds(_ display: UInt32, identity: String) throws -> CGRect {
        guard MirrorDisplay.available().contains(where: { $0.id == display && $0.identity == identity }) else {
            throw InputError.displayUnavailable
        }
        let master = CGDisplayMirrorsDisplay(display)
        let source = master == kCGNullDirectDisplay ? display : master
        guard CGDisplayIsActive(source) != 0 else { throw InputError.displayUnavailable }
        let bounds = CGDisplayBounds(source)
        guard bounds.width > 0, bounds.height > 0 else { throw InputError.displayUnavailable }
        return bounds
    }

    @MainActor private func focusedApplication(in bounds: CGRect, matching bundleID: String?, allowDesktop: Bool = false) -> pid_t? {
        guard let application = NSWorkspace.shared.frontmostApplication,
              bundleID == nil || bundleID == application.bundleIdentifier else { return nil }
        let element = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.15)
        var target: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &target)
        if allowDesktop && (status == .noValue || status == .attributeUnsupported) &&
            (application.bundleIdentifier == "com.apple.finder" || application.bundleIdentifier == "com.apple.dock") {
            return application.processIdentifier
        }
        guard status == .success, let target, CFGetTypeID(target) == AXUIElementGetTypeID() else { return nil }
        let window = target as! AXUIElement
        AXUIElementSetMessagingTimeout(window, 0.15)
        guard let frame = MirrorWindowPlacement.frame(of: window),
              bounds.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return nil }
        return application.processIdentifier
    }

    private func postMouse(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clicks: Int = 0) {
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)
        event?.setIntegerValueField(.mouseEventClickState, value: Int64(clicks))
        event?.post(tap: .cghidEventTap)
    }

    private static func valid(_ event: InputAction) -> Bool {
        switch event.kind {
        case "move", "scroll":
            guard let x = event.x, let y = event.y else { return false }
            return abs(x) <= 360 && abs(y) <= 360
        case "click": return ["left", "right"].contains(event.button) && [1, 2].contains(event.count)
        case "key":
            return event.code.flatMap { codes[$0] } != nil && (0...63).contains(event.modifiers ?? -1) &&
                (event.application?.utf8.count ?? 0) <= 160
        default: return false
        }
    }

    private static func flags(_ bits: Int) -> CGEventFlags {
        let flags: [CGEventFlags] = [.maskShift, .maskControl, .maskAlternate, .maskCommand, .maskSecondaryFn, .maskAlphaShift]
        return flags.enumerated().reduce(into: CGEventFlags()) { result, flag in
            if (bits & (1 << flag.offset)) != 0 { result.insert(flag.element) }
        }
    }

    private static let spaceShortcuts: Set<String> = ["ArrowLeft", "ArrowRight", "ArrowUp"]

    private static let codes: [String: CGKeyCode] = [
        "KeyA": UInt16(kVK_ANSI_A), "KeyB": UInt16(kVK_ANSI_B), "KeyC": UInt16(kVK_ANSI_C),
        "KeyD": UInt16(kVK_ANSI_D), "KeyE": UInt16(kVK_ANSI_E), "KeyF": UInt16(kVK_ANSI_F),
        "KeyG": UInt16(kVK_ANSI_G), "KeyH": UInt16(kVK_ANSI_H), "KeyI": UInt16(kVK_ANSI_I),
        "KeyJ": UInt16(kVK_ANSI_J), "KeyK": UInt16(kVK_ANSI_K), "KeyL": UInt16(kVK_ANSI_L),
        "KeyM": UInt16(kVK_ANSI_M), "KeyN": UInt16(kVK_ANSI_N), "KeyO": UInt16(kVK_ANSI_O),
        "KeyP": UInt16(kVK_ANSI_P), "KeyQ": UInt16(kVK_ANSI_Q), "KeyR": UInt16(kVK_ANSI_R),
        "KeyS": UInt16(kVK_ANSI_S), "KeyT": UInt16(kVK_ANSI_T), "KeyU": UInt16(kVK_ANSI_U),
        "KeyV": UInt16(kVK_ANSI_V), "KeyW": UInt16(kVK_ANSI_W), "KeyX": UInt16(kVK_ANSI_X),
        "KeyY": UInt16(kVK_ANSI_Y), "KeyZ": UInt16(kVK_ANSI_Z),
        "Digit0": UInt16(kVK_ANSI_0), "Digit1": UInt16(kVK_ANSI_1), "Digit2": UInt16(kVK_ANSI_2),
        "Digit3": UInt16(kVK_ANSI_3), "Digit4": UInt16(kVK_ANSI_4), "Digit5": UInt16(kVK_ANSI_5),
        "Digit6": UInt16(kVK_ANSI_6), "Digit7": UInt16(kVK_ANSI_7), "Digit8": UInt16(kVK_ANSI_8), "Digit9": UInt16(kVK_ANSI_9),
        "Backquote": UInt16(kVK_ANSI_Grave), "Minus": UInt16(kVK_ANSI_Minus), "Equal": UInt16(kVK_ANSI_Equal),
        "BracketLeft": UInt16(kVK_ANSI_LeftBracket), "BracketRight": UInt16(kVK_ANSI_RightBracket),
        "Backslash": UInt16(kVK_ANSI_Backslash), "Semicolon": UInt16(kVK_ANSI_Semicolon), "Quote": UInt16(kVK_ANSI_Quote),
        "Comma": UInt16(kVK_ANSI_Comma), "Period": UInt16(kVK_ANSI_Period), "Slash": UInt16(kVK_ANSI_Slash),
        "Escape": UInt16(kVK_Escape), "Tab": UInt16(kVK_Tab), "Enter": UInt16(kVK_Return),
        "Space": UInt16(kVK_Space), "Backspace": UInt16(kVK_Delete),
        "ArrowLeft": UInt16(kVK_LeftArrow), "ArrowRight": UInt16(kVK_RightArrow),
        "ArrowUp": UInt16(kVK_UpArrow), "ArrowDown": UInt16(kVK_DownArrow),
        "F1": UInt16(kVK_F1), "F2": UInt16(kVK_F2), "F3": UInt16(kVK_F3), "F4": UInt16(kVK_F4),
        "F5": UInt16(kVK_F5), "F6": UInt16(kVK_F6), "F7": UInt16(kVK_F7), "F8": UInt16(kVK_F8),
        "F9": UInt16(kVK_F9), "F10": UInt16(kVK_F10), "F11": UInt16(kVK_F11), "F12": UInt16(kVK_F12)
    ]
}
