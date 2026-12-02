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

    @MainActor static func available() -> [MirrorDisplay] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            let id = number.uint32Value
            guard screen.localizedName != "PuraDesk Preview",
                  let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
            return MirrorDisplay(id: id, identity: CFUUIDCreateString(nil, uuid) as String, name: screen.localizedName,
                                 width: Int(screen.frame.width), height: Int(screen.frame.height),
                                 builtIn: CGDisplayIsBuiltin(id) != 0, primary: id == CGMainDisplayID())
        }
    }
}
