import CryptoKit
import Foundation
import PuraDeskProtocol

@main
enum PuraDeskHostMain {
    @MainActor static func main() async throws {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if Bundle.main.bundleIdentifier == "com.xavier918.puradesk.mac", arguments.count <= 1,
           arguments.first?.hasPrefix("--") != true {
            MirrorManager.launchApp(address: arguments.first)
            return
        }
        if arguments == ["--physical-displays-json"] {
            try FileHandle.standardOutput.write(contentsOf: JSONEncoder().encode(MirrorDisplay.available()))
            return
        }
        if (3...4).contains(arguments.count), arguments.first == "--manage-mirror" {
            MirrorManager.run(directory: URL(fileURLWithPath: arguments[1], isDirectory: true), endpoint: arguments[2],
                              adaptive: arguments.count == 4 && arguments[3] == "adaptive")
            return
        }
        if arguments == ["--frontmost-app"] {
            print(ForegroundApplication.bundleID())
            return
        }
        if arguments == ["--list-displays"] {
            for display in try await ScreenCaptureProbe.displays() { print(display) }
            return
        }
        if arguments == ["--input-worker"] {
            let input = InputController()
            let decoder = JSONDecoder()
            let (lines, continuation) = AsyncStream<String>.makeStream(bufferingPolicy: .bufferingOldest(2))
            DispatchQueue.global(qos: .userInteractive).async {
                while let line = readLine() { continuation.yield(line) }
                continuation.finish()
            }
            for await line in lines {
                let status: Int32
                do {
                    let batch = try decoder.decode(InputBatch.self, from: Data(line.utf8))
                    try input.perform(batch.events, on: batch.display, identity: batch.identity, device: batch.device)
                    status = 0
                } catch let failure as InputError { status = failure.rawValue }
                catch { status = InputError.invalidInput.rawValue }
                FileHandle.standardOutput.write(Data("\(status)\n".utf8))
            }
            return
        }
        if arguments.count == 4, arguments.first == "--input-batch", let display = UInt32(arguments[1]) {
            do {
                let actions = try JSONDecoder().decode([InputAction].self, from: Data(arguments[3].utf8))
                try InputController().perform(actions, on: display, identity: arguments[2])
            } catch let failure as InputError { Foundation.exit(failure.rawValue) }
            catch { Foundation.exit(InputError.invalidInput.rawValue) }
            return
        }
        if arguments.count == 5, arguments.first == "--capture-adaptive",
           let physical = UInt32(arguments[2]), let virtual = UInt32(arguments[4]) {
            do {
                try await AdaptiveMirror.publish(to: arguments[1], physical: physical, identity: arguments[3], virtual: virtual)
                return
            } catch {
                FileHandle.standardError.write(Data("adaptive mirror failed: \(error)\n".utf8))
                Foundation.exit(EXIT_FAILURE)
            }
        }
        if arguments.first == "--capture-jpeg" {
            guard arguments.count == 2 || ((3...4).contains(arguments.count) && UInt32(arguments[2]) != nil) else {
                FileHandle.standardError.write(Data("Usage: puradesk-host --capture-jpeg <path> [displayID [displayUUID]]\n".utf8))
                Foundation.exit(EXIT_FAILURE)
            }
            do {
                let displayID = arguments.count >= 3 ? UInt32(arguments[2]) : nil
                if arguments.count == 4, !MirrorDisplay.available().contains(where: { $0.id == displayID && $0.identity == arguments[3] }) {
                    throw DesktopPreview.Failure.displayUnavailable
                }
                try await DesktopPreview.publish(to: URL(fileURLWithPath: arguments[1]), displayID: displayID)
                return
            } catch {
                FileHandle.standardError.write(Data("capture-jpeg failed: \(error)\n".utf8))
                Foundation.exit(EXIT_FAILURE)
            }
        }

        if CommandLine.arguments.contains("--capture-test") {
            do {
                let count = try await ScreenCaptureProbe.countFrames()
                print("capture-test: \(count) complete desktop frames")
                return
            } catch {
                FileHandle.standardError.write(Data("capture-test failed: \(error)\n".utf8))
                Foundation.exit(EXIT_FAILURE)
            }
        }

        let support = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PuraDesk", isDirectory: true)
        let identity = try IdentityStore.loadOrCreate(at: support.appendingPathComponent("identity.json"))
        let publicIdentity = try identity.publicIdentity

        if CommandLine.arguments.contains("--self-test") {
            let challenge = Data(SHA256.hash(data: Data("puradesk-self-test".utf8)))
            let signature = try PairingProof.sign(challenge: challenge, identity: identity)
            guard try PairingProof.verify(
                challenge: challenge,
                signature: signature,
                publicKey: publicIdentity.publicKey
            ) else { throw SelfTestError.signatureFailure }
            let frame = try WireCodec.encode(channel: .control, payload: Data("ok".utf8))
            guard try WireCodec.decode(frame).1 == Data("ok".utf8) else { throw SelfTestError.codecFailure }
            print("self-test: identity, mutual-auth primitives and framing OK")
            return
        }

        print("PuraDesk host MVP")
        print("device-id: \(publicIdentity.id.uuidString)")
        print("public-key-sha256: \(SHA256.hash(data: publicIdentity.publicKey).compactMap { String(format: "%02x", $0) }.joined())")
        print("accessibility: \(InputController().hasPermission ? "granted" : "required")")
        do {
            for display in try await ScreenCaptureProbe.displays() { print(display) }
        } catch {
            print("screen-capture: permission required or unavailable (\(error))")
        }
        print("network listener is intentionally disabled until TLS mutual-auth integration is complete.")
    }
}

enum SelfTestError: Error { case signatureFailure, codecFailure }
