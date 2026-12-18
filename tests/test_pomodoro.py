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


if __name__ == "__main__":
    unittest.main()
