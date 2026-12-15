# Discord Drover (Proxy Settings for Discord)

> Fork of [hdrover/discord-drover](https://github.com/hdrover/discord-drover) with community fixes integrated:
> - Discord `1.0.9273+` updater proxy support (`Internet Settings` registry hook, PR #84)
> - Thread-safe Delphi/FPC memory manager initialization (`IsMultiThread := True`, PR #89)
> - Automatic x64/x86 DLL selection for fresh Discord installs & child process `--proxy-server` stripping (PR #86)
> - Discord Phoenix (`phoenix-*`, Rust client) support via `CoreMessaging.dll` & WinHTTP proxy hook (PR #87)
> - Automated FPC/Lazarus GitHub Actions builds

Discord Drover is a program that forces the Discord application for Windows to use a specified proxy server (HTTP or SOCKS5) for TCP connections (chat, updates). This may be necessary because the original Discord application lacks proxy settings, and the global system proxy is also not used.

Additionally, the program slightly modifies Discord's outgoing UDP traffic, which helps bypass some local restrictions on voice chats.

The program works locally at the specific process level (without drivers) and does not affect the operating system globally. This approach serves as an alternative to using a global VPN (such as TUN interfaces and others).

## Installation

The latest version of the program can be downloaded from the [latest release page](https://github.com/oviron/discord-drover/releases/latest).

### Automatic Installation

For an easier setup, use the included installer `drover.exe`. Run the program and fill in the proxy settings, then click **Install** to automatically place the necessary files in the correct folder.

In regions like the UAE, where Discord works but voice chat is blocked, you can use **Direct mode** to bypass voice chat restrictions without a proxy.

To uninstall the program and remove all associated files, run `drover.exe` again and click **Uninstall**.

### Manual Installation

If you prefer manual installation, copy the `drover.ini` file and the DLL build that matches your Discord architecture (`version.x64.dll` for 64-bit Discord or `version.x86.dll` for 32-bit Discord) into the folder containing `Discord.exe` (not `Update.exe`), renamed to `version.dll` — or `CoreMessaging.dll` for Phoenix (`phoenix-*`) folders. The `drover.exe` installer handles all of this automatically. The proxy is specified in `drover.ini` under the `proxy` parameter.

### Example `drover.ini` Configuration:

```ini
[drover]
; Proxy can use http or socks5 protocols
proxy = http://127.0.0.1:1080
```

- **proxy**: Defines the main proxy server to use for Discord (HTTP or SOCKS5). If left empty, no proxy will be used, but UDP manipulation will still occur to bypass voice chat restrictions (same as Direct mode in the installer).

## Features

- Forces Discord to use a specified proxy for TCP connections.
- Slight interference with UDP traffic for bypassing voice chat restrictions. In Direct mode, no proxy is used, only UDP manipulation is performed.
- Supports HTTP proxies with authentication (login and password).
- Works with the standard, Canary, PTB, and Phoenix (`phoenix-*`) Discord clients automatically.
- Supports Discord `1.0.9273+` updater and fresh 32-bit/64-bit installations.
- No drivers or system-level modifications are required.
- Works locally at the process level, offering an alternative to global VPN solutions.

## Optional `drover-packet.bin`

If a `drover-packet.bin` file is present, its contents are sent at the start of each new outgoing UDP connection, before the built-in UDP manipulation. This can help bypass voice chat restrictions on networks where the built-in manipulation alone is not enough.

The file is re-read before every new connection, so its contents can be edited or replaced while Discord is running. There is no need to restart Discord to try a different packet; starting a new voice connection is enough.

The file is optional. The built-in UDP manipulation is always performed. `drover-packet.bin` only adds an extra payload before it.
