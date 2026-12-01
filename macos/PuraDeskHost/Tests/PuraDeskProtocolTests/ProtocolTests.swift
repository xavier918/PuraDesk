import Foundation
import Testing
@testable import PuraDeskProtocol

@Test func frameRoundTripPreservesChannelAndPayload() throws {
    let payload = Data("hello".utf8)
    let frame = try WireCodec.encode(channel: .control, payload: payload)
    let decoded = try WireCodec.decode(frame)
    #expect(decoded.0 == .control)
    #expect(decoded.1 == payload)
}

@Test func endpointAcceptsDomainsAndRejectsEmptyHosts() throws {
    let endpoint = try Endpoint(host: "mac.example.net", port: 7443)
    #expect(endpoint.host == "mac.example.net")
    #expect(throws: ProtocolError.invalidHost) {
        _ = try Endpoint(host: "  ", port: 7443)
    }
}

@Test func controlEnvelopeRoundTrips() throws {
    let message = ControlEnvelope(requestId: "r1", kind: .ping, sentAtMs: 42, payload: ["nonce": "n"])
    let data = try JSONEncoder().encode(message)
    #expect(try JSONDecoder().decode(ControlEnvelope.self, from: data) == message)
}
