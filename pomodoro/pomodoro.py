"""Persistent Pomodoro state and adapter response."""

import json
import os
import re
import sqlite3
import subprocess
import time
from contextlib import closing
from dataclasses import asdict, dataclass, field
from pathlib import Path

MINUTE = 60_000
DURATIONS = {"focus": 25 * MINUTE, "short": 5 * MINUTE, "long": 15 * MINUTE}
LABELS = {
    "focus": "Focus",
    "short": "Short break",
    "long": "Long break",
    "timer": "Timer",
}
PRESETS = {"timer-5": 5, "timer-10": 10, "timer-30": 30}
ACTIONS = {
    "refresh",
    "start",
    "toggle",
    "pause",
    "resume",
    "reset",
    "skip",
    "timer",
    "focus",
    "short",
    "long",
    "set-timer",
    "add-minute",
    *PRESETS,
}


@dataclass
class Settings:
    focus: int = 25 * MINUTE
    short_break: int = 5 * MINUTE
    long_break: int = 15 * MINUTE
    sessions: int = 4
    notify: bool = True


def _integer_setting(raw, key, default, minimum, maximum):
    value = raw.get(key) if isinstance(raw, dict) else None
    if type(value) is not int or not minimum <= value <= maximum:
        return default
    return value


def settings_from(request):
    raw = request.get("settings") if isinstance(request, dict) else None
    return Settings(
        focus=_integer_setting(raw, "focus_minutes", 25, 1, 120) * MINUTE,
        short_break=_integer_setting(raw, "short_break_minutes", 5, 1, 60) * MINUTE,
        long_break=_integer_setting(raw, "long_break_minutes", 15, 1, 120) * MINUTE,
        sessions=_integer_setting(raw, "sessions_before_long_break", 4, 2, 8),
        notify=raw.get("notify")
        if isinstance(raw, dict) and type(raw.get("notify")) is bool
        else True,
    )


def parse_timer(text):
    if not isinstance(text, str) or not 1 <= len(text) <= 210:
        raise ValueError("Invalid timer")
    parts = text.strip().split(maxsplit=1)
    if not parts:
        raise ValueError("Invalid timer")
    token = parts[0].lower()
    label = parts[1] if len(parts) == 2 else ""
    if len(label) > 200 or any(ord(char) < 32 for char in label):
        raise ValueError("Invalid label")
    unit = re.fullmatch(r"([0-9]{1,5})(s|m|min|h)?", token)
    hours = re.fullmatch(r"([0-9]{1,2})h([0-5]?[0-9])m?", token)
    clock = re.fullmatch(r"([0-9]{1,4}):([0-5][0-9])(?::([0-5][0-9]))?", token)
    if unit:
        amount, suffix = unit.groups()
        seconds = (
            int(amount) * {"s": 1, "m": 60, "min": 60, "h": 3600, None: 60}[suffix]
        )
    elif hours:
        hour, minute = map(int, hours.groups())
        seconds = hour * 3600 + minute * 60
    elif clock:
        first, second, third = clock.groups()
        seconds = int(first) * 60 + int(second)
        if third is not None:
            seconds = seconds * 60 + int(third)
    else:
        raise ValueError("Invalid timer")
    if not 1 <= seconds <= 86400:
        raise ValueError("Invalid timer")
    return seconds, label


