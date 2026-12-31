<div align="center">

<a href="https://github.com/oviron/discord-drover"><img src="https://raw.githubusercontent.com/oviron/oviron/main/brand/banner-discord-drover.jpg" alt="Discord Drover: a maintained fork with 64-bit and 32-bit builds of the proxy for Discord on Windows" width="100%"></a>

# Discord Drover (Proxy Settings for Discord)

**English** · [Русский](README.ru.md)

[![Release](https://img.shields.io/github/v/release/oviron/discord-drover?style=flat-square&color=9D90FF&labelColor=162B3D)](https://github.com/oviron/discord-drover/releases/latest)
[![Build](https://img.shields.io/github/actions/workflow/status/oviron/discord-drover/build-release.yml?branch=master&style=flat-square&label=build&labelColor=162B3D)](https://github.com/oviron/discord-drover/actions/workflows/build-release.yml)
[![Windows](https://img.shields.io/badge/Windows-64--bit-2B6CB0?style=flat-square&labelColor=162B3D)](#installation)
[![Fork of hdrover/discord-drover](https://img.shields.io/badge/fork%20of-hdrover%2Fdiscord--drover-2B6CB0?style=flat-square&labelColor=162B3D)](https://github.com/hdrover/discord-drover)

[Download](https://github.com/oviron/discord-drover/releases/latest) · [What the fork adds](#what-this-fork-adds) · [Which one to choose](#which-one-to-choose) · [Troubleshooting](#troubleshooting)

</div>

Discord Drover is a program that forces the Discord application for Windows to use a specified HTTP or SOCKS5 proxy, with optional UDP proxying for voice, video, and screen sharing. This may be necessary because the original Discord application lacks proxy settings, and the global system proxy is also not used.

Additionally, the program slightly modifies Discord's direct outgoing UDP traffic, which helps bypass some local restrictions on voice chats.

The program works locally at the specific process level (without drivers) and does not affect the operating system globally. This approach serves as an alternative to using a global VPN (such as TUN interfaces and others).

**Status:** maintained fork of [hdrover/discord-drover](https://github.com/hdrover/discord-drover), based on its v0.11. Every build is tested on Windows against an imitation of Discord, 64-bit and 32-bit. v0.11-oviron.1 has not been checked with the real Discord or a live call.

<p align="center"><img src="docs/screenshots/window.png" width="360" alt="The Discord Drover window: HTTP, SOCKS5 or Direct, host name and port, login and password, a checkbox for voice and video through the proxy, and the Install and Uninstall buttons"></p>

## What this fork adds

- Builds for both 64-bit and 32-bit Discord; the installer picks the right one for every folder.
- Discord is also looked for in `%LOCALAPPDATA%` when the registry does not lead to it.
- The sources also build with Free Pascal / Lazarus, and GitHub Actions builds and tests them on Windows.

Everything else comes from the original. Changes of this fork are listed in [CHANGELOG.md](CHANGELOG.md).

## Which one to choose

| | [discord-drover](https://github.com/oviron/discord-drover) (this one) | [discord-drover-rs](https://github.com/oviron/discord-drover-rs) |
| --- | --- | --- |
| What it is | Fork of the original Pascal code that merges its releases | Rewrite in Rust |
| Download | A zip: `drover.exe` and the files it needs beside it | One `drover.exe` |
| Installation | Window, or copying the files by hand | Window or command line |
| Proxy modes | HTTP, SOCKS5, SOCKS5 with voice (UDP), Direct | The same |
| Discord | 64-bit and 32-bit, Electron and Phoenix | The same |
| License | None: the original has not published one | MIT |

Take this one if you prefer the original code or want to place the files yourself. Take the Rust version if you want a single file, a command line or an open-source license. Do not install both at once: to switch, click **Uninstall** in one, then **Install** in the other.

## Features

- Supports both native **Discord Phoenix** (`phoenix-*`) and classic Electron (`app-*`) clients, as well as the new Discord updater.
- Forces Discord to use a specified proxy for TCP connections.
- Optionally routes voice, video, and screen sharing (UDP) through a SOCKS5 proxy.
- Slight interference with direct UDP traffic for bypassing voice chat restrictions. In Direct mode, no proxy is used, only UDP manipulation is performed.
- Supports HTTP proxies with authentication (login and password). SOCKS5 proxies with authentication are not supported.
- No drivers or system-level modifications are required.
- Works locally at the process level, offering an alternative to global VPN solutions.
- Supports Discord Canary and PTB versions in addition to the main version.

## Installation

Download the zip from the [latest release page](https://github.com/oviron/discord-drover/releases/latest). The installer needs 64-bit Windows; Discord itself may be 64-bit or 32-bit.

### Automatic Installation

1. Unpack the whole zip into a folder of its own, not into Discord's folder.
2. Exit Discord completely, including its icon in the system tray.
3. Run `drover.exe` and fill in the proxy settings.
4. Click **Install**. It places the necessary files in the correct folders.

In regions like the UAE, where Discord works but voice chat is blocked, you can use **Direct mode** to bypass voice chat restrictions without a proxy.

### Manual Installation

The zip has two builds of each file: `x64` for 64-bit Discord, which is the current one, and `x86` for the old 32-bit one. Match each file to the Discord program it works with: the root folder and the `app-*` subfolders may differ.

1. Exit Discord completely.
2. Open Discord's root folder: `%LOCALAPPDATA%\Discord\`, `DiscordCanary` or `DiscordPTB`.
3. Copy `drover.ini`, `version.x64.dll` and `drover-launcher.x64.bin` (or the `x86` ones) into it. Rename the last two to `version.dll` and `drover-launcher.bin`.
4. If the root folder has a `Discord.exe` (`DiscordCanary.exe`, `DiscordPTB.exe`), rename it to `Discord_orig.exe`. Then make a copy of `drover-launcher.bin` and give it the old name of that file. Keep `drover-launcher.bin` as a backup for updates. If there is no such file, skip this step.
5. For each `app-*` subfolder, copy in the `version.x64.dll` or `version.x86.dll` that matches the Discord program in that subfolder, and rename it to `version.dll`.

Proxy settings are configured in the `drover.ini` file.

## Configuration

Example `drover.ini`:

```ini
[drover]
; Proxy can use http or socks5 protocols
proxy = http://127.0.0.1:1080
; Set to 1 to send voice and video through the proxy too (needs socks5 with UDP support)
proxy-udp = 0
```

- **proxy**: Defines the main proxy server to use for Discord (HTTP or SOCKS5). If left empty, no proxy will be used, but UDP manipulation will still occur to bypass voice chat restrictions (same as Direct mode in the installer).
- **proxy-udp**: Set to `1` to route voice, video, and screen sharing (UDP) through the proxy as well. Requires a `socks5://` proxy without authentication that supports `UDP ASSOCIATE`. When enabled, voice and video are never sent directly, so calls will not connect if the proxy is unreachable or lacks UDP support.

The login and password of an HTTP proxy are stored in `drover.ini` as plain text.

### Optional `drover-packet.bin`

If a `drover-packet.bin` file is present, its contents are sent at the start of each new outgoing UDP connection, before the built-in UDP manipulation. This can help bypass voice chat restrictions on networks where the built-in manipulation alone is not enough.

The file is re-read before every new connection, so its contents can be edited or replaced while Discord is running. There is no need to restart Discord to try a different packet; starting a new voice connection is enough.

The file is optional. For direct UDP traffic, the built-in manipulation is always performed, and `drover-packet.bin` only adds an extra payload before it.

## Update and uninstall

To **update**, unpack the new release, exit Discord, run the new `drover.exe` and click **Install**. Coming from v0.10 or v0.11 of this fork, do this once as well: it also removes the old `CoreMessaging.dll` from the `phoenix-*` folders.

**Install** writes the same settings to every Discord it finds: stable, Canary and PTB. If yours differ, save `drover.ini` from each Discord root folder first and put it back afterwards.

To **uninstall**, exit Discord, run `drover.exe` again and click **Uninstall**. This restores the original `Discord.exe` and removes all associated files from Discord's folders. The folder you unpacked stays, with a `drover.ini` that holds your last settings; delete it yourself.

## Troubleshooting

- **Voice does not connect with the UDP checkbox on**: the proxy is down or does not allow UDP. In Xray, the SOCKS inbound needs `"udp": true`.
- **The Discord shortcut shows Drover's icon**: newer shortcuts take the icon from `Discord.exe`. In the shortcut's **Properties**, click **Change Icon** and choose `Discord_orig.exe` in the same folder.
- **An antivirus complains**: Drover loads a DLL into Discord and is not signed, and [heuristic scanners may flag that](https://github.com/hdrover/discord-drover/issues/95). You can build it yourself from this repository.

## Development

GitHub Actions builds everything with Free Pascal 3.2.2 and Lazarus 4.2. The same commands for the 64-bit build, with `fpc` and `lazbuild` on `PATH`:

```bash
mkdir -p dist/build units
fpc -Mdelphiunicode -Px86_64 -Twin64 -O2 -CX -XX -Xs -Fu. -FUunits -odist/build/version.x64.dll drover.dpr
fpc -Mdelphiunicode -Px86_64 -Twin64 -O2 -CX -XX -Xs -Fu. -FUunits -odist/build/drover-launcher.x64.bin launcher/launcher.dpr
lazbuild --build-mode=Release installer/drover.lpi
```

The 32-bit DLL and launcher are built with the 32-bit Lazarus and `-Pi386 -Twin32`; see the [build workflow](.github/workflows/build-release.yml). The Delphi projects of the original are kept in the repository, but this fork's CI does not build them.

The tests are described in [tests/README.md](tests/README.md).

[Contributing](https://github.com/oviron/.github/blob/main/CONTRIBUTING.md) · [Security](https://github.com/oviron/.github/blob/main/SECURITY.md)

## Related projects

- [hdrover/discord-drover](https://github.com/hdrover/discord-drover): the original, by [@hdrover](https://github.com/hdrover).
- [oviron/discord-drover-rs](https://github.com/oviron/discord-drover-rs): the Rust rewrite, see [Which one to choose](#which-one-to-choose).

## Credits

Discord Drover is the work of [@hdrover](https://github.com/hdrover). API hooking is done with [DDetours](https://github.com/MahdiSafsafi/DDetours) by Mahdi Safsafi; its files are under the Mozilla Public License 2.0.

Not affiliated with Discord Inc.
