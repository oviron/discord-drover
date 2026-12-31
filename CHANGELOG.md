# Changelog

Releases of this fork, `<upstream version>-oviron.<number>`. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). For the changes of the original, see [its releases](https://github.com/hdrover/discord-drover/releases).

## [Unreleased]

### Added

- Russian README, a screenshot of the window and a comparison with the Rust rewrite.

## [0.11-oviron.1] - 2026-12-30

Based on [hdrover/discord-drover v0.11](https://github.com/hdrover/discord-drover/releases/tag/v0.11). Coming from v0.10 or v0.11 of this fork, run `drover.exe` and click **Install** once.

### Added

- From the original: support for Discord Phoenix, the proxy for Discord's updater, and voice, video and screen sharing through a SOCKS5 proxy (`proxy-udp = 1`).
- The launcher of the original is built for both 64-bit and 32-bit Discord, like the DLL; the installer picks the right ones for every folder.
- The regression tests of the original and a test of the installer run on Windows in GitHub Actions, x64 and x86.

### Changed

- Phoenix is started through the launcher of the original instead of a `CoreMessaging.dll` in the `phoenix-*` folders.

### Removed

- The installer deletes the `CoreMessaging.dll` that v0.10 and v0.11 of this fork put into the `phoenix-*` folders.

The fork's earlier releases, [v0.10](https://github.com/oviron/discord-drover/releases/tag/v0.10) and [v0.11](https://github.com/oviron/discord-drover/releases/tag/v0.11), are different programs from the original's v0.10 and v0.11, despite the same numbers.

[Unreleased]: https://github.com/oviron/discord-drover/compare/v0.11-oviron.1...HEAD
[0.11-oviron.1]: https://github.com/oviron/discord-drover/compare/v0.11...v0.11-oviron.1
