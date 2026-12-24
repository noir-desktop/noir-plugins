# Tasks and Notes

To-do lists and notebooks with a desktop card, a bar panel and launcher rows.

## Tasks

Link the `tasks` folder into the plugins directory, then enable **Tasks** in the Plugins settings. Add Tasks from the Widgets page to place its card on the desktop: the title row shows the task count and a Clear done link, chips filter by list with open counts, and the add field understands `#list` to file a task (`Buy milk #errands` creates the list on first use). Circle checkboxes complete tasks into the collapsible Completed section. The same body shows in the bar panel, which opens from the Tasks bar item (icon with the open count, tooltip `Tasks: N open`); a task added in the panel appears in the card and the other way round.

From Noir Launcher, type `/task buy milk #errands` and press Enter to add the task, type `/task` to list open tasks, and complete or delete rows without leaving the launcher. The slash command is configurable: set the plugin `command` setting to answer a different command such as `/todo`.

## Notes

Link the `notes` folder into the plugins directory, then enable **Notes** in the Plugins settings. Add Notes from the Widgets page to place its card on the desktop: note rows show the title, the age, and a one-line preview. Chips filter by notebook, the search button opens a field that filters as you type, and pressing `+` opens the inline editor with the title focused. Edits save after a short idle delay and on back or Escape; the delete button asks for confirmation in place. The same body shows in the bar panel, which opens from the Notes bar item (tooltip `Notes: N notes`).

From Noir Launcher, type `/note call mum about dinner #home` and press Enter to create a quick note in the `home` notebook (created on first use); the note title derives from the first line of the text. Type `/note` to list recent notes, copy a row to the clipboard, or delete several notes in a row without leaving the launcher. Copying needs `wl-clipboard` (`wl-copy`) installed. The slash command is configurable through the plugin `command` setting. Neither plugin needs changes in Noir Launcher itself: the launcher forwards every query to enabled providers, and the slash keeps these rows out of general search.

User content lives in `$XDG_DATA_HOME/noir-shell/tasks/tasks.sqlite3` (default `~/.local/share/noir-shell/tasks/tasks.sqlite3`) and `$XDG_DATA_HOME/noir-shell/notes/notes.sqlite3`. Restarting the shell keeps every task and note.

## Using another backend

Tasks and Notes keep a store boundary so a fork can point them at another backend (for example a personal API) without touching the QML. Each plugin holds two Python modules: `store.py` (the `Store` class with all SQL and the schema) and `tasks.py` / `notes.py` (request validation, response shaping, and the `invoke(action, request)` function used by `run`). `run` only validates the request envelope and calls the adapter module.

The extension point is the `Store` methods (`refresh`, `add`, `toggle`, `delete`, `clear_done`, `add_list`, `delete_list` for tasks; `refresh`, `get`, `add`, `update`, `delete`, `add_notebook`, `delete_notebook` for notes) and the JSON actions they serve (`refresh`, `add`, `toggle`, `delete`, `clear_done`, `add_list`, `delete_list` for tasks; `refresh`, `get`, `add`, `update`, `delete`, `add_notebook`, `delete_notebook`, (`refresh`, `get`, `add`, `update`, `delete`, `add_notebook`, `delete_notebook`, plus `launcher.query` and `launcher.activate` for both). A fork keeps `run`, the JSON contract, and the QML unchanged and replaces only `store.py`. Keep the fork in its own repository and read credentials from the plugin settings or an environment file, never from source.
