export enum LogicalChannel { CONTROL = 1, VIDEO = 2, TELEMETRY = 3 }
export enum ConnectionState { IDLE, CONNECTING, AUTHENTICATING, READY, RECONNECTING, CLOSED }

export interface Endpoint {
  host: string;
  port: number;
}

export interface DeviceIdentity {
  id: string;
  name: string;
  publicKeyFingerprint: string;
}

export interface DiscoveryCandidate {
  endpoint: Endpoint;
  advertisedDeviceId?: string;
}

export interface ControlEnvelope {
  version: number;
  requestId: string;
  kind: string;
  sentAtMs: number;
  payload: Record<string, string>;
}

