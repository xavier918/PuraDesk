import ApplicationServices
import Foundation

@MainActor
final class MirrorWindowPlacement {
    struct Window {
        let id: UInt32
        let pid: pid_t
        let frame: CGRect
    }

    struct Change {
        let element: AXUIElement
        let original: CGRect
    }

    let windows: [Window]
    let source: CGRect
    private var changes: [Change] = []

    init(display: UInt32) {
        source = CGDisplayBounds(display)
        let viewport = source
        windows = Self.windowsByID(visibleOnly: true).values.filter { window in
            viewport.contains(CGPoint(x: window.frame.midX, y: window.frame.midY))
        }.sorted { $0.id < $1.id }
    }

    func keepOnDisplay(_ display: UInt32) async throws {
        // WindowServer may reassign visible windows after it removes the old drawable display.
        try await Task.sleep(for: .milliseconds(360))
        let target = CGDisplayBounds(display)
        let current = Self.windowsByID(visibleOnly: false)
        for original in windows {
            guard let window = current[original.id] else { continue }
            let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
            guard !target.contains(center) else { continue }
            guard AXIsProcessTrusted(), let element = Self.element(for: window) else {
                throw AdaptiveMirror.Failure.windowPlacement
            }
            let adjusted = Self.fit(original.frame, from: source, to: target)
            changes.append(Change(element: element, original: original.frame))
            guard Self.move(element, frame: adjusted) else { throw AdaptiveMirror.Failure.windowPlacement }
        }
        if !changes.isEmpty {
            try await Task.sleep(for: .milliseconds(100))
            let moved = Self.windowsByID(visibleOnly: false)
            for original in windows {
                guard let frame = moved[original.id]?.frame else { continue }
                if !target.contains(CGPoint(x: frame.midX, y: frame.midY)) {
                    throw AdaptiveMirror.Failure.windowPlacement
                }
            }
        }
    }

    func restore() {
        for change in changes {
            _ = Self.move(change.element, frame: change.original)
        }
    }

    private static func fit(_ frame: CGRect, from source: CGRect, to target: CGRect) -> CGRect {
        let area = target.insetBy(dx: 12, dy: 28)
        let width = min(frame.width, area.width)
        let height = min(frame.height, area.height)
        let centerX = target.minX + (frame.midX - source.minX) / source.width * target.width
        let centerY = target.minY + (frame.midY - source.minY) / source.height * target.height
        return CGRect(x: max(area.minX, min(area.maxX - width, centerX - width / 2)),
                      y: max(area.minY, min(area.maxY - height, centerY - height / 2)), width: width, height: height)
    }

    private static func windowsByID(visibleOnly: Bool) -> [UInt32: Window] {
        let options: CGWindowListOption = visibleOnly ? [.optionOnScreenOnly, .excludeDesktopElements] : [.excludeDesktopElements]
        guard let rows = CGWindowListCopyWindowInfo(options, kCGNullWindowID)
                as? [[String: Any]] else { return [:] }
        var result: [UInt32: Window] = [:]
        for row in rows {
            guard (row[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let id = (row[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
                  let pid = (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  let bounds = row[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  frame.width >= 120, frame.height >= 80 else { continue }
            result[id] = Window(id: id, pid: pid, frame: frame)
        }
        return result
    }

    private static func element(for window: Window) -> AXUIElement? {
        let app = AXUIElementCreateApplication(window.pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement] else { return nil }
        let matches = elements.filter { element in
            guard let frame = frame(of: element) else { return false }
            return abs(frame.minX - window.frame.minX) < 8 && abs(frame.minY - window.frame.minY) < 8 &&
                abs(frame.width - window.frame.width) < 8 && abs(frame.height - window.frame.height) < 32
        }
        // Overlapping indistinguishable windows are left to the system instead of guessing.
        return matches.count == 1 ? matches.first : nil
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        var position: CFTypeRef?
        var size: CFTypeRef?
        var point = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &size) == .success,
              let position, let size, CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID(),
              AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions) else { return nil }
        return CGRect(origin: point, size: dimensions)
    }

    private static func move(_ element: AXUIElement, frame: CGRect) -> Bool {
        var origin = frame.origin
        var size = frame.size
        guard let target = AXValueCreate(.cgPoint, &origin) else { return false }
        if frame.size != Self.frame(of: element)?.size, let dimensions = AXValueCreate(.cgSize, &size) {
            _ = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, dimensions)
        }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, target) == .success
    }
}
