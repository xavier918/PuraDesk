import CryptoKit
import Foundation
import PuraDeskProtocol

struct HostIdentity: Codable {
    let id: UUID
    let name: String
    let privateKeyRaw: Data

    var signingKey: P256.Signing.PrivateKey {
        get throws { try P256.Signing.PrivateKey(rawRepresentation: privateKeyRaw) }
    }

    var publicIdentity: DeviceIdentity {
        get throws {
            DeviceIdentity(id: id, name: name, publicKey: try signingKey.publicKey.rawRepresentation)
        }
    }
}

enum IdentityStore {
    static func loadOrCreate(at url: URL) throws -> HostIdentity {
        if FileManager.default.fileExists(atPath: url.path) {
            return try JSONDecoder().decode(HostIdentity.self, from: Data(contentsOf: url))
        }
        let identity = HostIdentity(
            id: UUID(),
            name: Host.current().localizedName ?? "Mac",
            privateKeyRaw: P256.Signing.PrivateKey().rawRepresentation
        )
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(identity)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return identity
    }
}

struct PairingProof {
    static func sign(challenge: Data, identity: HostIdentity) throws -> Data {
        try identity.signingKey.signature(for: challenge).derRepresentation
    }

    static func verify(challenge: Data, signature: Data, publicKey: Data) throws -> Bool {
        let key = try P256.Signing.PublicKey(rawRepresentation: publicKey)
        let signature = try P256.Signing.ECDSASignature(derRepresentation: signature)
        return key.isValidSignature(signature, for: challenge)
    }
}

