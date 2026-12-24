# noir-plugins

Installable plugins and a starter adapter for [noir-shell](https://github.com/noir-desktop/noir-shell).

## Why

A noir-shell user who wants a bar item, a launcher row or a desktop card has to dig through the host to piece together the `manifest.json` fields and the `stdin`/`stdout` JSON contract. Copying code from the shell pulls in QML and host plumbing that an external plugin does not need. noir-plugins collects ready plugins and `hello-world`, a 25-line adapter you can link in or copy as the starting point for your own.

## Plugins

| Plugin | ID | What it does | Guide |
|---|---|---|---|
| `hello-world` | `local.hello-world` | Minimal Python adapter that returns a static greeting. | [Writing a plugin](docs/writing-plugins.md) |
| `ai-usage` | `local.ai-usage` | AI provider quota, resets and usage windows for Claude, Codex, Antigravity and Muse. | [AI Usage](docs/ai-usage.md) |
| `pomodoro` | `local.pomodoro` | Focus sessions, breaks and countdown timers. | [Pomodoro](docs/pomodoro.md) |
| `tasks` | `local.tasks` | To-do lists with a desktop card, a bar panel and `/task` launcher rows. | [Tasks and Notes](docs/tasks-and-notes.md) |
| `notes` | `local.notes` | Notebooks with search, an inline editor and `/note` launcher rows. | [Tasks and Notes](docs/tasks-and-notes.md) |
| `umbriel-scratchpad` | `local.umbriel-scratchpad` | Bar icons and a panel for Umbriel scratchpads that hold windows. Needs Umbriel 1.1 or newer. | [Umbriel Scratchpad](docs/umbriel-scratchpad.md) |
| `cava-visualizer` | `local.cava-visualizer` | Live Cava spectrum as a desktop widget card. | [Cava Visualizer](docs/cava-visualizer.md) |
| `clipboard` | `local.clipboard` | Search, copy and delete clipboard history from the launcher. | [Launcher providers](docs/launcher-providers.md) |
| `obsidian-note` | `local.obsidian-note` | Search and create Obsidian notes from the launcher. | [Launcher providers](docs/launcher-providers.md) |
| `translate` | `local.translate` | Translate text from the launcher and copy the result. | [Launcher providers](docs/launcher-providers.md) |

## Install

Requires [noir-shell](https://github.com/noir-desktop/noir-shell) (the `apiVersion: 1` plugin host) and Python 3.10 or newer. Some plugins add their own requirements, listed in their guide.

```bash
git clone https://github.com/noir-desktop/noir-plugins.git
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins"
ln -s "$PWD/noir-plugins/hello-world" "${XDG_CONFIG_HOME:-$HOME/.config}/noir-shell/plugins/hello-world"
```

Open noir-shell **Settings, Plugins**, click **Rescan** and enable **Hello World**. Install any other plugin the same way, with its folder name in place of `hello-world`. You can copy the folder instead of linking it.

## Usage

Try an adapter from the terminal before you enable it:

```bash
echo '{"apiVersion":1,"action":"refresh"}' | ./hello-world/run
```

```json
{"title": "Hello, world!"}
```

To build your own plugin, create a folder named after its id (lowercase letters, digits and dashes) with a `manifest.json` and an executable `run`. [Writing a plugin](docs/writing-plugins.md) covers the manifest, the protocol, native QML plugins and plugin settings.

## Security

Plugins are local executables that run with your permissions, and only after you enable them in Settings. Discovery never runs `run`. Review a plugin before you enable it.

What crosses a boundary:

- **Translate** sends query text to `translate.googleapis.com` over HTTPS, including during launcher-wide searches while it is enabled.
- **AI Usage** reads Claude and Codex credentials from their CLI files and polls `api.anthropic.com` and `chatgpt.com` over HTTPS. Tokens go to curl through stdin and stay out of logs and arguments.
- **Clipboard** reads the local cliphist history and changes the Wayland clipboard on activation.
- **Pomodoro, Tasks and Notes** make no network calls and keep their data in local SQLite files.

The full list, plugin by plugin, is in [docs/security.md](docs/security.md).

## Contributing

Run the adapter tests with `python3 -m unittest discover -s tests`, and the AI Usage logic tests with `QT_QPA_PLATFORM=offscreen qmltestrunner -input ai-usage/tests`.

Issues and pull requests are welcome. Before you open a PR for a new plugin, check that `manifest.json` matches the folder name and run `./<plugin>/run` with `{"apiVersion":1,"action":"refresh"}` on stdin.

## License

MIT, Fernando Moreira. See [LICENSE](LICENSE).