@dataclass
class State:
    mode: str = "focus"
    remaining: int = DURATIONS["focus"]
    deadline: int = 0
    completed: int = 0
    total: int = 0
    label: str = ""
    settings: Settings = field(default_factory=Settings)
    recent_timers: list = field(default_factory=list)
    mode_locked: bool | None = None

    def __post_init__(self):
        if isinstance(self.settings, dict):
            raw = self.settings
            self.settings = Settings(
                focus=_integer_setting(
                    raw, "focus", 25 * MINUTE, 1 * MINUTE, 120 * MINUTE
                ),
                short_break=_integer_setting(
                    raw, "short_break", 5 * MINUTE, 1 * MINUTE, 60 * MINUTE
                ),
                long_break=_integer_setting(
                    raw, "long_break", 15 * MINUTE, 1 * MINUTE, 120 * MINUTE
                ),
                sessions=_integer_setting(raw, "sessions", 4, 2, 8),
                notify=raw.get("notify") if type(raw.get("notify")) is bool else True,
            )
        # Old databases predate the total field. Focus durations are fixed;
        # a previously paused custom timer can only recover its remaining time.
        if not self.total:
            self.total = (
                self.settings.focus
                if self.mode == "focus"
                else DURATIONS.get(self.mode, self.remaining)
            )

        if self.mode_locked is None:
            self.mode_locked = bool(
                self.deadline
                or (self.mode == "timer" and self.remaining)
                or 0 < self.remaining < self.total
            )

    def select(self, mode):
        self.mode = mode
        self.mode_locked = False
        self.label = ""
        self.deadline = 0
        durations = {
            "focus": self.settings.focus,
            "short": self.settings.short_break,
            "long": self.settings.long_break,
        }
        self.remaining = durations.get(mode, 0)
        self.total = self.remaining

    def advance(self, finished):
        if self.mode == "focus":
            if finished:
                self.completed += 1
            self.select("long" if self.completed >= self.settings.sessions else "short")
        else:
            if self.mode == "long":
                self.completed = 0
            self.select("focus")

    def expire(self, now):
        if not self.deadline or now < self.deadline:
            return None
        message = f"{LABELS[self.mode]} complete"
        if self.mode == "timer":
            self.select("timer")
        else:
            self.advance(finished=True)
        return message

    def apply(self, action, now, request=None):
        if action == "toggle":
            action = "pause" if self.deadline else "start"
        if action in LABELS and self.mode_locked:
            return
        if action == "set-timer" and self.mode == "timer":
            text = request.get("text") if isinstance(request, dict) else None
            seconds, label = parse_timer(text)
            self.label = label
            self.remaining = self.total = seconds * 1000
            self.deadline = now + self.remaining
            self.mode_locked = True
            entry = {"seconds": seconds, "label": label, "text": text.strip()}
            self.recent_timers = [entry] + [
                item
                for item in self.recent_timers
                if (item["seconds"], item["label"]) != (seconds, label)
            ][:3]
        elif action == "add-minute" and self.mode == "timer" and self.total:
            if self.total + MINUTE <= 86400_000:
                self.total += MINUTE
                self.remaining += MINUTE
                if self.deadline:
                    self.deadline += MINUTE
        elif action in PRESETS and self.mode == "timer" and not self.deadline:
            self.label = ""
            self.remaining = PRESETS[action] * MINUTE
            self.total = self.remaining
            self.deadline = now + self.remaining
            self.mode_locked = True
        elif action in {"start", "resume"} and not self.deadline and self.remaining:
            self.deadline = now + self.remaining
            self.mode_locked = True
        elif action == "pause" and self.deadline:
            self.remaining = max(0, self.deadline - now)
            self.deadline = 0
        elif action == "reset":
            self.select(self.mode)
        elif action == "skip" and self.mode != "timer":
            self.advance(finished=False)
        elif action == "timer" and self.mode != "timer":
            self.select("timer")
        elif action in DURATIONS and action != self.mode:
            self.select(action)

    def response(self):
        label = LABELS[self.mode]
        if self.deadline:
            title = label
            controls = [("pause", "Pause"), ("reset", "Reset")]
        elif self.remaining:
            title = label
            controls = (
                [("resume", "Resume")] if self.mode_locked else [("start", "Start")]
            )
            controls.append(("reset", "Reset"))
        else:
            title = "Timer"
            controls = [(key, f"{minutes} min") for key, minutes in PRESETS.items()]
        if self.mode == "timer":
            if not self.mode_locked:
                controls.append(("focus", "Pomodoro"))
            detail = (
                "Choose a duration"
                if not self.remaining
                else "Running"
                if self.deadline
                else "Paused"
            )
        else:
            controls.append(("skip", "Skip phase"))
            if not self.mode_locked:
                controls.append(("timer", "Timer"))
            detail = f"{self.completed}/{self.settings.sessions} focus sessions · " + (
                "Running"
                if self.deadline
                else "Ready"
                if not self.mode_locked
                else "Paused"
            )
        response = {
            "title": title,
            "mode": self.mode,
            "modeLocked": self.mode_locked,
            "label": self.label,
            "completed": self.completed,
            "sessions": self.settings.sessions,
            "recentTimers": self.recent_timers,
            "detail": detail,
            "actions": [{"id": key, "label": text} for key, text in controls],
        }
        if self.deadline:
            response["deadlineMs"] = self.deadline
        if self.total:
            response["durationMs"] = self.total
            response["remainingMs"] = min(self.total, self.remaining)
        return response


def state_path():
    base = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    return base / "noir-shell" / "pomodoro" / "state.sqlite3"


def invoke(action, request=None):
    path = state_path()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with closing(sqlite3.connect(path, timeout=2)) as db, db:
        db.execute("BEGIN IMMEDIATE")
        db.execute(
            "CREATE TABLE IF NOT EXISTS state (id INTEGER PRIMARY KEY, data TEXT NOT NULL)"
        )
        row = db.execute("SELECT data FROM state WHERE id = 1").fetchone()
        state = (
            State(**json.loads(row[0]))
            if row
            else State(settings=settings_from(request))
        )
        if row:
            state.settings = settings_from(request)
        else:
            state.select("focus")
        now = time.time_ns() // 1_000_000
        message = state.expire(now)
        # A click from the expired phase must not mutate the new phase.
        if message is None:
            state.apply(action, now, request)
        db.execute(
            "INSERT INTO state VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET data = excluded.data",
            (json.dumps(asdict(state)),),
        )
        response = state.response()
    if message and state.settings.notify:
        try:
            subprocess.run(
                ["notify-send", "--app-name=Pomodoro", "Pomodoro", message],
                timeout=1,
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except (OSError, subprocess.TimeoutExpired):
            pass
    return response
