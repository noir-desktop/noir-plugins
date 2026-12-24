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
| `tasks` | `local.tasks` | To-do lists with a desktop card, a bar panel, and `/task` launcher rows to add and complete tasks. |
| `notes` | `local.notes` | Notebook list with search and an inline editor, a bar panel, and `/note` launcher rows for quick notes. |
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

### Tasks

Link the `tasks` folder into the plugins directory, then enable **Tasks** in the Plugins settings. Add Tasks from the Widgets page to place its card on the desktop: the title row shows the task count and a Clear done link, chips filter by list with open counts, and the add field understands `#list` to file a task (`Buy milk #errands` creates the list on first use). Circle checkboxes complete tasks into the collapsible Completed section. The same body shows in the bar panel, which opens from the Tasks bar item (icon with the open count, tooltip `Tasks: N open`); a task added in the panel appears in the card and the other way round.

From Noir Launcher, type `/task buy milk #errands` and press Enter to add the task, type `/task` to list open tasks, and complete or delete rows without leaving the launcher. The slash command is configurable: set the plugin `command` setting to answer a different command such as `/todo`.

### Notes

Link the `notes` folder into the plugins directory, then enable **Notes** in the Plugins settings. Add Notes from the Widgets page to place its card on the desktop: note rows show the title, the age, and a one-line preview. Chips filter by notebook, the search button opens a field that filters as you type, and pressing `+` opens the inline editor with the title focused. Edits save after a short idle delay and on back or Escape; the delete button asks for confirmation in place. The same body shows in the bar panel, which opens from the Notes bar item (tooltip `Notes: N notes`).

From Noir Launcher, type `/note call mum about dinner #home` and press Enter to create a quick note in the `home` notebook (created on first use); the note title derives from the first line of the text. Type `/note` to list recent notes, copy a row to the clipboard, or delete several notes in a row without leaving the launcher. Copying needs `wl-clipboard` (`wl-copy`) installed. The slash command is configurable through the plugin `command` setting. Neither plugin needs changes in Noir Launcher itself: the launcher forwards every query to enabled providers, and the slash keeps these rows out of general search.

User content lives in `$XDG_DATA_HOME/noir-shell/tasks/tasks.sqlite3` (default `~/.local/share/noir-shell/tasks/tasks.sqlite3`) and `$XDG_DATA_HOME/noir-shell/notes/notes.sqlite3`. Restarting the shell keeps every task and note.

### Umbriel Scratchpad

The Umbriel Scratchpad bar item shows one icon per scratchpad that currently holds windows, mirroring the system tray. Click an icon to show its scratchpad, click again to hide it; a dot marks visible scratchpads and hidden ones stay in the bar so they can be reopened. Hovering an icon shows a tooltip with that scratchpad's name and state. On a vertical bar the icons stack in one column. Right-click an icon to open the panel, which lists only scratchpads with windows, with visible scratchpads first. Each row shows the app icon, scratchpad name, window title and visible or hidden state. Click a row, or press Enter or Space, to show or hide that scratchpad through Umbriel. Empty scratchpads stay hidden until they hold a window. Disable **Show every app in the bar** in the plugin settings to collapse the bar back to a single count icon that opens the panel.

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

Expose optional `barIcon`, `barText`, `barColor`, `barProgress` (0 to 1), `barOpacity`, `barDescription`, and `tooltipRows` for the bar. A `cycle(step)` method supports middle-click and arrow-key cycling. A plugin can render its own bar content instead of the single icon by exposing `barComponent` (a QML Component with one icon per item, like the system tray row): the host shows it in place of the single icon, sets `vertical` and `suppressTooltips` on the loaded item when present, and opens the panel when the item emits `requestPanel()`. The item may expose `hoveredCell` (the icon under the pointer) with a `tooltipRows` property on each icon, and the host shows a tooltip for that icon only. Expose `panelWidth` and `panelComponent` (a QML Component containing the panel body) for the panel. The host provides `panelOpen` if the body declares it. For the `widgets` surface, expose `widgetWidth` and `widgetHeight` (the card size in px) and `widgetComponent` (a QML Component with the card body); set `widgetInteractive` to `true` when the card needs clicks, since the default `false` leaves it click-through outside edit mode. Set `widgetKeyboard` to `true` when the card needs typing: the host gives the card on-demand keyboard focus, so a click on a text field delivers key presses and Escape or a click elsewhere releases it. While a field has focus, set `widgetTyping` to `true`; on compositors that grant no on-demand focus to Bottom-layer windows the host raises that card window to the Top layer until `widgetTyping` returns to `false`. Set `wantsSpectrum` to `true` and declare `property var spectrum` to receive the shell's 24-band Cava frame on every frame. Use the supplied theme object for colors.

