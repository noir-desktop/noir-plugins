# Pomodoro

Focus sessions, breaks and countdown timers as a bar item, a panel and a desktop card.

Click the Pomodoro bar icon to open the panel. Start a 25-minute focus session, take a 5-minute break, or take a 15-minute break after four completed focus sessions. Start each phase manually. Pause, resume, reset, or skip the current phase using the panel controls.

Edit Pomodoro in the Pomodoro page in Noir Shell Settings. Settings are stored in `pomodoro.json` beside `config.json`: `focus_minutes` defaults to 25 (1 to 120), `short_break_minutes` defaults to 5 (1 to 60), `long_break_minutes` defaults to 15 (1 to 120), `sessions_before_long_break` defaults to 4 (2 to 8), and `notify` defaults to `true`. Running or paused phases keep their current duration; new durations apply at the next phase or after Reset.

Choose **Focus**, **Short break**, **Long break**, or **Timer** from the tabs. Mode tabs are locked while a countdown is running or paused. Reset, skip, or complete the current countdown to select another mode. Enter a duration such as `90s`, `10m`, `1h30`, or `1:30` in Timer mode, followed by an optional description. The last four timers are available when no timer is set. Add a minute to the current timer with **+1 min**.

Add Pomodoro from the Widgets page to place a compact clock on the desktop. Both surfaces share the same countdown. The horizontal bar shows the countdown. Middle-click the Pomodoro bar item to start, pause, or resume the current countdown. The native QML panel shows the remaining time inside a circular progress indicator, including while paused. The plugin saves state between shell restarts and sends a desktop notification when a phase ends, if `notify-send` is available.
