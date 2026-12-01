import Foundation

public enum TransportState: Equatable, Sendable {
    case idle, connecting, authenticating, ready, reconnecting(attempt: Int), closed
}

public protocol TransportConnection: Sendable {
    var state: TransportState { get async }
    func send(_ data: Data, on channel: LogicalChannel) async throws
    func messages(on channel: LogicalChannel) -> AsyncThrowingStream<Data, Error>
    func close() async
}

public protocol Transport: Sendable {
    var name: String { get }
    func connect(to endpoint: Endpoint, expectedDevice: DeviceIdentity?) async throws -> any TransportConnection
}

public struct DiscoveryCandidate: Sendable, Equatable {
    public let endpoint: Endpoint
    public let advertisedDeviceID: UUID?

    public init(endpoint: Endpoint, advertisedDeviceID: UUID?) {
        self.endpoint = endpoint
        self.advertisedDeviceID = advertisedDeviceID
    }
}

public protocol DeviceDiscovery: Sendable {
    func candidates() -> AsyncThrowingStream<DiscoveryCandidate, Error>
}

