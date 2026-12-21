# ADB MCP Server — Home Assistant App

A Home Assistant app that runs [brickproof-adb](https://github.com/st412m/brickproof-adb) on your Home Assistant server: Claude and other AI clients look after your Android devices — TV boxes first, phones and tablets too — through the [Model Context Protocol](https://modelcontextprotocol.io), without bricking them. The assistant sees the screen, taps and types, installs and manages apps, moves files and reads logs. Installing, disabling, uninstalling and wiping data are a dry run by default; the packages a device reports as essential cannot be disabled, uninstalled or wiped with `adb_app`; and what was disabled or uninstalled can be brought back as long as the snapshot and the APK backup are there. Wiped data cannot be brought back.

Home Assistant's built-in MCP Server integration exposes entities and Assist. This app talks to Android over ADB directly, below the level where entities exist, and the two work side by side.

## Requirements

| | |
|---|---|
| Home Assistant | OS or Supervised — anything that runs apps through Supervisor |
| Architecture | amd64, aarch64 (Raspberry Pi 4/5) |
| Network | port 3200/tcp; for claude.ai, a public HTTPS address in front of it |
| Devices | Android with network debugging, reachable from the Home Assistant host |

## Installation

From Home Assistant 2026.2 the menus say *Apps* and *App Store*; older versions say *Add-ons* and *Add-on Store*.

**1. Add this repository**

[![Open your Home Assistant instance and show the add app repository dialog with a specific repository URL pre-filled.](https://my.home-assistant.io/badges/supervisor_add_addon_repository.svg)](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2Fst412m%2Fha-adb-mcp)

Or by hand: **Settings → Apps → App Store → ⋮ → Repositories → + Add**, paste `https://github.com/st412m/ha-adb-mcp`, select **Add**.

*If the badge opens the App Store but no dialog appears, use the manual path.*

**2. Install and start**

Find **ADB MCP Server** in the store, select **Install**, leave `token` empty and select **Start**. On the first start the app generates a token, writes it into the `token` field and shows the connector path once in the log.

**3. Find your TV**

Turn on network debugging on the TV box, connect your assistant (below) and say "find my TV". Confirm the prompt to allow debugging on the TV screen, with "Always allow" checked.

## Configuration

| Option | Default | Description |
|---|---|---|
| `token` | empty | Empty: the app generates a token and saves it here. Clear it and restart for a new one. |
| `devices` | `[]` | Devices connected at start, `ip` or `ip:port`. Usually not needed: the assistant finds and remembers devices. |
| `allow_shell` | `false` | Lets the assistant run any command on a device, past every guard rail. |
| `allow_uninstall` | `false` | Allows package removal and uninstall-dialog intents through `adb_app`; other safety checks still apply to removal. |
| `log_requests` | `false` | Log requests and tool calls for debugging; see the security documentation for masking limits. |

## Connecting

- **claude.ai and the Claude apps:** `https://<your-host>/private_<token>/mcp` as a custom connector (**Settings → Connectors → Add custom connector**). claude.ai connects from the internet, so port 3200 must be reachable through HTTPS: a tunnel or a reverse proxy.
- **Claude Code, Cursor and other clients:** `http://<ha-host>:3200/mcp` with the header `Authorization: Bearer <token>`.

The token is a password: anyone who has it controls your connected devices.

## Documentation

- [App documentation](adb_mcp/DOCS.md) — first run, options, the token, connecting, upgrading from 1.x, the Android TV integration
- [brickproof-adb documentation](https://github.com/st412m/brickproof-adb/tree/main/docs) — tools, safety, screen and input, security, troubleshooting
- [Coexistence with the androidtv integration](docs/coexistence-androidtv.md)
- [Changelog](adb_mcp/CHANGELOG.md)

## Reporting problems

- Installing or updating the app, its options, the token field: [issues of this repository](https://github.com/st412m/ha-adb-mcp/issues).
- The tools, the guard rails, screenshots, the device search: [brickproof-adb issues](https://github.com/st412m/brickproof-adb/issues).

If unsure, open it here.

## License

[MIT](LICENSE)
