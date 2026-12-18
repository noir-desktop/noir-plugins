import QtQuick
import QtTest
import "../lib/usage-cache.js" as Cache

TestCase {
  name: "UsageCache"

  readonly property double now: 1800000000000
  readonly property int interval: 300000

  function test_restart_and_manual_refresh_share_the_interval() {
    const entry = Cache.decode(JSON.stringify({ version: 1, lastAttemptMs: now - 2000,
      nextAllowedMs: 0, outcome: "ok", snapshot: null }), "claude", now);
    compare(Cache.due(entry.lastAttemptMs, entry.nextAllowedMs, now, interval), false);
    compare(Cache.due(entry.lastAttemptMs, entry.nextAllowedMs, now + interval, interval), true);
    compare(Cache.due(0, 0, now, interval), true);
    compare(Cache.due(0, now + 1, now, interval), false);
    compare(Cache.due(0, now, now, interval), true);
  }

  function test_restores_cooldown_and_validates_cached_usage() {
    const snapshot = { provider: "claude", plan: "Pro", fetchedAt: now - 400000,
      windows: [{ id: "session", percent: 40, startMs: null, endMs: now + 3600000 }],
      extra: null };
    const entry = Cache.decode(JSON.stringify({ version: 1, lastAttemptMs: now - 350000,
      nextAllowedMs: now + 60000, outcome: "rate-limited", snapshot: snapshot }), "claude", now);
    compare(entry.snapshot.windows[0].percent, 40);
    compare(entry.outcome, "rate-limited");
    compare(Cache.due(entry.lastAttemptMs, entry.nextAllowedMs, now, interval), false);
    compare(Cache.due(entry.lastAttemptMs, entry.nextAllowedMs, now + 60000, interval), true);
    compare(Cache.decode("invalid", "claude", now), null);
    compare(Cache.decode(JSON.stringify({ version: 1, lastAttemptMs: now + 3600000 }), "claude", now), null);
    compare(Cache.decode(JSON.stringify({ version: 1, lastAttemptMs: now, snapshot: snapshot }), "muse", now).snapshot, null);
  }
}
