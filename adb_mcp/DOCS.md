# ADB MCP Server

Runs [brickproof-adb](https://github.com/st412m/brickproof-adb), an MCP server that lets an AI assistant look after your Android devices — TV boxes first, phones and tablets too — over ADB without bricking them: screenshots, input, apps, files and logs, with dry runs and package safety checks. This page covers running the app. The full reference is in the [brickproof-adb documentation](https://github.com/st412m/brickproof-adb/tree/main/docs).

## First run

1. Turn on debugging on the device: Developer options → Network debugging (on many TV boxes: ADB debugging). Developer options appear after tapping the build number seven times in the About screen of the settings.
2. Start the app and connect your assistant (below).
3. Tell the assistant "find my TV". It searches the Home Assistant host's networks and suggests what to connect; confirm the prompt to allow debugging on the TV screen, with "Always allow" checked. The device is remembered and connected again after every restart and update.

While the app runs, it also keeps remembered devices connected: about once a minute it reconnects one that dropped, for example after the TV restarted or lost power, and the entity of the Android TV integration comes back by itself on the integration's next retry, without a reload. A TV that shows the prompt to allow debugging is asked once and then left alone until you confirm the prompt on its screen. `adb_devices` marks paused addresses even while adb still lists them: `(paused: unauthorized)`, or `(paused: adb_disconnect)` after `adb_disconnect`. Listing does not end a pause. A manual `adb_connect` retries an existing unauthorized connection once to ask again, and ends the pause only after approval; restarting the app clears its in-memory pauses.

The search finds TV boxes on port 5555. Phones over Wi-Fi (Wireless debugging) are not found from inside Home Assistant: give the assistant the address and pairing code shown on the phone.

## Options

| Option | Default | What it does |
|---|---|---|
| `token` | empty | The secret in the connector URL. Leave it empty: the app generates one. |
| `devices` | `[]` | Devices connected at start, `ip` (port 5555) or `ip:port`, besides the ones the assistant connected. Usually not needed. |
| `allow_shell` | `false` | Lets the assistant run any command on a device (`adb_shell`), past every guard rail. |
| `allow_uninstall` | `false` | Allows package removal and uninstall-dialog intents through `adb_app`; removal still uses its safety checks, with APK backup attempted by default. |
| `log_requests` | `false` | Log requests and tool calls; typed-text and pairing-code arguments are masked, but error redaction leaves one-character secrets unchanged. |

Restart the app after changing an option. A refusal of a switched-off feature names the option to turn on here.

Files: `adb_push`, `adb_pull` and `adb_install` use `/media` and `/share`. Put an APK into either (the Samba share app shows them as `media` and `share`) and ask the assistant to install it: `adb_install` without a path lists what is there. Snapshots and APK backups of `adb_app` are kept in `/media/adb-mcp`. Pull refuses that store and server state/settings paths, and whole folders containing them: use a full unprotected file name or a separate folder. Push refuses state/settings sources; store APKs can still be pushed or installed.

## The token

- **Empty field:** on the next start the app generates a token, writes it into the field and shows the connector path and the Bearer line once in the log.
- **New token:** clear the field and restart. The connector URL changes: update it in every client.
- **Your own token** must be at least 32 characters of `A-Z a-z 0-9 . _ ~ -`.
- **A token from 1.x:** `changeme` is replaced with a generated token on the first start of 2.0 (the log warns; the connector URL changes). A shorter token or one with other characters keeps working, with a warning in the log on every start; clear the field to get a generated one.

If the app cannot write the field, the token stays in the app's data and the log says so.

## Connecting

The server listens on port 3200.

- **claude.ai and the Claude apps:** add a custom connector (**Settings → Connectors → Add custom connector**) with `https://<your-host>/private_<token>/mcp`. claude.ai connects from the internet, so publish port 3200 through a tunnel or a reverse proxy that terminates TLS; never without TLS.
- **Claude Code, Cursor and other clients:** `http://<ha-host>:3200/mcp` with the header `Authorization: Bearer <token>`.

A wrong path gets an empty 404, a wrong Bearer token 401.

## Upgrading from 1.x

- The connector URL stays the same unless the token was `changeme`.
- There are 17 tools: `adb_uninstall` was removed; use `adb_app action=uninstall` with `allow_uninstall` instead. The options keep their values (`allow_shell` stays as it was set); the adb keys in `/data/.android` stay, so devices do not ask again.
- Snapshots of 1.x in `/media/adb-mcp` are still found by `adb_app action=state` and `restore`; new ones are kept per device.
- New: the device search, remembered devices, the list of installable files, `Authorization: Bearer`.
- After the update, refresh the connector's tool list in the client and start a new chat.

## Coexistence with the Android TV integration

Android's `adbd` does not tolerate two independent ADB clients. The app runs an adb server on port 5037 that the `androidtv` integration can share: map `5037/tcp` in the app's network settings and point the integration at the Home Assistant host, port 5037. Never expose port 5037 beyond your network; the adb server has no authentication. Details: [coexistence with androidtv](https://github.com/st412m/ha-adb-mcp/blob/main/docs/coexistence-androidtv.md).

## Links

- [brickproof-adb documentation](https://github.com/st412m/brickproof-adb/tree/main/docs): [tools](https://github.com/st412m/brickproof-adb/blob/main/docs/tools.md), [safety](https://github.com/st412m/brickproof-adb/blob/main/docs/safety.md), [screen and input](https://github.com/st412m/brickproof-adb/blob/main/docs/screen-and-input.md), [security](https://github.com/st412m/brickproof-adb/blob/main/docs/security.md), [troubleshooting](https://github.com/st412m/brickproof-adb/blob/main/docs/troubleshooting.md)
- [Changelog](https://github.com/st412m/ha-adb-mcp/blob/main/adb_mcp/CHANGELOG.md)
- [License (MIT)](https://github.com/st412m/ha-adb-mcp/blob/main/LICENSE)
