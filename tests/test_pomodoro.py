import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch

PLUGIN = Path(__file__).resolve().parents[1] / "pomodoro"
spec = importlib.util.spec_from_file_location("pomodoro", PLUGIN / "pomodoro.py")
pomodoro = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = pomodoro
spec.loader.exec_module(pomodoro)


class PomodoroTest(unittest.TestCase):
    def test_settings_from_defends_missing_and_malformed_values(self):
        settings = pomodoro.settings_from(
            {
                "settings": {
                    "focus_minutes": 50,
                    "short_break_minutes": 10,
                    "long_break_minutes": 30,
                    "sessions_before_long_break": 2,
                    "notify": False,
                }
            }
        )
        self.assertEqual(settings.focus, 50 * pomodoro.MINUTE)
        self.assertEqual(settings.short_break, 10 * pomodoro.MINUTE)
        self.assertEqual(settings.long_break, 30 * pomodoro.MINUTE)
        self.assertEqual(settings.sessions, 2)
        self.assertFalse(settings.notify)
        for request in (
            {},
            {"settings": None},
            {"settings": []},
            {
                "settings": {
                    "focus_minutes": True,
                    "short_break_minutes": 61,
                    "long_break_minutes": "15",
                    "sessions_before_long_break": 1,
                    "notify": "yes",
                }
            },
        ):
            fallback = pomodoro.settings_from(request)
            self.assertEqual(fallback.focus, 25 * pomodoro.MINUTE)
            self.assertEqual(fallback.short_break, 5 * pomodoro.MINUTE)
            self.assertEqual(fallback.long_break, 15 * pomodoro.MINUTE)
            self.assertEqual(fallback.sessions, 4)
            self.assertTrue(fallback.notify)

    def test_changed_settings_apply_to_next_phase_only(self):
        settings = pomodoro.settings_from(
            {
                "settings": {
                    "focus_minutes": 50,
                    "short_break_minutes": 10,
                    "long_break_minutes": 30,
                    "sessions_before_long_break": 2,
                    "notify": False,
                }
            }
        )
        state = pomodoro.State()
        state.apply("start", 1000)
        state.settings = settings
        self.assertEqual(state.remaining, 1500000)
        self.assertEqual(state.total, 1500000)
        state.expire(state.deadline)
        self.assertEqual(state.remaining, 600000)
        self.assertEqual(state.total, 600000)

    def test_completed_sessions_use_configured_long_break_threshold(self):
        settings = pomodoro.settings_from(
            {
                "settings": {
                    "sessions_before_long_break": 2,
                }
            }
        )
        state = pomodoro.State(settings=settings)
        state.completed = 2
        state.select("focus")
        state.expire(state.deadline or 1)
        state.advance(True)
        self.assertEqual(state.mode, "long")
        state.select("long")
        state.advance(False)
        self.assertEqual(state.completed, 0)
        self.assertEqual(state.mode, "focus")

    def test_pause_resume_and_reset(self):
        state = pomodoro.State()
        state.apply("start", 1000)
        self.assertEqual(state.deadline, 1501000)
        state.apply("pause", 61000)
        self.assertEqual(state.remaining, 1440000)
        state.apply("resume", 90000)
        self.assertEqual(state.deadline, 1530000)
        state.apply("reset", 100000)
        self.assertEqual(state.remaining, 1500000)
        self.assertEqual(state.deadline, 0)

    def test_progress_keeps_total_when_paused_and_resumed(self):
        state = pomodoro.State()
        self.assertEqual(state.response()["durationMs"], 1500000)
        state.apply("timer", 1000)
        self.assertNotIn("durationMs", state.response())
        state.apply("timer-10", 1000)
        state.apply("pause", 301000)
        paused = state.response()
        self.assertEqual(paused["durationMs"], 600000)
        self.assertEqual(paused["remainingMs"], 300000)
        state = pomodoro.State(**vars(state))
        state.apply("resume", 401000)
        self.assertEqual(state.response()["durationMs"], 600000)
        self.assertEqual(state.response()["deadlineMs"], 701000)

    def test_old_state_recovers_duration(self):
        old = pomodoro.State(mode="focus", remaining=300000, deadline=0, completed=2)
        self.assertEqual(old.response()["durationMs"], 1500000)
        self.assertEqual(old.response()["remainingMs"], 300000)
        old_timer = pomodoro.State(mode="timer", remaining=200000, deadline=0)
        self.assertEqual(old_timer.response()["durationMs"], 200000)

    def test_four_focus_sessions(self):
        state = pomodoro.State()
        now = 1000
        for session in range(4):
            state.apply("start", now)
            now = state.deadline
            self.assertEqual(state.expire(now), "Focus complete")
            self.assertEqual(state.mode, "long" if session == 3 else "short")
            self.assertEqual(state.remaining, 900000 if session == 3 else 300000)
            self.assertIsNone(state.expire(now))
            state.apply("start", now)
            now = state.deadline
            state.expire(now)
            self.assertEqual(state.mode, "focus")
        self.assertEqual(state.completed, 0)

    def test_timer_completion_and_mode_switch(self):
        state = pomodoro.State()
        state.apply("timer", 1000)
        state.apply("timer-10", 1000)
        self.assertEqual(state.deadline, 601000)
        self.assertEqual(state.expire(601000), "Timer complete")
        self.assertEqual(state.remaining, 0)
        self.assertIsNone(state.expire(700000))
        state.apply("focus", 700000)
        self.assertEqual(state.mode, "focus")
        self.assertEqual(state.remaining, 1500000)

    def test_direct_modes_and_custom_timer(self):
        state = pomodoro.State()
        state.apply("short", 1000)
        self.assertEqual(state.mode, "short")
        state.apply("long", 1000)
        self.assertEqual(state.remaining, 900000)
        state.apply("focus", 1000)
        self.assertEqual(state.mode, "focus")
        state.apply("timer", 1000)
        state.apply("set-timer", 1000, {"text": "2m Coffee break"})
        self.assertEqual(state.response()["label"], "Coffee break")
        self.assertEqual(state.deadline, 121000)
        state.apply("add-minute", 2000)
        self.assertEqual(state.deadline, 181000)
        self.assertEqual(state.total, 180000)
        state.apply("pause", 61000)
        state.apply("add-minute", 62000)
        self.assertEqual(state.remaining, 180000)
        self.assertEqual(state.deadline, 0)

    def test_timer_duration_formats_and_recent_entries(self):
        state = pomodoro.State(mode="timer", remaining=0)
        for text, seconds in (
            ("90s Tea", 90),
            ("1h30 Reading", 5400),
            ("1:30 Tea", 90),
        ):
            state.apply("set-timer", 1000, {"text": text})
            self.assertEqual(state.total, seconds * 1000)
        self.assertEqual(len(state.response()["recentTimers"]), 2)
        state.apply("reset", 1000)
        state.apply("set-timer", 1000, {"text": "5m"})
        self.assertEqual(state.response()["recentTimers"][0]["text"], "5m")

    def test_toggle_starts_pauses_and_resumes_current_clock(self):
        for mode in ("focus", "short", "long"):
            with self.subTest(mode=mode):
                state = pomodoro.State()
                state.apply(mode, 1000)
                state.apply("toggle", 1000)
                deadline = state.deadline
                self.assertGreater(deadline, 1000)
                state.apply("toggle", 2000)
                self.assertEqual(state.deadline, 0)
                self.assertEqual(state.remaining, deadline - 2000)
                state.apply("toggle", 3000)
                self.assertEqual(state.deadline, deadline + 1000)
                self.assertEqual(state.mode, mode)

    def test_toggle_timer_requires_a_duration(self):
        state = pomodoro.State()
        state.apply("timer", 1000)
        state.apply("toggle", 1000)
        self.assertEqual(state.deadline, 0)
        state.apply("set-timer", 1000, {"text": "5m"})
        state.apply("toggle", 2000)
        self.assertEqual(state.deadline, 0)
        state.apply("toggle", 3000)
        self.assertEqual(state.deadline, 302000)
        self.assertEqual(state.mode, "timer")

    def test_mode_switch_requires_stopped_clock(self):
        for mode in ("focus", "short", "long", "timer"):
            with self.subTest(mode=mode):
                state = pomodoro.State()
                state.apply(mode, 1000)
                if mode == "timer":
                    state.apply("set-timer", 1000, {"text": "5m"})
                else:
                    state.apply("start", 1000)
                self.assertTrue(state.response()["modeLocked"])
                target = "short" if mode == "focus" else "focus"
                state.apply(target, 1000)
                self.assertEqual(state.mode, mode)
                state.apply("pause", 1000)
                self.assertEqual(state.remaining, state.total)
                state = pomodoro.State(**vars(state))
                self.assertTrue(state.response()["modeLocked"])
                state.apply(target, 1002)
                self.assertEqual(state.mode, mode)
                state.apply("reset", 1003)
                self.assertFalse(state.response()["modeLocked"])
                state.apply(target, 1004)
                self.assertEqual(state.mode, target)

    def test_mode_unlocks_after_completion_and_skip(self):
        state = pomodoro.State()
        state.apply("start", 1000)
        state.expire(state.deadline)
        self.assertFalse(state.response()["modeLocked"])
        state.apply("start", 1000)
        state.apply("skip", 1001)
        self.assertFalse(state.response()["modeLocked"])
        state.apply("timer", 1001)
        state.apply("timer-5", 1001)
        state.expire(state.deadline)
        self.assertFalse(state.response()["modeLocked"])

    def test_legacy_paused_state_is_locked(self):
        state = pomodoro.State(mode="short", remaining=120000, total=300000)
        self.assertTrue(state.response()["modeLocked"])
        state.apply("timer", 1000)
        self.assertEqual(state.mode, "short")

    def test_invalid_custom_timer_preserves_state(self):
        state = pomodoro.State()
        state.apply("timer", 1000)
        for value in ("0m", "999999h", "", None, "2m " + "x" * 201):
            with self.assertRaises(ValueError):
                state.apply("set-timer", 1000, {"text": value})
            self.assertEqual(state.remaining, 0)

    def test_concurrent_refresh_completes_once(self):
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(os.environ, {"XDG_STATE_HOME": tmp}),
        ):
            with patch.object(pomodoro.time, "time_ns", return_value=1_000_000_000):
                pomodoro.invoke("start")
            with (
                patch.object(pomodoro.time, "time_ns", return_value=1_502_000_000_000),
                patch.object(pomodoro.subprocess, "run") as notify,
                ThreadPoolExecutor(max_workers=2) as executor,
            ):
                responses = list(executor.map(pomodoro.invoke, ["refresh", "refresh"]))
                self.assertEqual(notify.call_count, 1)
                self.assertEqual(responses[0], responses[1])
                self.assertIn("Short break", responses[0]["title"])
                self.assertIn("1/4", responses[0]["detail"])

    def test_adapter_persistence(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_STATE_HOME=tmp)

            def invoke(action):
                result = subprocess.run(
                    [str(PLUGIN / "run")],
                    input=json.dumps({"apiVersion": 1, "action": action}),
                    text=True,
                    capture_output=True,
                    env=env,
                    check=True,
                )
                return json.loads(result.stdout)

            initial = invoke("refresh")
            self.assertIn("start", [action["id"] for action in initial["actions"]])
            running = invoke("start")
            self.assertGreater(running["deadlineMs"], 0)
            self.assertEqual(invoke("refresh")["deadlineMs"], running["deadlineMs"])
            self.assertNotIn("deadlineMs", invoke("pause"))
            self.assertIn("deadlineMs", invoke("resume"))
            result = subprocess.run(
                [str(PLUGIN / "run")],
                input='{"apiVersion":1,"action":"bad"}',
                check=False,
                text=True,
                capture_output=True,
                env=env,
            )
            self.assertNotEqual(result.returncode, 0)

    def test_custom_timer_adapter_persists_recent_entry(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_STATE_HOME=tmp)

            def invoke(action, **extra):
                result = subprocess.run(
                    [str(PLUGIN / "run")],
                    input=json.dumps({"apiVersion": 1, "action": action, **extra}),
                    text=True,
                    capture_output=True,
                    env=env,
                    check=True,
                )
                return json.loads(result.stdout)

            invoke("timer")
            started = invoke("set-timer", text="90s Tea")
            self.assertEqual(started["label"], "Tea")
            self.assertEqual(started["durationMs"], 90000)
            self.assertEqual(invoke("refresh")["deadlineMs"], started["deadlineMs"])
            cleared = invoke("reset")
            self.assertEqual(cleared["recentTimers"][0]["text"], "90s Tea")

    def test_adapter_accepts_settings(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_STATE_HOME=tmp)
            request = {
                "apiVersion": 1,
                "action": "refresh",
                "settings": {
                    "focus_minutes": 50,
                    "short_break_minutes": 10,
                    "long_break_minutes": 30,
                    "sessions_before_long_break": 2,
                    "notify": False,
                },
            }
            result = subprocess.run(
                [str(PLUGIN / "run")],
                input=json.dumps(request),
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            response = json.loads(result.stdout)
            self.assertEqual(response["durationMs"], 3000000)


if __name__ == "__main__":
    unittest.main()
