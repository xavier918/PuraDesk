import { ConnectionState, DeviceIdentity, Endpoint, LogicalChannel } from '../model/Models';

export interface TransportConnection {
  readonly state: ConnectionState;
  send(channel: LogicalChannel, payload: ArrayBuffer): Promise<void>;
  close(): Promise<void>;
}

export interface Transport {
  readonly name: string;
  connect(endpoint: Endpoint, expectedDevice?: DeviceIdentity): Promise<TransportConnection>;
}

export interface DeviceDiscovery {
  start(onCandidate: (candidate: import('../model/Models').DiscoveryCandidate) => void): Promise<void>;
  stop(): Promise<void>;
}

export class TransportRegistry {
  private implementations: Map<string, Transport> = new Map();

  register(transport: Transport): void { this.implementations.set(transport.name, transport); }
  get(name: string): Transport | undefined { return this.implementations.get(name); }
}

