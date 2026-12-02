# PuraDesk contributor guide

## Non-negotiable architecture rules

- UI and product logic depend on `Transport`, never on sockets or discovery APIs.
- Discovery returns candidates; identity is a persistent `DeviceID` plus public key. An IP address is never identity.
- Control and video use separate logical channels with independent backpressure.
- A transport is not trusted until mutual authentication completes. Never expose an unauthenticated control endpoint to the public Internet.
- Public-network support must be added as a `Transport` implementation (`VPN`, `P2P`, or `Relay`), not by weakening LAN security.
- Use public, documented platform APIs. Mark anything not compiled on the installed SDK as `SDK_VERIFY`; mark hardware-only claims as `DEVICE_VERIFY`.

## Repository layout

- `macos/PuraDeskHost`: Swift Package for the Mac host and shared wire protocol.
- `harmony`: ArkTS/ArkUI client.
- `protocol`: language-neutral protocol contract and fixtures.
- `docs`: research and verification records.

## Definition of done

Run `./scripts/check.sh`. A platform feature is complete only after its relevant build and, where required, real-device check is recorded in `docs/VALIDATION.md`.


## Project documentation

Use [the documentation index](docs/README.md) and keep the [active task list](docs/story/v0.1-task-list.md) current with each delivery. Update the affected story or defect in the same change. Record build evidence, real-device verification and user acceptance separately in `docs/VALIDATION.md`.
