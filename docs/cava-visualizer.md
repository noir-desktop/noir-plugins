# Cava Visualizer

A live audio spectrum as a desktop widget card.

Link the `cava-visualizer` folder into the plugins directory, then enable **Visualizer** in the Plugins settings. It requires a Noir Shell release with the `widgets` plugin surface. Add it on the Widgets page in Settings; the card drags, drops and moves like the built-in cards.

The card draws the shell's shared 24-band Cava frame while music plays and idles with flat bars and a "Nothing playing" caption otherwise. The plugin never spawns its own Cava process. Configure the shape (`bars` or `line`) and the color (`accent`, `secondary` or `foreground`) on its settings page.
