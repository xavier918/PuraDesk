import AppKit
import ApplicationServices

enum ForegroundApplication {
    @MainActor
    static func bundleID() -> String {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
    }

    @MainActor static func focused(in bounds: CGRect, matching bundleID: String? = nil) -> NSRunningApplication? {
        guard let application = NSWorkspace.shared.frontmostApplication,
              bundleID == nil || bundleID == application.bundleIdentifier else { return nil }
        let element = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.15)
        var target: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &target) == .success,
              let target, CFGetTypeID(target) == AXUIElementGetTypeID() else { return nil }
        let window = target as! AXUIElement
        AXUIElementSetMessagingTimeout(window, 0.15)
        guard let frame = MirrorWindowPlacement.frame(of: window),
              bounds.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return nil }
        return application
    }
}
