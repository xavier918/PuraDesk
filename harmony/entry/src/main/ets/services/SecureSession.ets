import { DeviceIdentity } from '../model/Models';

export enum TrustState { UNPAIRED, PAIRING, TRUSTED, REVOKED }

/**
 * Security boundary above Transport. Persistent keys must be backed by HUKS.
 * SDK_VERIFY: bind this contract to the installed HarmonyOS SDK HUKS APIs.
 * No transport may become READY until both peers prove possession of their keys.
 */
export interface SecureSession {
  readonly peer?: DeviceIdentity;
  readonly trustState: TrustState;
  beginPairing(shortCode: string): Promise<string>;
  authenticate(challenge: ArrayBuffer): Promise<ArrayBuffer>;
  encrypt(channel: number, plaintext: ArrayBuffer): Promise<ArrayBuffer>;
  decrypt(channel: number, ciphertext: ArrayBuffer): Promise<ArrayBuffer>;
}

