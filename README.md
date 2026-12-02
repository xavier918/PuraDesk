# PuraDesk

- 状态：维护中
- 负责人：PuraDesk 项目组
- 创建日期：2026-12-01
- 最后更新：2026-12-02

HarmonyOS remote desktop for a Mac, designed around the Huawei Pura X Max half-fold posture. The upper pane is the live Mac desktop; the lower pane provides a MacBook-style keyboard and multitouch trackpad.

This repository is in active V0.1 development. It contains a compiling Swift protocol/security baseline and an ArkTS UI/project scaffold; it does **not** yet expose a network control listener. That listener is deliberately gated on mutual authentication and encrypted transport.

## 项目进度

查看 [当前任务与验收状态](docs/story/v0.1-task-list.md) 或 [项目文档总览](docs/README.md)。

## Build

```bash
cd macos/PuraDeskHost
swift test
swift run puradesk-host --self-test
```

Open `harmony/` in a current DevEco Studio matching the configured HarmonyOS SDK. The local machine used for initialization has no HarmonyOS build toolchain, so ArkTS status is tracked as `SDK_VERIFY` in `docs/VALIDATION.md`.

## Structure

For the development-only desktop preview, build the Swift host with
`swift build --package-path macos/PuraDeskHost`, then run
`node scripts/lan-probe.mjs <Mac-private-IPv4> --preview` on the Mac.
Keep the Mac and phone on the same Wi-Fi. Import the printed diagnostic
profile privately in the HarmonyOS client's connection panel, then choose
**显示桌面**. The profile contains a short-lived client private key. Keep it
out of Git and stop the terminal process to end screen sharing. This
preview delivers JPEG frames only and does not accept remote input.

To share another display already present in macOS, list capture sources with
`swift run --package-path macos/PuraDeskHost puradesk-host --list-displays`
and append `--display-id=N` to the preview command. Choose a display whose
aspect ratio matches the upper pane to fill it while preserving the complete
desktop. PuraDesk does not create macOS display modes.

To test an automatically sized **extended desktop**, use a separately built
[what-screen](https://github.com/kristofferaas/what-screen) binary and append
`--what-screen=/absolute/path/to/what-screen` to the preview command (without
`--display-id`). PuraDesk starts it with isolated temporary state and stops it
when the preview host exits. The provider uses private macOS APIs internally;
the PuraDesk host selects and captures the resulting display with public
ScreenCaptureKit. Rotation and fold posture change the requested viewport.
Check **尺寸** for viewport, transmitted frame and macOS display dimensions.

- `macos/PuraDeskHost`: protocol library and Mac host capability/security baseline
- `harmony`: ArkTS/ArkUI native client scaffold
- `protocol`: language-neutral wire schema
- `docs`: upstream analysis and validation evidence

Read [PRD.md](PRD.md), [ARCHITECTURE.md](ARCHITECTURE.md), [ROADMAP.md](ROADMAP.md), and [docs/REFERENCE_ANALYSIS.md](docs/REFERENCE_ANALYSIS.md) before implementing network or platform features.

## Security posture

PuraDesk identifies peers by persistent device ID and pinned public key, never by IP. Discovery and connection are separate. The architecture supports manual IP/DNS endpoints and future LAN, VPN, P2P and relay transports, but prohibits an unauthenticated remote-control port on any network.

## License

MIT. The reference project [Duo Mac](https://github.com/Fume-Finance/duo-mac) is also MIT; see the independent analysis for reuse decisions.

