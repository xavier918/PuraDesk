import AppKit
import ColorSync
import CoreGraphics
import Foundation

struct MirrorDisplay: Codable, Identifiable {
    let id: UInt32
    let identity: String
    let name: String
    let width: Int
    let height: Int
    let builtIn: Bool
    let primary: Bool

    static let virtualVendor: UInt32 = 0xEEEE

    @MainActor static func number(_ screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    @MainActor static func available() -> [MirrorDisplay] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else { return [] }
        var ids = [UInt32](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).compactMap { id in
            let builtin = CGDisplayIsBuiltin(id) != 0
            guard CGDisplayVendorNumber(id) != virtualVendor,
                  let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
            let screen = NSScreen.screens.first { number($0) == id }
            let bounds = CGDisplayBounds(id)
            return MirrorDisplay(id: id, identity: CFUUIDCreateString(nil, uuid) as String,
                                 name: screen?.localizedName ?? (builtin ? "内置显示器" : "外接显示器"),
                                 width: Int(bounds.width), height: Int(bounds.height), builtIn: builtin,
                                 primary: id == CGMainDisplayID() || CGDisplayMirrorsDisplay(id) == CGMainDisplayID())
        }
    }
}
