# Writing a plugin

Build an adapter or a native QML plugin: manifest, protocol, bar, panel, widget and settings contract.

## Hello World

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

## Native QML plugins

For a long-running service or custom panel, set `kind` to `"qml"` in the manifest and provide `Plugin.qml` in the plugin folder. The host instantiates it once when enabled and destroys it when disabled. Declare the required properties `pluginVersion` (string), `theme` (var), and `configDir` (string).

Expose optional `barIcon`, `barText`, `barColor`, `barProgress` (0 to 1), `barOpacity`, `barDescription`, and `tooltipRows` for the bar. A `cycle(step)` method supports middle-click and arrow-key cycling. A plugin can render its own bar content instead of the single icon by exposing `barComponent` (a QML Component with one icon per item, like the system tray row): the host shows it in place of the single icon, sets `vertical` and `suppressTooltips` on the loaded item when present, and opens the panel when the item emits `requestPanel()`. The item may expose `hoveredCell` (the icon under the pointer) with a `tooltipRows` property on each icon, and the host shows a tooltip for that icon only. Expose `panelWidth` and `panelComponent` (a QML Component containing the panel body) for the panel. The host provides `panelOpen` if the body declares it. For the `widgets` surface, expose `widgetWidth` and `widgetHeight` (the card size in px) and `widgetComponent` (a QML Component with the card body); set `widgetInteractive` to `true` when the card needs clicks, since the default `false` leaves it click-through outside edit mode. Set `widgetKeyboard` to `true` when the card needs typing: the host gives the card on-demand keyboard focus, so a click on a text field delivers key presses and Escape or a click elsewhere releases it. While a field has focus, set `widgetTyping` to `true`; on compositors that grant no on-demand focus to Bottom-layer windows the host raises that card window to the Top layer until `widgetTyping` returns to `false`. Set `wantsSpectrum` to `true` and declare `property var spectrum` to receive the shell's 24-band Cava frame on every frame. Use the supplied theme object for colors.

Native plugins import Noir UI through the `noir-ui` link the host keeps inside the plugin folder: on every rescan the shell points `<plugin>/noir-ui` at its own Noir UI copy, so every QML import still resolves inside the plugin folder. Never vendor Noir UI inside a plugin; a real `noir-ui` file or directory owned by you always wins over the host link.

## Settings

A plugin can declare an optional `settings` array in `manifest.json`. Noir Shell renders one Settings page and stores resolved values in `$XDG_CONFIG_HOME/noir-shell/<id>.json`, never in the shell `config.json`. Fields support `boolean`, `integer`, `enum`, and `string` types with a required `default`; integers add `min` and `max`, enums add two to twelve options, and strings can set `maxLength` from 1 to 200.

Pomodoro declares the same settings shown on its page in this manifest example:

```json
"settings": [
  {"key":"focus_minutes","type":"integer","label":"Focus length (minutes)","default":25,"min":1,"max":120},
  {"key":"notify","type":"boolean","label":"Desktop notification when a phase ends","default":true}
]
```
