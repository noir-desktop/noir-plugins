# Security details

What each plugin reads, runs and sends.

The Translate provider sends query text to the Google Translate HTTPS endpoint at `translate.googleapis.com`, including when launcher-wide searches query enabled providers. Clipboard reads the local cliphist history and changes the Wayland clipboard on activation. Obsidian Notes reads note paths in the configured vault and invokes the local Obsidian URI handler to open or create notes.

`hello-world/run` reads JSON from `stdin` without acting on it and writes `{"title": "Hello, world!"}` to `stdout`. It makes no network calls, writes no files, and spawns no subprocesses.

In Noir Shell, plugins are local executables that run with your user permissions only after you explicitly enable them in Settings. Discovery never executes `run`, and symlink targets must contain `manifest.json` and a user-owned executable `run`. Review any plugin before enabling it.

Pomodoro stores its countdown state in SQLite under `$XDG_STATE_HOME/noir-shell/pomodoro/` (default `~/.local/state/noir-shell/pomodoro/`). It makes no network calls. It invokes `notify-send` with fixed arguments through the local desktop notification service on completion. The shell must be running and the plugin enabled to deliver timely notifications.

Tasks and Notes make no network calls. Tasks stores to-do lists in SQLite under `$XDG_DATA_HOME/noir-shell/tasks/` (default `~/.local/share/noir-shell/tasks/`); Notes stores notebooks in SQLite under `$XDG_DATA_HOME/noir-shell/notes/`. Neither spawns a subprocess besides its own adapter, except that copying a note runs `wl-copy` with fixed arguments and the note body on stdin. Every user string renders as plain text.

Plugin settings files hold no secrets and are parsed as data. AI Usage writes only `ai-usage.json`, once to migrate valid legacy `ai_usage` values, and never edits `config.json` after that. Host settings are passed to adapter stdin as one JSON object and never interpolated into a shell command.

AI Usage is a native QML plugin. It runs in the shell process only while enabled. It reads Claude credentials from `~/.claude/.credentials.json` and polls `https://api.anthropic.com/api/oauth/usage`. Codex credentials come from `~/.codex/auth.json` and requests go to `https://chatgpt.com/backend-api/wham/usage`. Tokens and account IDs are passed to curl through stdin and kept out of logs and process arguments. Antigravity and Muse use fixed CLI commands for their own usage data. Their authentication remains with those CLIs. Quickshell cache files hold normalized usage and cooldown timestamps. Flock coordinates concurrent polling. HTTP 429 responses respect Retry-After, and requests have timeouts.

Umbriel Scratchpad runs `umbriel subscribe windows` and `umbriel msg scratchpad-toggle <name>` with fixed arguments. It reads window titles and app ids only to display the panel and stores no scratchpad state or window data.

Noir UI comes from the shell: the host links its own copy into each native plugin folder, so plugins never vendor it. The icon names in `NoirUi.Icon` resolve against that copy.
