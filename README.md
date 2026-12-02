# PuraDesk

- 状态：维护中
- 负责人：PuraDesk 项目组
- 创建日期：2026-12-01
- 最后更新：2026-12-02

HarmonyOS remote desktop for a Mac, designed around the Huawei Pura X Max half-fold posture. The upper pane is the live Mac desktop; the lower pane provides a MacBook-style keyboard and multitouch trackpad.

This repository is in active V0.1 development. The LAN preview uses mutual TLS to deliver JPEG frames and to select an authorized physical display. Remote keyboard and pointer control require both per-device authorization and macOS Accessibility permission.

## 项目进度

查看 [当前任务与验收状态](docs/story/v0.1-task-list.md) 或 [项目文档总览](docs/README.md)。

## Build

```bash
cd macos/PuraDeskHost
swift test
swift run puradesk-host --self-test
```

Open `harmony/` in DevEco Studio with the matching HarmonyOS SDK. See the [validation ledger](docs/VALIDATION.md) for build and real-device results.

## Mac mirror app

Run `./scripts/build-mac-app.sh` to build the local development app. Open the printed `.app` path, allow Screen Recording in macOS, and restart the app if prompted. The build uses the sole available Apple Development identity to keep macOS privacy grants stable across builds. Set `PURADESK_SIGN_IDENTITY` when selecting among multiple identities. Ad-hoc builds need a new screen recording grant after the code changes. In PuraDesk, check the displays to share, choose a default, and add a named device. Export its short-lived configuration privately and import it on HarmonyOS. Choose **显示桌面**, then use **屏幕** to select from the Mac's allowlist. Use **允许控制** on the Mac to authorize keyboard and pointer control for that device. Use **撤销** to end access entirely. Quitting stops screen sharing. The Mac retains an unexpired LAN pairing across ordinary restarts on the same local address. Re-pair after the certificate expires or the Mac LAN address changes. The app listens only on the selected private LAN address. If the Mac has multiple private addresses, pass the desired address via `open -a /absolute/path/PuraDesk.app --args <private-IPv4>`.

With a separately built [what-screen](https://github.com/kristofferaas/what-screen) executable, run `./scripts/build-mac-app.sh /absolute/path/to/what-screen` and check **自适应镜像并遮黑选中的物理屏**. PuraDesk uses Quartz to make the selected physical screen mirror a viewport-sized display and ScreenCaptureKit to keep the local blackout layer out of the stream. macOS Accessibility authorization allows it to reposition visible windows when WindowServer moves them during reconfiguration; if repositioning is unavailable, the preview can fall back to the physical display's original proportions. Quitting, revoking the device, or ending its session restores the display. The external display provider is launched in isolated temporary state.

## Diagnostics and workspace layout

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

