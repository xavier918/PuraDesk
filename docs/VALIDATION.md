# Validation ledger

Updated 2026-12-01 (Asia/Shanghai).

| Capability | Status | Evidence / next action |
|---|---|---|
| Swift protocol library | COMPILED | 3 Swift Testing tests passed on macOS/Xcode 26.6 |
| Persistent host ID/P-256 proof | COMPILED | `puradesk-host --self-test` passed |
| ScreenCaptureKit enumeration | COMPILED | Runtime still requires Screen Recording permission |
| ScreenCaptureKit desktop frames | Runtime verified on Mac | `swift run --package-path macos/PuraDeskHost puradesk-host --capture-test` observed 86 complete frames in a 3-second sample on the development Mac |
| CGEvent input adapter | COMPILED | Runtime still requires Accessibility permission |
| Harmony project | SDK_VERIFY | DevEco/Harmony SDK not installed in this workspace |
| Three input layouts | SDK_VERIFY | ArkUI preview adds cycle and direct selection with a fixed upper pane. On device, verify key and trackpad sizes in each mode and reachability of the layout controls. |
| Pura X Max half-fold detection | DEVICE_VERIFY | Verify posture callbacks, angle range, transitions and lifecycle |
| Pura X Max crease coordinate | DEVICE_VERIFY | Compare API/window area with physical crease in all rotations |
| HUKS persistent identity | SDK_VERIFY + DEVICE_VERIFY | Implement after selecting available SDK API level |
| Hardware H.264 decode/60 FPS | DEVICE_VERIFY | Measure frame pacing, thermal throttling and latency |
| Tailscale on HarmonyOS | planned V0.4 | Validate VPN framework and distribution constraints |

No unchecked row is represented as production-ready.

