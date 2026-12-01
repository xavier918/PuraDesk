import Foundation

public enum LogicalChannel: UInt8, Codable, Sendable {
    case control = 1
    case video = 2
    case telemetry = 3
}

public enum MessageKind: String, Codable, Sendable {
    case hello, pairRequest, pairProof, authChallenge, authProof
    case input, ping, pong, quality, error
}

public struct ControlEnvelope: Codable, Equatable, Sendable {
    public let version: Int
    public let requestId: String
    public let kind: MessageKind
    public let sentAtMs: UInt64
    public let payload: [String: String]

    public init(
        version: Int = 1,
        requestId: String = UUID().uuidString,
        kind: MessageKind,
        sentAtMs: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000),
        payload: [String: String] = [:]
    ) {
        self.version = version
        self.requestId = requestId
        self.kind = kind
        self.sentAtMs = sentAtMs
        self.payload = payload
    }
}

public struct DeviceIdentity: Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let publicKey: Data

    public init(id: UUID, name: String, publicKey: Data) {
        self.id = id
        self.name = name
        self.publicKey = publicKey
    }
}

public struct Endpoint: Codable, Equatable, Sendable {
    public let host: String
    public let port: UInt16

    public init(host: String, port: UInt16) throws {
        guard !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ProtocolError.invalidHost
        }
        guard port > 0 else { throw ProtocolError.invalidPort }
        self.host = host
        self.port = port
    }
}

public enum ProtocolError: Error, Equatable {
    case invalidHost
    case invalidPort
    case oversizedFrame
    case truncatedFrame
    case unsupportedVersion
}

/// Binary framing is shared by every transport. Encryption is applied by the
/// transport before these bytes leave the process.
public enum WireCodec {
    public static let maximumPayloadBytes = 16 * 1_024 * 1_024

    public static func encode(channel: LogicalChannel, payload: Data) throws -> Data {
        guard payload.count <= maximumPayloadBytes else { throw ProtocolError.oversizedFrame }
        var output = Data([channel.rawValue])
        var length = UInt32(payload.count).bigEndian
        withUnsafeBytes(of: &length) { output.append(contentsOf: $0) }
        output.append(payload)
        return output
    }

    public static func decode(_ frame: Data) throws -> (LogicalChannel, Data) {
        guard frame.count >= 5 else { throw ProtocolError.truncatedFrame }
        guard let channel = LogicalChannel(rawValue: frame[0]) else {
            throw ProtocolError.unsupportedVersion
        }
        let length = frame[1..<5].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard length <= maximumPayloadBytes else { throw ProtocolError.oversizedFrame }
        guard frame.count == 5 + Int(length) else { throw ProtocolError.truncatedFrame }
        return (channel, frame.subdata(in: 5..<frame.count))
    }
}

