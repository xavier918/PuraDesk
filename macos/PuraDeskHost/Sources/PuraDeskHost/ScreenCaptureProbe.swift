import Foundation
import ScreenCaptureKit

enum ScreenCaptureProbe {
    static func displays() async throws -> [String] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        return content.displays.map { "display:\($0.displayID) \($0.width)x\($0.height)" }
    }
}

