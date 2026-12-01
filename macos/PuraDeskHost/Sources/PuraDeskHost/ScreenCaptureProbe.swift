import Foundation
import CoreGraphics
import CoreMedia
import ScreenCaptureKit

enum ScreenCaptureProbe {
    static func displays() async throws -> [String] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        return content.displays.map { "display:\($0.displayID) \($0.width)x\($0.height)" }
    }

    static func countFrames() async throws -> Int {
        guard CGPreflightScreenCaptureAccess() else { throw CaptureError.permissionRequired }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else {
            throw CaptureError.displayUnavailable
        }
        let configuration = SCStreamConfiguration()
        configuration.width = min(display.width, 1280)
        configuration.height = max(1, display.height * configuration.width / display.width)
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        configuration.queueDepth = 3
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let stream = SCStream(filter: filter, configuration: configuration, delegate: nil)
        let (frames, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let output = CaptureOutput(continuation: continuation)
        try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "PuraDesk.capture"))
        try await stream.startCapture()

        let deadline = Task {
            try? await Task.sleep(for: .seconds(3))
            continuation.finish()
        }
        var count = 0
        for await _ in frames { count += 1 }
        deadline.cancel()
        try await stream.stopCapture()
        guard count > 0 else { throw CaptureError.noCompleteFrames }
        return count
    }
}

private enum CaptureError: Error {
    case permissionRequired, displayUnavailable, noCompleteFrames
}

private final class CaptureOutput: NSObject, SCStreamOutput {
    private let continuation: AsyncStream<Void>.Continuation

    init(continuation: AsyncStream<Void>.Continuation) {
        self.continuation = continuation
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, buffer.imageBuffer != nil,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
              let status = attachments.first?[.status] as? Int,
              status == SCFrameStatus.complete.rawValue else { return }
        continuation.yield(())
    }
}

