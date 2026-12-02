# Roadmap

- 状态：维护中
- 负责人：PuraDesk 项目组
- 创建日期：2026-12-01
- 最后更新：2026-12-02

See the [active V0.1 task list](docs/story/v0.1-task-list.md) for current progress, blockers and acceptance.

## V0.1 — engineering baseline (current)

- [x] Independent repository and module layout
- [x] Upstream license/architecture/reuse analysis
- [x] Shared versioned framing and transport interfaces
- [x] Persistent Mac device identity and P-256 proof self-test
- [x] ScreenCaptureKit and Accessibility capability probes
- [x] ArkUI half-screen desktop/keyboard/trackpad shell
- [x] Manual IP/DNS/port model and discovery separation
- [x] LAN mirror prototype with mTLS, source selection and revocable session grants
- [ ] Durable pairing and persistent device trust
- [ ] H.264 capture/encode/decode path
- [ ] End-to-end pointer, keyboard and shortcuts
- [ ] Real Pura X Max fold/crease validation

## V0.2 — usable LAN MVP

Secure discovery, reconnect state machine, frame dropping, RTT telemetry, key rotation/revocation, multi-touch gestures, shortcut palette and repeatable device test report.

## V0.3 — performance and language

Hardware codec tuning, dynamic bitrate, sustained 60 FPS target, latency instrumentation, Chinese input strategy, clipboard and optional public-API virtual-display alternatives.

## V0.4 — cross-network validation

Prioritize a HarmonyOS Tailscale feasibility spike: supported packaging route, VPN permission/model, background lifecycle, battery impact, routing and app-store constraints. Implement `VPNTransport` only after device validation. Evaluate P2P/relay without ever exposing an unauthenticated control port.

## Later

Windows and Linux host adapters, audio, relay service, NAT traversal, observability, signed releases and threat-model audit.

