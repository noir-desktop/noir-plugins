# AI Usage

Quota windows, resets and pace for your AI providers, in the bar, a panel and a desktop card.

Install `ai-usage` using the same symlink procedure, then enable **AI Usage** in the Plugins settings. It requires Noir Shell with native QML plugin support, curl 7.84 or newer, and flock from util-linux. Antigravity and Muse also require their respective CLI programs.

Open the bar item to view quota windows, time until reset, usage pace and extra usage. Select a provider in the panel or middle-click the bar item to cycle providers. The refresh button respects provider cooldowns. Add AI Usage from the Widgets page to place its desktop card: provider tabs plus the selected provider's windows, sharing the selection with the bar item and the panel.

Configure the plugin on its own AI Usage page in Noir Shell Settings. Values live in `$XDG_CONFIG_HOME/noir-shell/ai-usage.json` (default `~/.config/noir-shell/ai-usage.json`). If that file does not exist, valid `ai_usage` values in the shell `config.json` migrate once into `ai-usage.json`; the shell config is never edited or deleted.

| Key | Default |
| --- | --- |
| `show_codex`, `show_agy`, `show_muse` | `true` |
| `bar_provider` | `"claude"` |
| `poll_minutes` | `5` (2 to 60) |
| `claude_user_agent` | `"claude-cli/2.1.281 (external, cli)"` |
