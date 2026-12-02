import AppKit
import CoreGraphics
import Foundation

@MainActor
final class AdaptiveMirror {
    enum Failure: Error { case unavailable, rejectedConfiguration, windowPlacement }

    private let physical: UInt32
    private let virtual: UInt32
    private let originalMode: CGDisplayMode
    private let origins: [UInt32: CGPoint]
    private var blackout: NSWindow?
    private let placement: MirrorWindowPlacement
    private var active = false

    init(physical: UInt32, identity: String, virtual: UInt32) throws {
        guard MirrorDisplay.available().contains(where: { $0.id == physical && $0.identity == identity }),
              CGDisplayIsActive(physical) != 0, CGDisplayIsInMirrorSet(physical) == 0,
              CGDisplayVendorNumber(virtual) == MirrorDisplay.virtualVendor,
              let mode = CGDisplayCopyDisplayMode(physical) else { throw Failure.unavailable }
        self.physical = physical
        self.virtual = virtual
        originalMode = mode
        placement = MirrorWindowPlacement(display: physical)
        origins = Dictionary(uniqueKeysWithValues: MirrorDisplay.available().map { ($0.id, CGDisplayBounds($0.id).origin) })
    }

    func start() async throws -> UInt32 {
        guard CGPreflightScreenCaptureAccess() else { throw DesktopPreview.Failure.permissionRequired }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        try configure(mirroring: true)
        for _ in 0..<20 {
            if CGDisplayMirrorsDisplay(physical) == virtual,
               let screen = NSScreen.screens.first(where: { MirrorDisplay.number($0) == virtual }) {
                let cover = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
                cover.setFrame(screen.frame, display: true)
                cover.backgroundColor = .black
                cover.isOpaque = true
                cover.hasShadow = false
                cover.ignoresMouseEvents = true
                cover.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                cover.level = .screenSaver
                cover.orderFrontRegardless()
                blackout = cover
                try await placement.keepOnDisplay(virtual)
                return UInt32(cover.windowNumber)
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw Failure.unavailable
    }

    func stop() {
        guard active else { return }
        if CGDisplayMirrorsDisplay(physical) == virtual {
            try? configure(mirroring: false)
        }
        active = false
        placement.restore()
        blackout?.orderOut(nil)
        blackout = nil
    }

    private func configure(mirroring: Bool) throws {
        var pending: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&pending) == .success, let pending else { throw Failure.rejectedConfiguration }
        let source = mirroring ? virtual : physical
        let changes = CGConfigureDisplayMirrorOfDisplay(pending, physical, mirroring ? virtual : kCGNullDirectDisplay)
        guard changes == .success else {
            CGCancelDisplayConfiguration(pending)
            throw Failure.rejectedConfiguration
        }
        if !mirroring { CGConfigureDisplayWithDisplayMode(pending, physical, originalMode, nil) }
        if let point = origins[physical] { CGConfigureDisplayOrigin(pending, source, Int32(point.x), Int32(point.y)) }
        for (id, point) in origins where id != physical && CGDisplayIsActive(id) != 0 {
            CGConfigureDisplayOrigin(pending, id, Int32(point.x), Int32(point.y))
        }
        guard CGCompleteDisplayConfiguration(pending, .forSession) == .success else { throw Failure.rejectedConfiguration }
        active = mirroring
    }

    static func publish(to path: String, physical: UInt32, identity: String, virtual: UInt32) async throws {
        let session = try AdaptiveMirror(physical: physical, identity: identity, virtual: virtual)
        signal(SIGTERM, SIG_IGN)
        let interrupt = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        interrupt.setEventHandler {
            MainActor.assumeIsolated { session.stop() }
            Foundation.exit(EXIT_SUCCESS)
        }
        interrupt.resume()
        defer { session.stop(); interrupt.cancel() }
        let overlay = try await session.start()
        try await DesktopPreview.publish(to: URL(fileURLWithPath: path), displayID: virtual, excluding: overlay)
    }
}
