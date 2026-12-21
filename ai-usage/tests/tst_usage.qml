import QtQuick
import QtTest
import "../lib/usage.js" as UsageLogic

// Unit tests for pure Claude AI-usage helpers (no compositor needed).
TestCase {
  name: "UsageLogic"

  function test_provider_tooltip() {
    const rows = UsageLogic.tooltipRows("Claude", "Max", {provider: "claude", windows: [
      {id: "session", percent: 6, endMs: 7200000},
      {id: "weekly", percent: 45, endMs: 345600000}
    ]}, 0);
    compare(rows[0], {label: "Claude", value: "Max"});
    compare(rows[1].value, "6% · resets in 2 hours 0 minutes");
    compare(rows[2].value, "45% · resets in 4 days 0 hours");
  }

  function test_claude_token_ok() {
    var nowMs = 1786732800000;
    var data = {
      claudeAiOauth: {
        accessToken: "sk-ant-oat01.abcDEF123",
        expiresAt: nowMs + 3600000,
        subscriptionType: "pro"
      }
    };
    var result = UsageLogic.claudeToken(data, nowMs);
    compare(result.ok, true);
    compare(result.token, "sk-ant-oat01.abcDEF123");
    compare(result.plan, "Pro");
  }

  function test_claude_token_login_failures() {
    var nowMs = 1786732800000;
    compare(UsageLogic.claudeToken(null, nowMs).ok, false);
    compare(UsageLogic.claudeToken(null, nowMs).error, "claude-login");
    compare(UsageLogic.claudeToken({}, nowMs).error, "claude-login");
    compare(UsageLogic.claudeToken({ claudeAiOauth: {} }, nowMs).error, "claude-login");
    compare(UsageLogic.claudeToken({ claudeAiOauth: { accessToken: "" } }, nowMs).error, "claude-login");
    var bad = { claudeAiOauth: { accessToken: "bad token!", expiresAt: nowMs + 3600000 } };
    compare(UsageLogic.claudeToken(bad, nowMs).error, "claude-login");
  }

  function test_claude_token_expired() {
    var nowMs = 1786732800000;
    var soon = { claudeAiOauth: { accessToken: "abc", expiresAt: nowMs + 59000 } };
    compare(UsageLogic.claudeToken(soon, nowMs).error, "claude-expired");
    var past = { claudeAiOauth: { accessToken: "abc", expiresAt: nowMs - 1000 } };
    compare(UsageLogic.claudeToken(past, nowMs).error, "claude-expired");
    var edge = { claudeAiOauth: { accessToken: "abc", expiresAt: nowMs + 61000 } };
    compare(UsageLogic.claudeToken(edge, nowMs).ok, true);
  }

  function test_parse_claude_usage_ok() {
    var nowMs = Date.parse("2026-12-14T12:00:00Z");
    var data = {
      five_hour: { utilization: 25, resets_at: "2026-12-14T20:00:00Z" },
      seven_day: { utilization: 60.4, resets_at: "2026-12-21T12:00:00Z" },
      seven_day_opus: null,
      seven_day_sonnet: { utilization: 10, resets_at: "2026-12-21T12:00:00Z" },
      extra_usage: {
        is_enabled: true, monthly_limit: 12000, used_credits: 0,
        decimal_places: 2, utilization: 0, currency: "BRL"
      }
    };
    var result = UsageLogic.parseClaudeUsage(data, "Pro", nowMs);
    compare(result.ok, true);
    compare(result.snapshot.windows.length, 3);
    compare(result.snapshot.windows[0].id, "session");
    compare(result.snapshot.windows[0].percent, 25);
    compare(result.snapshot.windows[0].endMs, Date.parse("2026-12-14T20:00:00Z"));
    compare(result.snapshot.windows[0].startMs, Date.parse("2026-12-14T20:00:00Z") - 5 * 3600 * 1000);
    compare(result.snapshot.windows[1].id, "weekly");
    compare(result.snapshot.extra.enabled, true);
    compare(result.snapshot.extra.used, 0);
    compare(result.snapshot.extra.limit, 120);
    compare(result.snapshot.extra.currency, "BRL");
  }

  function test_extra_usage_requires_a_numeric_limit() {
    const data = {
      five_hour: { utilization: 25 },
      extra_usage: { is_enabled: true, monthly_limit: "12000" }
    };
    var result = UsageLogic.parseClaudeUsage(data, "Pro", 0);
    compare(result.snapshot.extra, null);
    data.extra_usage = { is_enabled: false, monthly_limit: 12000 };
    result = UsageLogic.parseClaudeUsage(data, "Pro", 0);
    compare(result.snapshot.extra.limit, 12000);
  }

  function test_parse_claude_usage_failures() {
    var nowMs = 1786732800000;
    compare(UsageLogic.parseClaudeUsage(null, "Pro", nowMs).error, "parse");
    compare(UsageLogic.parseClaudeUsage({}, "Pro", nowMs).error, "parse");
    var badUtil = { five_hour: { utilization: "high", resets_at: "2026-12-14T20:00:00Z" } };
    compare(UsageLogic.parseClaudeUsage(badUtil, "Pro", nowMs).error, "parse");
  }

  function test_pace_and_status() {
    var nowMs = 1000000000000;
    var window = { percent: 32, startMs: nowMs - 3600000, endMs: nowMs + 4 * 3600000 };
    var p = UsageLogic.pace(window, nowMs);
    compare(p.elapsed, 20);
    compare(p.delta, 12);
    compare(UsageLogic.status({ percent: 95, startMs: 0, endMs: 1 }, nowMs), "critical");
    compare(UsageLogic.status(window, nowMs), "ahead");
    compare(UsageLogic.status({ percent: 10, startMs: nowMs - 3600000, endMs: nowMs + 4 * 3600 * 1000 }, nowMs), "ok");
    var noBounds = UsageLogic.pace({ percent: 10, startMs: null, endMs: null }, nowMs);
    compare(Object.keys(noBounds).length, 0);
  }

  function test_project_ended_windows() {
    var nowMs = 1000000000000;
    var snapshot = { windows: [
      { id: "session", percent: 80, startMs: nowMs - 7200000, endMs: nowMs - 1000 },
      { id: "weekly", percent: 30, startMs: nowMs - 3600000, endMs: nowMs + 3600000 }
    ] };
    var out = UsageLogic.project(snapshot, nowMs);
    compare(out.windows[0].percent, 0);
    compare(out.windows[0].startMs, null);
    compare(out.windows[0].endMs, null);
    compare(out.windows[1].percent, 30);
  }

  function test_format_countdown() {
    compare(UsageLogic.formatCountdown(4 * 86400000 + 22 * 3600000), "4d22h");
    compare(UsageLogic.formatCountdown(4 * 3600000 + 5 * 60000), "4h5m");
    compare(UsageLogic.formatCountdown(12 * 60000), "12m");
    compare(UsageLogic.formatCountdown(30000), "<1m");
  }

  function test_format_updated() {
    compare(UsageLogic.formatUpdated(30000), "just now");
    compare(UsageLogic.formatUpdated(3 * 60000), "3m ago");
    compare(UsageLogic.formatUpdated(2 * 3600000), "2h ago");
    compare(UsageLogic.formatUpdated(86400000), "1d ago");
  }

  function test_pace_caption() {
    var nowMs = 1000000000000;
    var w = { percent: 32, startMs: nowMs - 3600000, endMs: nowMs + 4 * 3600 * 1000 + 5 * 60000 };
    var caption = UsageLogic.paceCaption(w, nowMs);
    verify(caption.indexOf("resets in ") === 0);
    verify(caption.indexOf("pts ahead") !== -1);
    var behind = { percent: 5, startMs: nowMs - 3600000, endMs: nowMs + 4 * 3600 * 1000 };
    verify(UsageLogic.paceCaption(behind, nowMs).indexOf("pts behind") !== -1);
    var noBounds = { percent: 25, startMs: null, endMs: nowMs + 3600000 };
    compare(UsageLogic.paceCaption(noBounds, nowMs).indexOf("·"), -1);
    compare(UsageLogic.paceCaption({ percent: 25, startMs: null, endMs: null }, nowMs), "");
    compare(UsageLogic.formatMoney(0, 120, "BRL"), "0.00 / 120.00 BRL");
  }

  function test_bar_label() {
    var nowMs = 1000000000000;
    compare(UsageLogic.barLabel(null, nowMs), "--");
    var noEnd = { windows: [{ id: "session", percent: 25, startMs: null, endMs: null }] };
    compare(UsageLogic.barLabel(noEnd, nowMs), "25%");
    var full = { windows: [{ id: "session", percent: 25, startMs: nowMs - 1000, endMs: nowMs + (4 * 3600 + 5 * 60) * 1000 }] };
    compare(UsageLogic.barLabel(full, nowMs), "25% · 4h5m");
    compare(UsageLogic.windowTitle("session"), "Session (5h)");
    compare(UsageLogic.windowTitle("weekly"), "Weekly");
    compare(UsageLogic.windowTitle("weekly-opus"), "Weekly Opus");
    compare(UsageLogic.windowTitle("weekly-sonnet"), "Weekly Sonnet");
  }

  function test_build_curl_config() {
    var text = UsageLogic.buildCurlConfig("abc123", "claude-cli/2.1.281 (external, cli)");
    verify(text !== null);
    verify(text.indexOf('header = "Authorization: Bearer abc123"\n') !== -1);
    verify(text.indexOf('header = "anthropic-beta: oauth-2025-04-20"\n') !== -1);
    verify(text.indexOf('header = "User-Agent: claude-cli/2.1.281 (external, cli)"\n') !== -1);
    compare(UsageLogic.buildCurlConfig("bad token", "ua"), null);
    compare(UsageLogic.buildCurlConfig("abc", 'bad"ua'), null);
  }

  function test_split_response() {
    var split = UsageLogic.splitResponse('{"a":1}\n200');
    compare(split.body, '{"a":1}');
    compare(split.status, 200);
    var bad = UsageLogic.splitResponse("no-newline");
    compare(bad.status, 0);
  }

  function test_next_state() {
    compare(UsageLogic.nextState("loading", { kind: "ok", hasSnapshot: true }).state, "ready");
    compare(UsageLogic.nextState("ready", { kind: "login", hasSnapshot: false }).state, "signed-out");
    compare(UsageLogic.nextState("ready", { kind: "expired", hasSnapshot: false }).state, "expired");
    compare(UsageLogic.nextState("ready", { kind: "denied", hasSnapshot: false }).state, "expired");
    var stale = UsageLogic.nextState("ready", { kind: "offline", hasSnapshot: true });
    compare(stale.state, "stale");
    compare(stale.keepSnapshot, true);
    var err = UsageLogic.nextState("loading", { kind: "offline", hasSnapshot: false });
    compare(err.state, "error");
    compare(err.keepSnapshot, false);
    compare(UsageLogic.nextState("ready", { kind: "rate-limited", hasSnapshot: true }).state, "stale");
    compare(UsageLogic.nextState("loading", { kind: "parse", hasSnapshot: false }).state, "error");
  }

  function test_rate_limit_retry_time() {
    const now = Date.UTC(2026, 11, 14, 12);
    const interval = 300000;
    const response = UsageLogic.splitResponse('{}\n429 60');
    compare(response.status, 429);
    compare(UsageLogic.rateLimitRetryAt(response.retryAfter, now, interval), now + 60000);
    compare(UsageLogic.rateLimitRetryAt(new Date(now + 120000).toUTCString(), now, interval), now + 120000);
    compare(UsageLogic.rateLimitRetryAt("", now, interval), now + interval);
    compare(UsageLogic.rateLimitRetryAt("invalid", now, interval), now + interval);
    compare(UsageLogic.rateLimitRetryAt(new Date(now - 1000).toUTCString(), now, interval), now + interval);
  }

  function widget_like(state, windows) {
    return {
      providers: {
        claude: { state: state, snapshot: windows ? { provider: "claude", plan: "Pro", windows: windows, fetchedAt: 0 } : null, enabled: true },
        codex: { state: "loading", snapshot: null, enabled: true }
      },
      enabledIds: ["claude", "codex"],
      current: "claude"
    };
  }

  function test_usage_states_list() {
    compare(UsageLogic.USAGE_STATES, ["loading", "signed-out", "expired", "not-installed", "no-usage", "stale", "error", "ready"]);
  }

  function test_widget_model_tabs() {
    const model = UsageLogic.widgetModel(widget_like("ready", [{ id: "session", percent: 10, startMs: 0, endMs: 1000 }]), 500);
    compare(model.tabs.length, 2);
    compare(model.tabs[0], { id: "claude", short: "Claude", icon: "asterisk", selected: true });
    compare(model.tabs[1], { id: "codex", short: "Codex", icon: "terminal", selected: false });
    compare(model.text, "");
  }

  function test_widget_model_state_texts() {
    const cases = [
      ["loading", "--"], ["signed-out", "Signed out"], ["expired", "Expired"],
      ["not-installed", "Not installed"], ["no-usage", "No usage"], ["error", "Unavailable"]
    ];
    for (const [state, text] of cases) {
      const model = UsageLogic.widgetModel(widget_like(state, null), 0);
      compare(model.text, text);
      compare(model.rows, []);
    }
    compare(UsageLogic.widgetModel(widget_like("ready", []), 0).text, "--");
    compare(UsageLogic.widgetModel(widget_like("ready", null), 0).text, "--");
  }

  function test_widget_model_rows() {
    const windows = [
      { id: "session", percent: 95, startMs: 0, endMs: 1000 },
      { id: "weekly", percent: 80, startMs: 0, endMs: 1000 },
      { id: "weekly-opus", percent: 50, startMs: 0, endMs: 1000 }
    ];
    const model = UsageLogic.widgetModel(widget_like("ready", windows), 500);
    compare(model.text, "");
    compare(model.rows.length, 3);
    compare(model.rows[0], { title: "Session (5h)", percentText: "95%", percent: 95, status: "critical", dim: false });
    compare(model.rows[1], { title: "Weekly", percentText: "80%", percent: 80, status: "ahead", dim: false });
    compare(model.rows[2], { title: "Weekly Opus", percentText: "50%", percent: 50, status: "ok", dim: false });
  }

  function test_widget_model_stale_and_clamp() {
    const windows = [
      { id: "session", percent: 10, startMs: 0, endMs: 1000 },
      { id: "weekly", percent: 20, startMs: 0, endMs: 1000 },
      { id: "weekly-opus", percent: 30, startMs: 0, endMs: 1000 },
      { id: "weekly-sonnet", percent: 40, startMs: 0, endMs: 1000 }
    ];
    const model = UsageLogic.widgetModel(widget_like("stale", windows), 500);
    compare(model.text, "");
    compare(model.rows.length, 3);
    verify(model.rows.every(row => row.dim));
  }

  function test_spoken_texts() {
    var nowMs = 1000000000000;
    compare(UsageLogic.spokenCountdown((4 * 3600 + 5 * 60) * 1000), "4 hours 5 minutes");
    var w = { id: "session", percent: 32, startMs: nowMs - 3600000, endMs: nowMs + (4 * 3600 + 5 * 60) * 1000 };
    var text = UsageLogic.describeWindow(w, nowMs);
    verify(text.indexOf("Session") === 0);
    verify(text.indexOf("32 percent") !== -1);
    verify(text.indexOf("points ahead") !== -1);
  }
}
