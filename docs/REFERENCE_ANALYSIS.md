# Duo Mac source analysis

- 状态：已归档
- 负责人：PuraDesk 项目组
- 创建日期：2026-12-01
- 最后更新：2026-12-02

Analyzed upstream: `Fume-Finance/duo-mac`, `main`, on 2026-12-01. The source archive was fetched from GitHub for inspection; it is not vendored into PuraDesk.

## License

Upstream is MIT, copyright 2026 Riccardo Conti. Its ideas and code may be reused if the copyright and license notice accompany copied substantial portions. PuraDesk currently contains no copied upstream implementation; it records the upstream project as prior art and uses its own MIT license.

## Architecture observed

- macOS helper: Swift without third-party runtime dependencies; Network.framework HTTP/WebSocket server.
- Capture: ScreenCaptureKit, with VideoToolbox low-latency H.264 and a JPEG tile-diff fallback.
- Input: JSON control events injected through CGEvent; Accessibility permission is required.
- Flow control: acknowledgements and byte budgets; old frames are skipped instead of queued indefinitely.
- Security: WebAuthn/passkeys and PIN fallback, per-device keys, local file permissions, Tailscale/HTTPS.
- Client: browser UI plus an optional native iOS wrapper. Keyboard layout, gesture recognition and rendering are client-side.
- Virtual display: private `CGVirtualDisplay` APIs. PuraDesk will not reuse this module because it is undocumented and unsuitable for a supportable open-source baseline.
- Audio/microphone and Tailscale integration are useful later, but outside the LAN MVP.

## Reuse decision

| Area | Decision | Reason |
|---|---|---|
| ScreenCaptureKit + VideoToolbox pipeline | Reimplement from public APIs | Strong fit; hardware encode and low latency |
| Ack/backpressure concepts | Reimplement in protocol | Avoid stale-frame latency |
| CGEvent input semantics | Reimplement | Public macOS API; requires explicit permission |
| Web UI and iOS wrapper | Do not reuse | PuraDesk client is native ArkTS/ArkUI |
| WebAuthn implementation | Study, do not copy initially | Harmony client identity should use HUKS-backed device keys |
| Tailscale orchestration | Defer to V0.4 spike | HarmonyOS packaging/API feasibility must be tested |
| `CGVirtualDisplay` | Reject for baseline | Private API and operational risk |

## Protocol implications

Upstream multiplexes a WebSocket. PuraDesk instead models control, video and telemetry as independent logical channels behind a transport interface. A QUIC transport can map these to separate streams; a WebSocket fallback can use two authenticated connections. Discovery is a source of endpoint candidates only and never establishes identity.

Source: <https://github.com/Fume-Finance/duo-mac>

