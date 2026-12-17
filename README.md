# noir-plugins

Plugins and starter adapter for [Noir Shell](https://github.com/noir-desktop/noir-shell).

## Why

Noir Shell users who want a custom bar widget often dig through host internals to piece together the `manifest.json` fields and `stdin`/`stdout` JSON contract. Copying code from the shell itself pulls in QML and host plumbing that an external adapter does not need. `noir-plugins` collects installable plugins alongside `hello-world`, a minimal working adapter you can link in or copy as a starting point.

## Plugins

| Plugin | ID | Description |
| --- | --- | --- |
| `hello-world` | `local.hello-world` | Minimal Python adapter returning a static greeting, showing the `apiVersion: 1` protocol in 25 lines. |

## Install

Requires [Noir Shell](https://github.com/noir-desktop/noir-shell) (`apiVersion: 1` plugin host) and Python 3 (for `hello-world`).

Clone the repository and symlink a plugin folder into your Noir Shell plugins directory:

```bash
git clone https://github.com/noir-desktop/noir-plugins.git
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins"
ln -s "$PWD/noir-plugins/hello-world" "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins/hello-world"
```

Then open Noir Shell **Settings -> Plugins**, click **Rescan**, and enable **Hello World**. You can also copy the folder instead of symlinking it.

## Usage

Test `hello-world` directly from the terminal before enabling it in the shell:

```bash
echo '{"apiVersion":1,"action":"refresh"}' | ./hello-world/run
```

Expected output:

```json
{"title": "Hello, world!"}
```

To build your own plugin, create a folder named `<id>` (lowercase letters, digits, and dashes) with two files:

1. `manifest.json` with `apiVersion` (`1`), `id` (matching the folder name), `name`, `version`, mandatory `icon` (a shipped Noir Shell icon name), and optional `refreshSeconds` (`30` to `3600`).
2. A user-owned executable named `run` (`chmod +x run`). It reads one JSON object from `stdin` (`{"apiVersion": 1, "action": "refresh"}`) and writes one JSON object to `stdout` (`{"title": "..."}`, with optional `detail` and up to four `actions`). The host discards `stderr`, enforces a 5-second timeout per run, and caps `stdout` at 32 KiB.

## Security

`hello-world/run` reads JSON from `stdin` without acting on it and writes `{"title": "Hello, world!"}` to `stdout`. It makes no network calls, writes no files, and spawns no subprocesses.

In Noir Shell, plugins are local executables that run with your user permissions only after you explicitly enable them in Settings. Discovery never executes `run`, and symlink targets must contain `manifest.json` and a user-owned executable `run`. Review any plugin before enabling it.

## Contributing

Issues and pull requests are welcome. Before opening a PR for a new plugin, verify that `manifest.json` matches your folder name and test `./<plugin>/run` from the terminal with `{"apiVersion":1,"action":"refresh"}` on `stdin`.

## License

This repository does not include a `LICENSE` file yet.
