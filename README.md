# noir-plugins

Plugins and starter adapter for [Noir Shell](https://github.com/noir-desktop/noir-shell).

## Why

Noir Shell users who want a custom bar widget often dig through host internals to piece together the `manifest.json` fields and `stdin`/`stdout` JSON contract. Copying code from the shell itself pulls in QML and host plumbing that an external adapter does not need. `noir-plugins` collects installable plugins alongside `hello-world`, a minimal working adapter you can link in or copy as a starting point.

## Plugins

| Plugin | ID | Description |
| --- | --- | --- |
| `hello-world` | `local.hello-world` | Minimal Python adapter returning a static greeting, showing the `apiVersion: 1` protocol in 25 lines. |
| `ai-usage` | `local.ai-usage` | AI provider quota, resets, and usage windows for Claude, Codex, Antigravity, and Muse. |
| `pomodoro` | `local.pomodoro` | Focus sessions, short and long breaks, and standalone countdown timers. |
| `umbriel-scratchpad` | `local.umbriel-scratchpad` | Umbriel scratchpads that hold windows, with bar count and a toggle panel. |
| `clipboard` | `local.clipboard` | Search, copy, delete, or clear clipboard history in Noir Launcher. |
| `obsidian-note` | `local.obsidian-note` | Search notes and create new notes through Obsidian. |
| `translate` | `local.translate` | Translate search text and copy the result. |
| `cava-visualizer` | `local.cava-visualizer` | Live Cava spectrum as a desktop widget card, in bars or line shape. |

The `umbriel-scratchpad` plugin is native QML and requires Umbriel 1.1 or newer.

## Install

Requires [Noir Shell](https://github.com/noir-desktop/noir-shell) (`apiVersion: 1` plugin host) and Python 3.10 or newer. Pomodoro requires the Noir Shell host with action and countdown support. Plugin settings require the Noir Shell release that includes per-plugin settings. Install `notify-send` to receive completion notifications.

Clone the repository and symlink a plugin folder into your Noir Shell plugins directory:

```bash
git clone https://github.com/noir-desktop/noir-plugins.git
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins"
ln -s "$PWD/noir-plugins/hello-world" "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins/hello-world"
```

Then open Noir Shell **Settings -> Plugins**, click **Rescan**, and enable **Hello World**. You can also copy the folder instead of symlinking it.

Install Pomodoro with the same method:

```bash
ln -s "$PWD/noir-plugins/pomodoro" "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins/pomodoro"
```

Rescan and enable **Pomodoro**.

Install Umbriel Scratchpad with the same symlink method:

```bash
ln -s "$PWD/noir-plugins/umbriel-scratchpad" "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins/umbriel-scratchpad"
```

## Usage

### Pomodoro

Click the Pomodoro bar icon to open the panel. Start a 25-minute focus session, take a 5-minute break, or take a 15-minute break after four completed focus sessions. Start each phase manually. Pause, resume, reset, or skip the current phase using the panel controls.

Edit Pomodoro in the Pomodoro page in Noir Shell Settings. Settings are stored in `pomodoro.json` beside `config.json`: `focus_minutes` defaults to 25 (1 to 120), `short_break_minutes` defaults to 5 (1 to 60), `long_break_minutes` defaults to 15 (1 to 120), `sessions_before_long_break` defaults to 4 (2 to 8), and `notify` defaults to `true`. Running or paused phases keep their current duration; new durations apply at the next phase or after Reset.

Choose **Focus**, **Short break**, **Long break**, or **Timer** from the tabs. Mode tabs are locked while a countdown is running or paused. Reset, skip, or complete the current countdown to select another mode. Enter a duration such as `90s`, `10m`, `1h30`, or `1:30` in Timer mode, followed by an optional description. The last four timers are available when no timer is set. Add a minute to the current timer with **+1 min**.

Add Pomodoro from the Widgets page to place a compact clock on the desktop. Both surfaces share the same countdown. The horizontal bar shows the countdown. Middle-click the Pomodoro bar item to start, pause, or resume the current countdown. The native QML panel shows the remaining time inside a circular progress indicator, including while paused. The plugin saves state between shell restarts and sends a desktop notification when a phase ends, if `notify-send` is available.

### Umbriel Scratchpad

The Umbriel Scratchpad bar item shows the number of scratchpads that currently hold windows. Visible scratchpads use the primary accent; hidden or empty state uses the muted state. Open the panel to list only scratchpads with windows, with visible scratchpads first. Each row shows the app icon, scratchpad name, window title and visible or hidden state. Click a row, or press Enter or Space, to show or hide that scratchpad through Umbriel. Empty scratchpads stay hidden until they hold a window.

### AI Usage

Install `ai-usage` using the same symlink procedure, then enable **AI Usage** in the Plugins settings. It requires Noir Shell with native QML plugin support, curl 7.84 or newer, and flock from util-linux. Antigravity and Muse also require their respective CLI programs.

Open the bar item to view quota windows, time until reset, usage pace and extra usage. Select a provider in the panel or middle-click the bar item to cycle providers. The refresh button respects provider cooldowns. Add AI Usage from the Widgets page to place its desktop card: provider tabs plus the selected provider's windows, sharing the selection with the bar item and the panel.

Configure the plugin on its own AI Usage page in Noir Shell Settings. Values live in `$XDG_CONFIG_HOME/noir-shell/ai-usage.json` (default `~/.config/noir-shell/ai-usage.json`). If that file does not exist, valid `ai_usage` values in the shell `config.json` migrate once into `ai-usage.json`; the shell config is never edited or deleted.

| Key | Default |
| --- | --- |
| `show_codex`, `show_agy`, `show_muse` | `true` |
| `bar_provider` | `"claude"` |
| `poll_minutes` | `5` (2 to 60) |
| `claude_user_agent` | `"claude-cli/2.1.281 (external, cli)"` |

### Cava Visualizer

Link the `cava-visualizer` folder into the plugins directory, then enable **Visualizer** in the Plugins settings. It requires a Noir Shell release with the `widgets` plugin surface. Add it on the Widgets page in Settings; the card drags, drops and moves like the built-in cards.

The card draws the shell's shared 24-band Cava frame while music plays and idles with flat bars and a "Nothing playing" caption otherwise. The plugin never spawns its own Cava process. Configure the shape (`bars` or `line`) and the color (`accent`, `secondary` or `foreground`) on its settings page.

### Launcher providers

Link the `clipboard`, `obsidian-note` and `translate` folders into the plugins directory, then enable them in the Plugins settings. They require Noir Launcher and a host with the launcher surface contract.

Clipboard uses `cliphist` and `wl-copy`. Enter copies an entry, Delete removes it from history, and the Clear clipboard history row wipes the history. Obsidian Notes opens notes from `OBSIDIAN_VAULT` (default `~/Notes`) and offers a creation row for the current query. Translate uses `curl` and `wl-copy`; enter `en:pt hello` to select languages, or type text for automatic source detection and Portuguese output.

### Hello World

Test `hello-world` directly from the terminal before enabling it in the shell:

```bash
echo '{"apiVersion":1,"action":"refresh"}' | ./hello-world/run
```

Expected output:

```json
{"title": "Hello, world!"}
```

To build your own plugin, create a folder named `<id>` (lowercase letters, digits, and dashes) with two files:

1. `manifest.json` with `apiVersion` (`1`), `id` (matching the folder name), `name`, `version`, mandatory `icon` (a shipped Noir Shell icon name), optional `refreshSeconds` (`30` to `3600`), and optional `background` (boolean, requires `refreshSeconds`).
2. A user-owned executable named `run` (`chmod +x run`). It reads one JSON object from `stdin` (`{"apiVersion": 1, "action": "refresh"}`) and writes one JSON object to `stdout` (`{"title": "..."}`, with optional `detail`, up to four `actions`, and optional `deadlineMs` in Unix milliseconds, and the optional `durationMs` and `remainingMs` pair for circular progress). The host discards `stderr`, enforces a 5-second timeout per run, and caps `stdout` at 32 KiB.

### Native QML plugins

For a long-running service or custom panel, set `kind` to `"qml"` in the manifest and provide `Plugin.qml` in the plugin folder. The host instantiates it once when enabled and destroys it when disabled. Declare the required properties `pluginVersion` (string), `theme` (var), and `configDir` (string).

Expose optional `barIcon`, `barText`, `barColor`, `barProgress` (0 to 1), `barOpacity`, `barDescription`, and `tooltipRows` for the bar. A `cycle(step)` method supports middle-click and arrow-key cycling. Expose `panelWidth` and `panelComponent` (a QML Component containing the panel body) for the panel. The host provides `panelOpen` if the body declares it. For the `widgets` surface, expose `widgetWidth` and `widgetHeight` (the card size in px) and `widgetComponent` (a QML Component with the card body); set `widgetInteractive` to `true` when the card needs clicks, since the default `false` leaves it click-through outside edit mode. Set `wantsSpectrum` to `true` and declare `property var spectrum` to receive the shell's 24-band Cava frame on every frame. Use the supplied theme object for colors.

Native plugins import Noir UI through the `noir-ui` link the host keeps inside the plugin folder: on every rescan the shell points `<plugin>/noir-ui` at its own Noir UI copy, so every QML import still resolves inside the plugin folder. Never vendor Noir UI inside a plugin; a real `noir-ui` file or directory owned by you always wins over the host link.

### Settings

A plugin can declare an optional `settings` array in `manifest.json`. Noir Shell renders one Settings page and stores resolved values in `$XDG_CONFIG_HOME/noir-shell/<id>.json`, never in the shell `config.json`. Fields support `boolean`, `integer`, `enum`, and `string` types with a required `default`; integers add `min` and `max`, enums add two to twelve options, and strings can set `maxLength` from 1 to 200.

Pomodoro declares the same settings shown on its page in this manifest example:

```json
"settings": [
  {"key":"focus_minutes","type":"integer","label":"Focus length (minutes)","default":25,"min":1,"max":120},
  {"key":"notify","type":"boolean","label":"Desktop notification when a phase ends","default":true}
]
```

## Security

The Translate provider sends query text to the Google Translate HTTPS endpoint at `translate.googleapis.com`, including when launcher-wide searches query enabled providers. Clipboard reads the local cliphist history and changes the Wayland clipboard on activation. Obsidian Notes reads note paths in the configured vault and invokes the local Obsidian URI handler to open or create notes.

`hello-world/run` reads JSON from `stdin` without acting on it and writes `{"title": "Hello, world!"}` to `stdout`. It makes no network calls, writes no files, and spawns no subprocesses.

In Noir Shell, plugins are local executables that run with your user permissions only after you explicitly enable them in Settings. Discovery never executes `run`, and symlink targets must contain `manifest.json` and a user-owned executable `run`. Review any plugin before enabling it.

Pomodoro stores its countdown state in SQLite under `$XDG_STATE_HOME/noir-shell/pomodoro/` (default `~/.local/state/noir-shell/pomodoro/`). It makes no network calls. It invokes `notify-send` with fixed arguments through the local desktop notification service on completion. The shell must be running and the plugin enabled to deliver timely notifications.

Plugin settings files hold no secrets and are parsed as data. AI Usage writes only `ai-usage.json`, once to migrate valid legacy `ai_usage` values, and never edits `config.json` after that. Host settings are passed to adapter stdin as one JSON object and never interpolated into a shell command.

AI Usage is a native QML plugin. It runs in the shell process only while enabled. It reads Claude credentials from `~/.claude/.credentials.json` and polls `https://api.anthropic.com/api/oauth/usage`. Codex credentials come from `~/.codex/auth.json` and requests go to `https://chatgpt.com/backend-api/wham/usage`. Tokens and account IDs are passed to curl through stdin and kept out of logs and process arguments. Antigravity and Muse use fixed CLI commands for their own usage data. Their authentication remains with those CLIs. Quickshell cache files hold normalized usage and cooldown timestamps. Flock coordinates concurrent polling. HTTP 429 responses respect Retry-After, and requests have timeouts.

Umbriel Scratchpad runs `umbriel subscribe windows` and `umbriel msg scratchpad-toggle <name>` with fixed arguments. It reads window titles and app ids only to display the panel and stores no scratchpad state or window data.

Noir UI comes from the shell: the host links its own copy into each native plugin folder, so plugins never vendor it. The icon names in `NoirUi.Icon` resolve against that copy.

## Contributing

Run the adapter tests with `python3 -m unittest discover -s tests`. Run the AI Usage logic tests with `QT_QPA_PLATFORM=offscreen qmltestrunner -input ai-usage/tests`.

Issues and pull requests are welcome. Before opening a PR for a new plugin, verify that `manifest.json` matches your folder name and test `./<plugin>/run` from the terminal with `{"apiVersion":1,"action":"refresh"}` on `stdin`.

## License

This repository does not include a `LICENSE` file yet.
