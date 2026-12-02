# PuraDesk architecture

- 状态：维护中
- 负责人：PuraDesk 项目组
- 创建日期：2026-12-01
- 最后更新：2026-12-02

```text
ArkUI ── SessionController ── SecureSession ── Transport
  │             │                   │            ├─ LANTransport
  │             │                   │            ├─ VPNTransport (V0.4)
FoldProvider   Input/Video          Identity       ├─ P2PTransport
                                                 └─ RelayTransport

Mac Capture ── VideoPipeline ── video channel ────┐
Mac Input  ◀── InputController ◀─ control channel ┤ authenticated transport
Telemetry  ◀──────────────────── telemetry channel┘
```

## Boundaries

`Transport` owns connection establishment, channel delivery, reconnection hooks and network metrics. It does not decide trust. `SecureSession` performs pairing, peer-key pinning, mutual authentication and application/session encryption. `SessionController` coordinates video and input without knowing whether the path is LAN, VPN, P2P or relay.

`DeviceDiscovery` emits endpoint candidates with an optional claimed device ID. The claim is untrusted until the secure handshake proves the pinned key. Manual endpoints accept IPv4, IPv6 or DNS names; address changes do not alter identity.

## Channels and backpressure

- Control: ordered, reliable, small bounded queue; key-up and button-up events receive priority.
- Video: ordered per encoded stream but frame-droppable; decoder configuration and keyframes are retained, stale delta frames are discarded.
- Telemetry: ping/pong, RTT, loss, queue depth and bitrate hints; best effort.

The current binary frame starts with a channel byte and a 32-bit length. It is an inner framing format, never a substitute for encryption. QUIC is the preferred future carrier; an mTLS WebSocket implementation may use separate sockets for control and video.

## Identity and pairing

Each installation creates a stable UUID and P-256 key pair. The intended pairing transcript contains both device IDs, both public keys, fresh nonces and endpoint-independent protocol context. A short authentication string derived from the transcript is shown on both devices. User approval stores the peer key. Subsequent handshakes sign fresh challenges and derive traffic keys; replayed proofs fail.

The checked-in Mac prototype verifies P-256 signing and persistence. Keychain/HUKS storage, transcript key derivation and transport binding are not yet marked complete.

## LAN mirror preview

A local Mac manager controls a private session policy containing the display UUID allowlist, default source, and named device grants. Unexpired LAN trust is stored in a user-private directory and revalidated on host restart. Video frames and the optional display provider use per-run temporary state. The development HTTPS transport authenticates the client certificate and checks its public key against the current policy on every request. Each granted device has an independent source selection. Display catalog and selection use control requests, and the preview fetches JPEG frames with separate requests. The server checks that the selected active screen is still authorized before delivering each frame. Fixed mirroring captures existing displays through ScreenCaptureKit. Adaptive mirroring grants one active viewport lease and temporarily joins the selected physical display to a viewport-sized source supplied by an independent tool. ScreenCaptureKit excludes the local blackout window, and the host restores the physical display on release, idle expiry or revocation. See the [mirror story](docs/story/mac-mirror-story.md) for the display acceptance boundaries.

Input uses an independent bounded request queue. `POST /v1/input` accepts `{display, frame, events}` only from an authorized TLS peer with control enabled. The frame token comes from the latest delivered frame on the selected display. The host rechecks the grant and capture generation before dispatch. It clamps pointer movement to the selected display and sends keyboard events only to the focused application with a window on that display. See the [input story](docs/story/mac-remote-input-story.md).

## Platform adapters

- macOS: ScreenCaptureKit, VideoToolbox, CGEvent, Network.framework, Keychain.
- HarmonyOS: ArkUI, platform video decoder, HUKS, network sockets/WebSocket/QUIC where supported, fold/window APIs after SDK and device validation.
- Future host ports implement capture/input/platform identity behind the same protocol contracts.

