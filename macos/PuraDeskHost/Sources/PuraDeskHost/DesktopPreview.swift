import CoreGraphics
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

enum DesktopPreview {
    enum Failure: Error { case permissionRequired, displayUnavailable, jpegEncodingFailed }

    static func publish(to destination: URL, displayID: UInt32? = nil) async throws {
        guard CGPreflightScreenCaptureAccess() else { throw Failure.permissionRequired }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let sourceID = displayID ?? CGMainDisplayID()
        guard let display = content.displays.first(where: { $0.displayID == sourceID }) else {
            throw Failure.displayUnavailable
        }
        let configuration = SCStreamConfiguration()
        configuration.width = min(display.width, 1280)
        configuration.height = max(1, display.height * configuration.width / display.width)
        configuration.showsCursor = true
        let filter = SCContentFilter(display: display, excludingWindows: [])

        while !Task.isCancelled {
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            let data = NSMutableData()
            guard let encoder = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
                throw Failure.jpegEncodingFailed
            }
            CGImageDestinationAddImage(encoder, image, [kCGImageDestinationLossyCompressionQuality: 0.68] as CFDictionary)
            guard CGImageDestinationFinalize(encoder) else { throw Failure.jpegEncodingFailed }
            try (data as Data).write(to: destination, options: .atomic)
            try await Task.sleep(for: .milliseconds(350))
        }
    }
}
