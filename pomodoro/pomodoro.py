"""Persistent Pomodoro state and adapter response."""

import json
import os
import sqlite3
import subprocess
import time
from contextlib import closing
from dataclasses import asdict, dataclass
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
    "pause",
    "resume",
    "reset",
    "skip",
    "timer",
    "focus",
    *PRESETS,
}


@dataclass
class State:
    mode: str = "focus"
    remaining: int = DURATIONS["focus"]
    deadline: int = 0
    completed: int = 0
    total: int = 0

    def __post_init__(self):
        # Old databases predate the total field. Focus durations are fixed;
        # a previously paused custom timer can only recover its remaining time.
        if not self.total:
            self.total = DURATIONS.get(self.mode, self.remaining)

    def select(self, mode):
        self.mode = mode
        self.deadline = 0
        self.remaining = DURATIONS.get(mode, 0)
        self.total = self.remaining

    def advance(self, finished):
        if self.mode == "focus":
            if finished:
                self.completed += 1
            self.select("long" if self.completed == 4 else "short")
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

    def apply(self, action, now):
        if action in PRESETS and self.mode == "timer" and not self.deadline:
            self.remaining = PRESETS[action] * MINUTE
            self.total = self.remaining
            self.deadline = now + self.remaining
        elif action in {"start", "resume"} and not self.deadline and self.remaining:
            self.deadline = now + self.remaining
        elif action == "pause" and self.deadline:
            self.remaining = max(0, self.deadline - now)
            self.deadline = 0
        elif action == "reset":
            self.select(self.mode)
        elif action == "skip" and self.mode != "timer":
            self.advance(finished=False)
        elif action == "timer" and self.mode != "timer":
            self.select("timer")
        elif action == "focus" and self.mode == "timer":
            self.select("focus")
            self.completed = 0

    def response(self):
        label = LABELS[self.mode]
        if self.deadline:
            title = label
            controls = [("pause", "Pause"), ("reset", "Reset")]
        elif self.remaining:
            title = label
            controls = (
                [("resume", "Resume")]
                if self.mode == "timer" or self.remaining < DURATIONS[self.mode]
                else [("start", "Start")]
            )
            controls.append(("reset", "Reset"))
        else:
            title = "Timer"
            controls = [(key, f"{minutes} min") for key, minutes in PRESETS.items()]
        if self.mode == "timer":
            controls.append(("focus", "Pomodoro"))
            detail = (
                "Choose a duration"
                if not self.remaining
                else "Running"
                if self.deadline
                else "Paused"
            )
        else:
            controls.extend([("skip", "Skip phase"), ("timer", "Timer")])
            detail = f"{self.completed}/4 focus sessions · " + (
                "Running"
                if self.deadline
                else "Ready"
                if self.remaining == DURATIONS[self.mode]
                else "Paused"
            )
        response = {
            "title": title,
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


def invoke(action):
    path = state_path()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with closing(sqlite3.connect(path, timeout=2)) as db, db:
        db.execute("BEGIN IMMEDIATE")
        db.execute(
            "CREATE TABLE IF NOT EXISTS state (id INTEGER PRIMARY KEY, data TEXT NOT NULL)"
        )
        row = db.execute("SELECT data FROM state WHERE id = 1").fetchone()
        state = State(**json.loads(row[0])) if row else State()
        now = time.time_ns() // 1_000_000
        message = state.expire(now)
        # A click from the expired phase must not mutate the new phase.
        if message is None:
            state.apply(action, now)
        db.execute(
            "INSERT INTO state VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET data = excluded.data",
            (json.dumps(asdict(state)),),
        )
        response = state.response()
    if message:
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
