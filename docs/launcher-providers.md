# Launcher providers

Clipboard history, Obsidian notes and translation as Noir Launcher results.

Link the `clipboard`, `obsidian-note` and `translate` folders into the plugins directory, then enable them in the Plugins settings. They require Noir Launcher and a host with the launcher surface contract.

Clipboard uses `cliphist` and `wl-copy`. Enter copies an entry, Delete removes it from history, and the Clear clipboard history row wipes the history. Obsidian Notes opens notes from `OBSIDIAN_VAULT` (default `~/Notes`) and offers a creation row for the current query. Translate uses `curl` and `wl-copy`; enter `en:pt hello` to select languages, or type text for automatic source detection and Portuguese output.
