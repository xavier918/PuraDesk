# Validation ledger

- Status: maintained
- Owner: PuraDesk project team
- Created: 2026-12-01
- Updated: 2026-12-02 (Asia/Shanghai)

See the [active task list](story/v0.1-task-list.md) for scope and priorities.

| Capability | Status | Evidence / next action |
|---|---|---|
| Swift protocol library | COMPILED | 3 Swift Testing tests passed on macOS/Xcode 26.6 |
| Persistent host ID/P-256 proof | COMPILED | `puradesk-host --self-test` passed |
| ScreenCaptureKit enumeration | COMPILED | Runtime still requires Screen Recording permission |
| ScreenCaptureKit desktop frames | Runtime verified on Mac | `swift run --package-path macos/PuraDeskHost puradesk-host --capture-test` observed 86 complete frames in a 3-second sample on the development Mac |
| CGEvent input adapter | COMPILED | Runtime still requires Accessibility permission |
| Harmony project | COMPILED | DevEco 26.0.1 compiled and signed the HAP. |
| Three input layouts | DEVICE_VERIFIED | User confirmed layout switching on Pura X Max with the initial HAP. |
| Immersive window and connection panel | COMPILED; partial DEVICE_VERIFIED | The user's half-fold photo shows the status and navigation bars hidden and the fixed split near the hinge. Connection panel keyboard inset and rotation still need testing. SDK warns that hiding system bars is unavailable on 2-in-1. |
| Keyboard and trackpad proportions | DEVICE_VERIFY | Check wider special keys, two-line legends, the inverted-T arrow cluster, and the centered trackpad in half-fold mode. |
| LAN connectivity diagnostic | DEVICE_VERIFIED | On 2026-12-02 the user reported an authenticated HTTPS probe from Pura X Max to the Mac on Wi-Fi (716 ms total request time). The Mac independently rejected requests without the issued client certificate. This probe does not measure video or input latency. |
| JPEG desktop preview | COMPILED; DEVICE_VERIFY | Mac capture and authenticated frame fetch returned a 1280×800 JPEG; the same endpoint rejected an unauthenticated request. Signed HAP and new preview credentials were installed via USB. Device launch was blocked by lock screen (10106102); verify first frame, refresh and Stop Preview in half-fold mode. |
| ANSI keyboard proportions | COMPILED; DEVICE_VERIFY | Classic row weights, Mac-style special-key labels, inverted-T arrows and modifier highlighting. Verify the 12 physical-pixel bottom inset in keyboard-only mode and the 1.65:1 trackpad in both trackpad layouts. |
| Layout toolbar and key symbols | COMPILED; DEVICE_VERIFY | DevEco compiled and signed the icon toolbar and vector key legends. HAP installation succeeded on Pura X Max; the lock screen blocked launch. Verify layout cycling, direct selection and Return rendering once unlocked. |
| Glyph scaling and diagnostic profile reload | COMPILED; DEVICE_VERIFY | User photo showed undersized toolbar glyphs and disabled connection actions after reopening. The rebuild scales pixel-coordinate paths to the logical icon viewport and reloads the short-lived profile from the private sandbox. The signed HAP and valid profile were installed; the lock screen blocked launch. |
| Desktop fill and camera inset | COMPILED; DEVICE_VERIFY | User photo showed the desktop preview on Pura X Max with letterboxing and the camera overlapping the arrow cluster. The new signed HAP compiled, installed, and launched. Verify default cover, full-frame fallback and key clearance in half-fold mode. |
| Full-frame desktop and source selection | COMPILED; DEVICE_VERIFY | Reverted cover rendering after user confirmed it cropped the desktop. The HAP compiled, signed and installed. The Swift host listed both displays; an explicit capture on each did not produce a frame in the local smoke test (ScreenCaptureKit continuation warning). A matching source display and phone playback are still unverified. |
| Dynamic extended desktop | MAC_RUNTIME_VERIFIED; DEVICE_VERIFY | An isolated what-screen provider (upstream revision 43014cf) created the requested modes via the authenticated preview endpoint. Decoded SCStream JPEG dimensions matched the Mac display at 853×1280, 1280×853, and 1280×960 for portrait, landscape, and a folded viewport example. The viewport endpoint rejected a request without a client certificate. The provider changed the CoreGraphics display ID during mode changes; verify window placement across rotation. Signed HAP and profile installed via USB. Phone lock screen prevented launch (10106102); automatic fold/rotation, full usable window area and resize feedback remain for the device run. |
| Dynamic viewport sizing | USER_ACCEPTED (provisional) | On 2026-12-02 the user accepted the trial sizing and identified the displayed desktop as extended. Mirroring and physical display switching require separate acceptance. |
| Physical display mirror | MAC_RUNTIME_VERIFIED; DEVICE_VERIFY | Local mTLS integration test captured the built-in display at 1728×1080 (JPEG 1280×800) and external 29C1F-D at 2560×1080 (JPEG 1280×540). Distinct authorized clients kept independent selections. Hidden sources were rejected and revocation blocked the next request. Clients without a certificate were rejected during TLS. |
| Native Mac mirror manager | MAC_UI_VERIFIED; DEVICE_VERIFY | Ad-hoc-signed PuraDesk.app opened and showed both physical screens plus device controls. After Screen Recording authorization, its session granted the existing Pura X Max access to the built-in display and returned an authenticated JPEG. The external screen remained unchecked in the live app session. |
| Harmony mirror selector | COMPILED; DEVICE_VERIFY | The DevEco 26.0.1 signed HAP installed via USB. The new profile was transferred into the Pura X Max app sandbox and PuraDesk launched successfully. The phone then locked (10106102 on relaunch) before screen selection. Verify the screen list in fullscreen and half-fold layouts, physical screen switching, rotation and foreground app shortcut display. |
| Adaptive mirror / selected-screen blackout | MAC_RUNTIME_VERIFIED; DEVICE_VERIFY | Local authenticated requests produced 853×1280, 1280×853 and 1280×960 with physical sources, including the external display. In a pixel sample, the capture including the blackout layer was black (0/17120 lit samples), while the published frame excluding it had 17106/17120 lit samples. Release and revoke restored both physical modes and removed the virtual display. A synthetic window displaced from the external monitor caused a clean rollback to its original monitor and mode without Accessibility. Accessibility-driven repositioning and real device transitions remain unverified. |
| Fold and rotation transition | COMPILED; DEVICE_VERIFY | Signed HarmonyOS HAP compiled and installed by USB. Confirm the rounded moving light, isolated blurred background and expansion after the new frame on Pura X Max. |
| LAN pairing restart recovery | MAC_RUNTIME_VERIFIED; DEVICE_VERIFY | The reported 2300060 was traced to unmatched CA and server pin after a host restart. The current profile passed mutual TLS and matched the USB readback. A host restart test kept identical valid certificates and client profile while the revoked client still received 403. The locked phone could not complete a new app handshake. |
| macOS recording grant after rebuilding | SIGNATURE_VERIFIED; DEVICE_VERIFY | The UI showed PuraDesk enabled, but TCC logged a code requirement mismatch and the authenticated frame endpoint returned 503. A re-signed build with an incremented version retained the same Apple Development designated requirement. Installed the development-signed app and reset only its stale recording grant. First-frame verification requires the renewed grant. |
| Remote input on selected screen | COMPILED; TRANSPORT_VERIFIED; DEVICE_VERIFY | Both targets built and the signed Harmony HAP installed over USB. TLS integration with a capture/input fixture verified view-only devices were denied, control bound to the frame and display, stale selection rejected and revocation preserved viewing. The updated native Mac app retained recording permission and delivered an authenticated JPEG. Mac Accessibility, per-device control enabled for the live session, and verification of input delivery remain pending. |
| Combined trackpad sizing | COMPILED; DEVICE_VERIFY | Combined layout has slightly more trackpad height and an aspect ratio of 1.75:1. Trackpad-only remains 1.65:1. The signed HAP ran on Pura X Max. Harmony UI bounds measured 638×364 pixels (1.753:1) in the combined layout. |
| Pura X Max half-fold detection | DEVICE_VERIFY | Verify posture callbacks, angle range, transitions and lifecycle |
| Pura X Max crease coordinate | DEVICE_VERIFY | Compare API/window area with physical crease in all rotations |
| HUKS persistent identity | SDK_VERIFY + DEVICE_VERIFY | Implement after selecting available SDK API level |
| Hardware H.264 decode/60 FPS | DEVICE_VERIFY | Measure frame pacing, thermal throttling and latency |
| Tailscale on HarmonyOS | planned V0.4 | Validate VPN framework and distribution constraints |

No unchecked row is represented as production-ready.

