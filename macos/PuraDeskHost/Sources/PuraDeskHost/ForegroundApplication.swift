import AppKit

enum ForegroundApplication {
    @MainActor
    static func bundleID() -> String {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
    }
}
