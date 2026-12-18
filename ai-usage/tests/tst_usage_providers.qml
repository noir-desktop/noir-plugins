import QtQuick
import QtTest
import "../lib/usage.js" as Usage

TestCase {
  name: "UsageProviders"
  readonly property double now: 1800000000000

  function test_codex_credentials_and_headers() {
    compare(Usage.codexToken({ OPENAI_API_KEY: "fixture" }).error, "codex-login");
    compare(Usage.codexToken({ tokens: { access_token: "bad\nvalue" } }).ok, false);
    compare(Usage.codexToken({ tokens: { access_token: "fixture.test" } }).accountId, "");
    compare(Usage.codexToken({ tokens: { access_token: "fixture", account_id: "account_1" } }).accountId, "account_1");
    compare(Usage.buildCodexConfig("fixture", "account_1"),
      'header = "Authorization: Bearer fixture"\nheader = "User-Agent: codex-cli"\nheader = "ChatGPT-Account-Id: account_1"\n');
    compare(Usage.buildCodexConfig("fixture", "bad\n"), null);
    compare(Usage.buildCodexConfig("bad\n", ""), null);
    verify(Usage.buildCodexConfig("fixture", "").indexOf("Account-Id") < 0);
  }

  function test_codex_windows() {
    const primary = { used_percent: 104, limit_window_seconds: 604800, reset_at: now / 1000 + 800 };
    const secondary = { used_percent: 12, limit_window_seconds: 518400, reset_after_seconds: 100 };
    const result = Usage.parseCodexUsage({
      plan_type: "pro",
      rate_limit: { primary_window: primary, secondary_window: secondary },
      additional_rate_limits: [ { rate_limit: null }, {
        limit_name: " Extra Models! ", rate_limit: {
          primary_window: { used_percent: -3, limit_window_seconds: 18000, reset_after_seconds: 3600 },
          secondary_window: { used_percent: 2 }
        }
      }]
    }, now);
    verify(result.ok);
    const snapshot = result.snapshot;
    compare(snapshot.plan, "Pro");
    compare(snapshot.windows.map(w => w.id), ["weekly", "weekly-2", "extra:extra-models:session", "extra:extra-models:weekly"]);
    compare(snapshot.windows.map(w => w.percent), [100, 12, 0, 2]);
    compare(snapshot.windows[0].endMs, now + 800000);
    compare(snapshot.windows[1].startMs, now + 100000 - 518400000);
    compare(snapshot.windows[3].startMs, null);
    compare(Usage.primaryWindow(snapshot).id, "weekly");
    compare(Usage.cardTitle(snapshot.windows[1], "codex"), "Weekly (2)");
    compare(Usage.cardTitle(snapshot.windows[3], "codex"), "Extra Models! weekly");
    compare(Usage.slug("?!", 2), "2");
    compare(Usage.parseCodexUsage({rate_limit: {primary_window: {used_percent: "5"}}}, now).error, "parse");
    compare(Usage.parseCodexUsage(null, now).ok, false);
  }

  function test_agy_groups() {
    const result = Usage.parseAgyQuota({ status: "SUCCESS", command: { data: { groups: [
      { name: "Gemini", buckets: [
        { id: "model", window: "5h", remaining_fraction: 0.25, reset_time: new Date(now + 60000).toISOString() },
        { id: "model", window: "weekly", remaining_fraction: -0.2, reset_time: "bad date" },
        { id: "invalid", remaining_fraction: "0.5" }
      ] },
      { name: "Other", buckets: [{ id: "other", window: "other", remaining_fraction: 2 }] }
    ] } } }, now);
    verify(result.ok);
    const snapshot = result.snapshot;
    compare(snapshot.plan, "");
    compare(snapshot.primary, "max");
    compare(snapshot.windows.map(w => w.id), ["model", "model-2", "other"]);
    compare(snapshot.windows.map(w => w.percent), [75, 100, 0]);
    compare(snapshot.windows[0].startMs, now + 60000 - 18000000);
    compare(snapshot.windows[1].endMs, null);
    compare(snapshot.windows[2].startMs, null);
    compare(Usage.groupWindows(snapshot).map(g => g.heading), ["Gemini", "Other"]);
    compare(Usage.cardTitle(snapshot.windows[2], "agy"), "Quota");
    compare(Usage.primaryWindow(snapshot).id, "model-2");
    compare(Usage.parseAgyQuota({ status: "FAILURE" }, now).error, "agy-login");
    compare(Usage.parseAgyQuota({ status: "SUCCESS" }, now).error, "parse");
  }

  function test_muse_and_expired_projection() {
    const result = Usage.parseMuseUsage({ allowance: { tier: "pro",
      window: { usedPercent: 80, resetsAtMs: now - 1 },
      weekly: { usedPercent: 20, resetsAtMs: now + 120000 }
    } }, now);
    verify(result.ok);
    const snapshot = result.snapshot;
    compare(snapshot.plan, "Pro");
    compare(snapshot.windows[0].startMs, null);
    compare(Usage.primaryWindow(snapshot).id, "session");
    compare(Usage.barLabel(snapshot, now), "20% · 2m");
    compare(Usage.paceCaption(snapshot.windows[1], now), "resets in 2m");
    compare(Usage.parseMuseUsage(null, now).error, "muse-login");
    compare(Usage.parseMuseUsage({ allowance: {} }, now).error, "parse");
    compare(Usage.parseMuseUsage({ allowance: { window: { usedPercent: 101, resetsAtMs: 1 }, weekly: { usedPercent: 0, resetsAtMs: 0 } } }, now).error, "parse");
  }

  function test_cli_outcomes() {
    compare(Usage.cliOutcome("agy", 0, "garbled", now).kind, "parse");
    compare(Usage.cliOutcome("agy", 0, '{"status":"FAILURE"}', now).kind, "login");
    compare(Usage.cliOutcome("muse", 1, "", now).kind, "login");
    compare(Usage.cliOutcome("muse", 0, '{"allowance":{}}', now).kind, "parse");
  }

  function test_muse_without_reported_usage() {
    const output = '{"schemaVersion":1,"allowance":null,"reason":"server_sent_no_usage"}';
    const outcome = Usage.cliOutcome("muse", 0, output, now);
    compare(outcome.kind, "no-usage");
    compare(outcome.snapshot, null);
    compare(Usage.nextState("loading", { kind: outcome.kind, hasSnapshot: false }).state, "no-usage");
    const stale = Usage.nextState("ready", { kind: outcome.kind, hasSnapshot: true });
    compare(stale.state, "stale");
    compare(stale.keepSnapshot, true);
  }

  function test_provider_selection() {
    compare(Usage.nextProvider(["claude", "muse"], "claude", -1), "muse");
    compare(Usage.nextProvider(["claude", "muse"], "muse", 1), "claude");
    compare(Usage.nextProvider(["muse", "claude"], "codex", 1), "muse");
    compare(Usage.nextProvider([], "muse", 1), "claude");
    compare(Usage.providerIcon("codex"), "terminal");
    compare(Usage.providerName("agy"), "Antigravity");
    compare(Usage.providerShort("agy"), "Agy");
    compare(Usage.primaryWindow({primary: "max", windows: [{id: "a", percent: 10}, {id: "b", percent: 10}]}).id, "a");
  }
}