Native plugins import Noir UI through the `noir-ui` link the host keeps inside the plugin folder: on every rescan the shell points `<plugin>/noir-ui` at its own Noir UI copy, so every QML import still resolves inside the plugin folder. Never vendor Noir UI inside a plugin; a real `noir-ui` file or directory owned by you always wins over the host link.

### Using another backend

Tasks and Notes keep a store boundary so a fork can point them at another backend (for example a personal API) without touching the QML. Each plugin holds two Python modules: `store.py` (the `Store` class with all SQL and the schema) and `tasks.py` / `notes.py` (request validation, response shaping, and the `invoke(action, request)` function used by `run`). `run` only validates the request envelope and calls the adapter module.

The extension point is the `Store` methods (`refresh`, `add`, `toggle`, `delete`, `clear_done`, `add_list`, `delete_list` for tasks; `refresh`, `get`, `add`, `update`, `delete`, `add_notebook`, `delete_notebook` for notes) and the JSON actions they serve (`refresh`, `add`, `toggle`, `delete`, `clear_done`, `add_list`, `delete_list` for tasks; `refresh`, `get`, `add`, `update`, `delete`, `add_notebook`, `delete_notebook`, (`refresh`, `get`, `add`, `update`, `delete`, `add_notebook`, `delete_notebook`, plus `launcher.query` and `launcher.activate` for both). A fork keeps `run`, the JSON contract, and the QML unchanged and replaces only `store.py`. Keep the fork in its own repository and read credentials from the plugin settings or an environment file, never from source.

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

Tasks and Notes make no network calls. Tasks stores to-do lists in SQLite under `$XDG_DATA_HOME/noir-shell/tasks/` (default `~/.local/share/noir-shell/tasks/`); Notes stores notebooks in SQLite under `$XDG_DATA_HOME/noir-shell/notes/`. Neither spawns a subprocess besides its own adapter, except that copying a note runs `wl-copy` with fixed arguments and the note body on stdin. Every user string renders as plain text.

Plugin settings files hold no secrets and are parsed as data. AI Usage writes only `ai-usage.json`, once to migrate valid legacy `ai_usage` values, and never edits `config.json` after that. Host settings are passed to adapter stdin as one JSON object and never interpolated into a shell command.

AI Usage is a native QML plugin. It runs in the shell process only while enabled. It reads Claude credentials from `~/.claude/.credentials.json` and polls `https://api.anthropic.com/api/oauth/usage`. Codex credentials come from `~/.codex/auth.json` and requests go to `https://chatgpt.com/backend-api/wham/usage`. Tokens and account IDs are passed to curl through stdin and kept out of logs and process arguments. Antigravity and Muse use fixed CLI commands for their own usage data. Their authentication remains with those CLIs. Quickshell cache files hold normalized usage and cooldown timestamps. Flock coordinates concurrent polling. HTTP 429 responses respect Retry-After, and requests have timeouts.

Umbriel Scratchpad runs `umbriel subscribe windows` and `umbriel msg scratchpad-toggle <name>` with fixed arguments. It reads window titles and app ids only to display the panel and stores no scratchpad state or window data.

Noir UI comes from the shell: the host links its own copy into each native plugin folder, so plugins never vendor it. The icon names in `NoirUi.Icon` resolve against that copy.

## Contributing

Run the adapter tests with `python3 -m unittest discover -s tests`. Run the AI Usage logic tests with `QT_QPA_PLATFORM=offscreen qmltestrunner -input ai-usage/tests`.

Issues and pull requests are welcome. Before opening a PR for a new plugin, verify that `manifest.json` matches your folder name and test `./<plugin>/run` from the terminal with `{"apiVersion":1,"action":"refresh"}` on `stdin`.

## License

This repository does not include a `LICENSE` file yet.
