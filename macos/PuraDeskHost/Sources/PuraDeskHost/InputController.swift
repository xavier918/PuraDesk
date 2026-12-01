import ApplicationServices
import AppKit
import Foundation

enum InputError: Error { case accessibilityPermissionRequired }

struct InputController {
    var hasPermission: Bool { AXIsProcessTrusted() }

    func movePointer(normalizedX: Double, normalizedY: Double) throws {
        guard hasPermission else { throw InputError.accessibilityPermissionRequired }
        guard let display = NSScreen.screens.first else { return }
        let point = CGPoint(
            x: display.frame.minX + display.frame.width * normalizedX.clamped(to: 0...1),
            y: display.frame.minY + display.frame.height * (1 - normalizedY.clamped(to: 0...1))
        )
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
    }

    func key(code: CGKeyCode, down: Bool, flags: CGEventFlags = []) throws {
        guard hasPermission else { throw InputError.accessibilityPermissionRequired }
        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}

