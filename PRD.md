# PuraDesk product requirements

- 状态：维护中
- 负责人：PuraDesk 项目组
- 创建日期：2026-12-01
- 最后更新：2026-12-02

See [hover layout and input specification](docs/HOVER_INPUT.md) for the foldable interaction requirements.

## Product statement

PuraDesk turns a Huawei Pura X Max in half-fold posture into a private remote Mac: live macOS desktop above the crease, MacBook-style keyboard and multitouch trackpad below it. The first milestone is a LAN-only engineering MVP; the architecture must later support VPN, P2P and relay transports without changing UI or session logic.

## MVP outcomes

1. A Mac host can persist a device identity, request Screen Recording and Accessibility permissions, capture a selected display, and accept input only from an authenticated paired client.
2. A HarmonyOS client can enter an IP or DNS name and port, pair with the Mac, reconnect by device identity, show video, send pointer/keyboard events, and display connection health.
3. LAN discovery suggests endpoints but remains optional. Manual DNS/IP endpoints are first-class.
4. Control and video have independent queues and flow control. Control remains responsive when video drops frames.
5. A half-fold layout uses a platform-provided crease when verified; until then, a visible fallback split is adjustable and explicitly reported.

## Display sharing scope

- The Mac app controls the set of shareable physical displays, the default source, and grants for named devices. The HarmonyOS client can switch within that set in fullscreen and half-fold layouts.
- Preserve the original desktop. Adaptive mirroring sets a matching desktop aspect ratio for rotation and fold changes, with visual blackout on the selected physical screen during the session. Fixed mirroring preserves the source aspect ratio.
- Use the Mac foreground application's identity to show the corresponding shortcuts. Remote keyboard, pointer and shortcut execution have their own acceptance gate.

See the [physical display mirroring story](docs/story/mac-mirror-story.md).

## Security requirements

- Persist P-256 device keys (Mac Keychain planned; Harmony HUKS planned) and random UUID device IDs.
- Pair through an ephemeral, user-compared short authentication string; pin the peer public key after approval.
- Require mutual proof of private-key possession on every connection.
- Encrypt every application payload with a mutually authenticated secure channel. Reject certificate/key mismatch.
- Never listen on a public interface without authenticated encryption. Default LAN listener is disabled until TLS/mTLS integration passes tests.
- Rate-limit pairing, input and authentication failures; record auditable connection events without sensitive payloads.

## Out of scope for V0.1

Cloud relay, NAT traversal, private virtual-display APIs, audio, clipboard sync, Chinese IME bridging and production 60 FPS tuning. These are roadmap items, not assumed capabilities.

## Acceptance gates

Claims use three gates: `COMPILED`, `SDK_VERIFY`, and `DEVICE_VERIFY`. Pura X Max posture/crease behavior, touch latency, hardware decoder compatibility, thermal behavior and sustained FPS require real-device evidence.

