import ApplicationServices
import CoreGraphics
import CoreImage
import CoreMedia
import Foundation
import ImageIO
import ScreenCaptureKit

enum DesktopPreview {
    enum Failure: Error { case permissionRequired, displayUnavailable, overlayUnavailable }

    static func publish(to destination: URL, displayID: UInt32? = nil, excluding windowID: UInt32? = nil) async throws {
        guard CGPreflightScreenCaptureAccess() else { throw Failure.permissionRequired }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: windowID == nil)
        let exclusions = content.windows.filter { $0.windowID == windowID }
        if windowID != nil && exclusions.isEmpty { throw Failure.overlayUnavailable }
        let sourceID = displayID ?? CGMainDisplayID()
        guard let display = content.displays.first(where: { $0.displayID == sourceID }) else {
            throw Failure.displayUnavailable
        }
        let configuration = SCStreamConfiguration()
        let edge = max(display.width, display.height)
        let target = min(edge, 1280)
        configuration.width = max(1, Int((Double(display.width) * Double(target) / Double(edge)).rounded()))
        configuration.height = max(1, Int((Double(display.height) * Double(target) / Double(edge)).rounded()))
        configuration.showsCursor = true
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 18)
        configuration.queueDepth = 3
        let filter = SCContentFilter(display: display, excludingWindows: exclusions)
        let (frames, continuation) = AsyncThrowingStream<Data, Error>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let output = JPEGOutput(continuation: continuation)
        let stream = SCStream(filter: filter, configuration: configuration, delegate: output)
        try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "PuraDesk.jpeg"))
        try await stream.startCapture()
        let contextPath = destination.appendingPathExtension("app-id")
        let context = Task { @MainActor in
            var lastApplicationID: String?
            while !Task.isCancelled {
                let applicationID = AXIsProcessTrusted()
                    ? ForegroundApplication.focused(in: CGDisplayBounds(sourceID))?.bundleIdentifier ?? ""
                    : ""
                if applicationID != lastApplicationID,
                   (try? Data(applicationID.utf8).write(to: contextPath, options: .atomic)) != nil {
                    lastApplicationID = applicationID
                }
                try? await Task.sleep(for: .milliseconds(220))
            }
        }
        defer { context.cancel() }

        do {
            for try await data in frames {
                try data.write(to: destination, options: .atomic)
            }
        } catch {
            try? await stream.stopCapture()
            throw error
        }
        try await stream.stopCapture()
    }
}

private final class JPEGOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    private let continuation: AsyncThrowingStream<Data, Error>.Continuation
    private let encoder = CIContext()
    private let jpegOptions: [CIImageRepresentationOption: Any] = [
        CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.67
    ]
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    init(continuation: AsyncThrowingStream<Data, Error>.Continuation) {
        self.continuation = continuation
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        continuation.finish(throwing: error)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, let buffer = sampleBuffer.imageBuffer,
              let attributes = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
              attributes.first?[.status] as? Int == SCFrameStatus.complete.rawValue,
              let jpeg = encoder.jpegRepresentation(of: CIImage(cvPixelBuffer: buffer), colorSpace: colorSpace, options: jpegOptions)
        else { return }
        continuation.yield(jpeg)
    }
}
