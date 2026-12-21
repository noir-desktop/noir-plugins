.pragma library

// Pure AI usage logic for the bar item and the panel.
// The QML layer reads files and runs curl; every rule lives here so the
// tests need no Quickshell module and no network.
// Tested without a compositor by tst_usage.qml.

var TOKEN_RE = /^[A-Za-z0-9._~+/=-]+(?![\s\S])/;
var EXPIRY_MARGIN_MS = 60000;
var DEFAULT_USER_AGENT = "claude-cli/2.1.281 (external, cli)";
var FIVE_HOURS_MS = 5 * 3600 * 1000;
var WEEK_MS = 7 * 24 * 3600 * 1000;

var WINDOW_ORDER = [
  { key: "five_hour", id: "session", lengthMs: FIVE_HOURS_MS },
  { key: "seven_day", id: "weekly", lengthMs: WEEK_MS },
  { key: "seven_day_opus", id: "weekly-opus", lengthMs: WEEK_MS },
  { key: "seven_day_sonnet", id: "weekly-sonnet", lengthMs: WEEK_MS }
];

var WINDOW_TITLES = {
  "session": "Session (5h)",
  "weekly": "Weekly",
  "weekly-opus": "Weekly Opus",
  "weekly-sonnet": "Weekly Sonnet"
};

function isPlainObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function capitalize(text) {
  if (typeof text !== "string" || text === "") {
    return "";
  }
  return text.charAt(0).toUpperCase() + text.slice(1);
}

function isValidToken(token) {
  return typeof token === "string" && token !== "" && TOKEN_RE.test(token);
}

function isValidUserAgent(userAgent) {
  if (typeof userAgent !== "string" || userAgent === "" || userAgent.length > 200) {
    return false;
  }
  if (userAgent.indexOf('"') !== -1 || userAgent.indexOf("\\") !== -1) {
    return false;
  }
  for (var i = 0; i < userAgent.length; i++) {
    var code = userAgent.charCodeAt(i);
    if (code < 32 || code > 126) {
      return false;
    }
  }
  return true;
}

function claudeToken(data, nowMs) {
  var oauth = isPlainObject(data) ? data.claudeAiOauth : null;
  if (!isPlainObject(oauth) || !isValidToken(oauth.accessToken)) {
    return { ok: false, error: "claude-login" };
  }
  if (typeof oauth.expiresAt !== "number" || oauth.expiresAt - nowMs <= EXPIRY_MARGIN_MS) {
    return { ok: false, error: "claude-expired" };
  }
  return { ok: true, token: oauth.accessToken, plan: capitalize(oauth.subscriptionType) };
}

function parseWindow(key, entry) {
  if (!isPlainObject(entry)) {
    return null;
  }
  if (typeof entry.utilization !== "number" || !isFinite(entry.utilization)) {
    return null;
  }
  var endMs = null;
  if (typeof entry.resets_at === "string") {
    var parsed = Date.parse(entry.resets_at);
    endMs = isFinite(parsed) ? parsed : null;
  }
  return makeWindow(key.id, entry.utilization, endMs, key.lengthMs);
}

function parseExtra(raw) {
  if (!isPlainObject(raw) || !number(raw.monthly_limit)) {
    return null;
  }
  var decimals = raw.decimal_places;
  var factor = Number.isInteger(decimals) && decimals >= 0 ? Math.pow(10, decimals) : 1;
  var scale = isFinite(factor) ? factor : 1;
  var usedCredits = number(raw.used_credits) ? raw.used_credits : 0;
  return {
    enabled: raw.is_enabled === true,
    used: usedCredits / scale,
    limit: raw.monthly_limit / scale,
    percent: typeof raw.utilization === "number" && isFinite(raw.utilization) ? raw.utilization : 0,
    currency: typeof raw.currency === "string" ? raw.currency : ""
  };
}

function parseClaudeUsage(data, plan, nowMs) {
  if (!isPlainObject(data)) {
    return { ok: false, error: "parse" };
  }
  var windows = [];
  for (var i = 0; i < WINDOW_ORDER.length; i++) {
    var window = parseWindow(WINDOW_ORDER[i], data[WINDOW_ORDER[i].key]);
    if (window !== null) {
      windows.push(window);
    }
  }
  if (windows.length === 0) {
    return { ok: false, error: "parse" };
  }
  return {
    ok: true,
    snapshot: {
      provider: "claude",
      plan: typeof plan === "string" ? plan : "",
      windows: windows,
      extra: parseExtra(data.extra_usage),
      fetchedAt: nowMs
    }
  };
}

function pace(window, nowMs) {
  if (!window || window.startMs === null || window.startMs === undefined
      || window.endMs === null || window.endMs === undefined) {
    return {};
  }
  var span = window.endMs - window.startMs;
  if (!(span > 0)) {
    return {};
  }
  var elapsed = Math.round(Math.min(100, Math.max(0, (nowMs - window.startMs) / span * 100)));
  return { elapsed: elapsed, delta: Math.round(window.percent) - elapsed };
}

function status(window, nowMs) {
  if (Math.round(window.percent) >= 90) {
    return "critical";
  }
  if (pace(window, nowMs).delta > 10) {
    return "ahead";
  }
  return "ok";
}

function project(snapshot, nowMs) {
  var ended = false;
  var windows = snapshot.windows.map(function (window) {
    if (window.endMs !== null && window.endMs !== undefined && window.endMs <= nowMs) {
      ended = true;
      return Object.assign({}, window, { percent: 0, startMs: null, endMs: null });
    }
    return window;
  });
  if (!ended) {
    return snapshot;
  }
  return Object.assign({}, snapshot, { windows: windows });
}

function formatCountdown(ms) {
  var remaining = Math.max(0, Math.floor(ms));
  var days = Math.floor(remaining / 86400000);
  var hours = Math.floor((remaining % 86400000) / 3600000);
  var minutes = Math.floor((remaining % 3600000) / 60000);
  if (days >= 1) {
    return days + "d" + hours + "h";
  }
  if (hours >= 1) {
    return hours + "h" + minutes + "m";
  }
  if (minutes >= 1) {
    return minutes + "m";
  }
  return "<1m";
}

function formatUpdated(ageMs) {
  var age = Math.max(0, Math.floor(ageMs));
  if (age < 60000) {
    return "just now";
  }
  if (age < 3600000) {
    return Math.floor(age / 60000) + "m ago";
  }
  if (age < 86400000) {
    return Math.floor(age / 3600000) + "h ago";
  }
  return Math.floor(age / 86400000) + "d ago";
}

function paceCaption(window, nowMs) {
  if (window.endMs === null || window.endMs === undefined) {
    return "";
  }
  var text = "resets in " + formatCountdown(window.endMs - nowMs);
  var p = pace(window, nowMs);
  if (p.delta === undefined) {
    return text;
  }
  if (p.delta > 0) {
    return text + " · " + p.delta + " pts ahead";
  }
  if (p.delta < 0) {
    return text + " · " + (-p.delta) + " pts behind";
  }
  return text + " · on pace";
}

function formatMoney(used, limit, currency) {
  return used.toFixed(2) + " / " + limit.toFixed(2) + " " + currency;
}

function primaryWindow(snapshot) {
  if (!snapshot || !Array.isArray(snapshot.windows) || snapshot.windows.length === 0) {
    return null;
  }
  if (snapshot.primary === "max") {
    return snapshot.windows.reduce(function (best, window) {
      return window.percent > best.percent ? window : best;
    });
  }
  for (var i = 0; i < snapshot.windows.length; i++) {
    if (snapshot.windows[i].id === "session") {
      return snapshot.windows[i];
    }
  }
  return snapshot.windows[0];
}

function barLabel(snapshot, nowMs) {
  var projected = snapshot ? project(snapshot, nowMs) : null;
  var window = primaryWindow(projected);
  if (window === null) {
    return "--";
  }
  var label = String(Math.round(window.percent)) + "%";
  if (window.endMs !== null && window.endMs !== undefined) {
    label += " · " + formatCountdown(window.endMs - nowMs);
  }
  return label;
}

function windowTitle(id) {
  return Object.prototype.hasOwnProperty.call(WINDOW_TITLES, id) ? WINDOW_TITLES[id] : id;
}

function buildCurlConfig(token, userAgent) {
  if (!isValidToken(token) || !isValidUserAgent(userAgent)) {
    return null;
  }
  return "header = \"Authorization: Bearer " + token + "\"\n"
    + "header = \"anthropic-beta: oauth-2025-04-20\"\n"
    + "header = \"User-Agent: " + userAgent + "\"\n";
}

function splitResponse(output) {
  var text = typeof output === "string" ? output : "";
  var index = text.lastIndexOf("\n");
  if (index === -1) {
    return { body: text, status: 0, retryAfter: "" };
  }
  var metadata = /^(\d{3})(?:[ \t]+(.*))?$/.exec(text.slice(index + 1).trim());
  return {
    body: text.slice(0, index),
    status: metadata ? Number(metadata[1]) : 0,
    retryAfter: metadata ? metadata[2] || "" : ""
  };
}

function rateLimitRetryAt(retryAfter, nowMs, pollIntervalMs) {
  var value = typeof retryAfter === "string" ? retryAfter.trim() : "";
  var deadline = /^\d+$/.test(value) ? nowMs + Number(value) * 1000 : Date.parse(value);
  return Number.isSafeInteger(deadline) && deadline > nowMs ? deadline : nowMs + pollIntervalMs;
}

function nextState(prev, outcome) {
  var kind = outcome ? outcome.kind : "";
  var hasSnapshot = outcome ? outcome.hasSnapshot === true : false;
  if (kind === "ok") {
    return { state: "ready", keepSnapshot: true };
  }
  if (kind === "login") {
    return { state: "signed-out", keepSnapshot: false };
  }
  if (kind === "expired" || kind === "denied") {
    return { state: "expired", keepSnapshot: false };
  }
  if (kind === "no-usage") {
    return { state: hasSnapshot ? "stale" : "no-usage", keepSnapshot: hasSnapshot };
  }
  if (kind === "rate-limited" || kind === "offline" || kind === "parse") {
    if (hasSnapshot) {
      return { state: "stale", keepSnapshot: true };
    }
    return { state: "error", keepSnapshot: false };
  }
  return { state: prev, keepSnapshot: hasSnapshot };
}

function spokenUnit(value, singular, plural) {
  return value + " " + (value === 1 ? singular : plural);
}

function spokenCountdown(ms) {
  var remaining = Math.max(0, Math.floor(ms));
  var days = Math.floor(remaining / 86400000);
  var hours = Math.floor((remaining % 86400000) / 3600000);
  var minutes = Math.floor((remaining % 3600000) / 60000);
  if (days >= 1) {
    return spokenUnit(days, "day", "days") + " " + spokenUnit(hours, "hour", "hours");
  }
  if (hours >= 1) {
    return spokenUnit(hours, "hour", "hours") + " " + spokenUnit(minutes, "minute", "minutes");
  }
  if (minutes >= 1) {
    return spokenUnit(minutes, "minute", "minutes");
  }
  return "less than a minute";
}

function describeWindow(window, nowMs, title) {
  var text = (title || windowTitle(window.id)) + ", " + Math.round(window.percent) + " percent";
  if (window.endMs === null || window.endMs === undefined) {
    return text;
  }
  text += ", resets in " + spokenCountdown(window.endMs - nowMs);
  var p = pace(window, nowMs);
  if (p.delta === undefined) {
    return text;
  }
  if (p.delta > 0) {
    return text + ", " + p.delta + " points ahead";
  }
  if (p.delta < 0) {
    return text + ", " + (-p.delta) + " points behind";
  }
  return text + ", on pace";
}

var PROVIDER_LABELS = {
  claude: { icon: "asterisk", name: "Claude Code", short: "Claude" },
  codex: { icon: "terminal", name: "Codex", short: "Codex" },
  agy: { icon: "orbit", name: "Antigravity", short: "Agy" },
  muse: { icon: "audio-waveform", name: "Muse", short: "Muse" }
};

function providerIcon(id) {
  return PROVIDER_LABELS[id].icon;
}

function providerName(id) {
  return PROVIDER_LABELS[id].name;
}

function providerShort(id) {
  return PROVIDER_LABELS[id].short;
}

function nextProvider(enabled, current, step) {
  if (!enabled.length) {
    return "claude";
  }
  var index = enabled.indexOf(current);
  return index < 0 ? enabled[0] : enabled[(index + step + enabled.length) % enabled.length];
}

function slug(name, index) {
  return name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "") || String(index);
}

function validAccountId(accountId) {
  return typeof accountId === "string" && /^[A-Za-z0-9_-]+(?![\s\S])/.test(accountId);
}

function codexToken(data) {
  var tokens = isPlainObject(data) ? data.tokens : null;
  if (!isPlainObject(tokens) || !isValidToken(tokens.access_token)) {
    return { ok: false, error: "codex-login" };
  }
  var accountId = tokens.account_id ?? "";
  if (accountId !== "" && !validAccountId(accountId)) {
    return { ok: false, error: "codex-login" };
  }
  return { ok: true, token: tokens.access_token, accountId: accountId };
}

function buildCodexConfig(token, accountId) {
  if (!isValidToken(token) || (accountId !== "" && !validAccountId(accountId))) {
    return null;
  }
  var config = 'header = "Authorization: Bearer ' + token + '"\n'
    + 'header = "User-Agent: codex-cli"\n';
  return accountId === "" ? config : config + 'header = "ChatGPT-Account-Id: ' + accountId + '"\n';
}

function number(value) {
  return typeof value === "number" && isFinite(value);
}

function clampPercent(value) {
  return Math.min(100, Math.max(0, value));
}

function makeWindow(id, percent, endMs, lengthMs) {
  return {
    id: id,
    percent: percent,
    startMs: endMs !== null && lengthMs > 0 ? endMs - lengthMs : null,
    endMs: endMs
  };
}

function resultFor(provider, plan, windows, nowMs, primary) {
  if (!windows.length) {
    return { ok: false, error: "parse" };
  }
  return {
    ok: true,
    snapshot: { provider: provider, plan: plan, windows: windows, fetchedAt: nowMs, primary: primary }
  };
}

function uniqueId(base, ids) {
  var id = base;
  var suffix = 2;
  while (ids.has(id)) {
    id = base + "-" + suffix++;
  }
  ids.add(id);
  return id;
}

function codexWindows(block, nowMs, ids, group, prefix) {
  if (!isPlainObject(block)) {
    return [];
  }
  var windows = [];
  [block.primary_window, block.secondary_window].forEach(function (entry, index) {
    if (!isPlainObject(entry) || !number(entry.used_percent)) {
      return;
    }
    var seconds = number(entry.limit_window_seconds) && entry.limit_window_seconds > 0
      ? entry.limit_window_seconds : null;
    var span = index === 0 ? "session" : "weekly";
    if (seconds !== null && seconds <= 21600) {
      span = "session";
    } else if (seconds !== null && seconds >= 518400) {
      span = "weekly";
    }
    var endMs = null;
    if (number(entry.reset_at) && entry.reset_at > 0) {
      endMs = entry.reset_at * 1000;
    } else if (number(entry.reset_after_seconds) && entry.reset_after_seconds >= 0) {
      endMs = nowMs + entry.reset_after_seconds * 1000;
    }
    var id = uniqueId(prefix + span, ids);
    var window = makeWindow(id, clampPercent(entry.used_percent), endMs, seconds * 1000);
    if (prefix) {
      window.group = group;
      window.span = span;
    }
    windows.push(window);
  });
  return windows;
}

function parseCodexUsage(data, nowMs) {
  if (!isPlainObject(data)) {
    return { ok: false, error: "parse" };
  }
  var ids = new Set();
  var windows = codexWindows(data.rate_limit, nowMs, ids, "", "");
  if (Array.isArray(data.additional_rate_limits)) {
    data.additional_rate_limits.forEach(function (entry, index) {
      if (!isPlainObject(entry)) {
        return;
      }
      var name = nonEmptyText(entry.limit_name) || nonEmptyText(entry.metered_feature) || "#" + (index + 1);
      windows.push.apply(windows, codexWindows(entry.rate_limit, nowMs, ids, name, "extra:" + slug(name, index + 1) + ":"));
    });
  }
  return resultFor("codex", capitalize(data.plan_type), windows, nowMs);
}

function nonEmptyText(value) {
  return typeof value === "string" ? value.trim() : "";
}

function parseAgyQuota(data, nowMs) {
  if (!isPlainObject(data) || data.status !== "SUCCESS") {
    return { ok: false, error: "agy-login" };
  }
  var groups = data.command?.data?.groups;
  var ids = new Set();
  var windows = [];
  if (Array.isArray(groups)) {
    groups.forEach(function (group) {
      if (!isPlainObject(group) || !Array.isArray(group.buckets)) {
        return;
      }
      group.buckets.forEach(function (bucket) {
        if (!isPlainObject(bucket) || !number(bucket.remaining_fraction)) {
          return;
        }
        var span = "quota";
        var lengthMs = null;
        if (bucket.window === "5h") {
          span = "session";
          lengthMs = FIVE_HOURS_MS;
        } else if (bucket.window === "weekly") {
          span = "weekly";
          lengthMs = WEEK_MS;
        }
        var reset = typeof bucket.reset_time === "string" ? Date.parse(bucket.reset_time) : NaN;
        var id = uniqueId(nonEmptyText(bucket.id) || span, ids);
        var window = makeWindow(id, clampPercent((1 - bucket.remaining_fraction) * 100), number(reset) ? reset : null, lengthMs);
        window.group = nonEmptyText(group.name);
        window.span = span;
        windows.push(window);
      });
    });
  }
  return resultFor("agy", "", windows, nowMs, "max");
}

function parseMuseUsage(data, nowMs) {
  if (data === null) {
    return { ok: false, error: "muse-login" };
  }
  var allowance = isPlainObject(data) ? data.allowance : null;
  if (isPlainObject(data) && data.allowance === null) {
    return { ok: false, error: "no-usage" };
  }
  if (!isPlainObject(allowance)) {
    return { ok: false, error: "parse" };
  }
  var windows = [];
  var entries = [allowance.window, allowance.weekly];
  for (var i = 0; i < entries.length; i++) {
    var entry = entries[i];
    if (!isPlainObject(entry) || !number(entry.usedPercent)
        || entry.usedPercent < 0 || entry.usedPercent > 100
        || !number(entry.resetsAtMs) || entry.resetsAtMs <= 0) {
      return { ok: false, error: "parse" };
    }
    windows.push(makeWindow(i === 0 ? "session" : "weekly", entry.usedPercent, entry.resetsAtMs, null));
  }
  return resultFor("muse", capitalize(allowance.tier), windows, nowMs, "max");
}

function groupWindows(snapshot) {
  if (snapshot.provider !== "agy") {
    return [{ heading: "", cards: snapshot.windows }];
  }
  var groups = new Map();
  snapshot.windows.forEach(function (window) {
    if (!groups.has(window.group)) {
      groups.set(window.group, { heading: window.group, cards: [] });
    }
    groups.get(window.group).cards.push(window);
  });
  return Array.from(groups.values());
}

function cardTitle(window, provider) {
  if (provider === "agy") {
    return window.span === "session" ? "5h" : window.span === "weekly" ? "Weekly" : "Quota";
  }
  if (provider === "codex") {
    var duplicate = /-(\d+)$/.exec(window.id);
    var suffix = duplicate ? " (" + duplicate[1] + ")" : "";
    if (window.group) {
      return window.group + (window.span === "session" ? " (5h)" : " weekly") + suffix;
    }
    if (duplicate) {
      return windowTitle(window.id.slice(0, duplicate.index)) + suffix;
    }
  }
  return windowTitle(window.id);
}

function decodeJson(text) {
  try {
    return JSON.parse(text);
  } catch (error) {
    return null;
  }
}

function cliOutcome(provider, exitCode, text, nowMs) {
  if (exitCode !== 0 || !text.trim()) {
    return { kind: "login", snapshot: null };
  }
  var data;
  try {
    data = JSON.parse(text);
  } catch (error) {
    return { kind: "parse", snapshot: null };
  }
  var parsed = provider === "agy" ? parseAgyQuota(data, nowMs) : parseMuseUsage(data, nowMs);
  if (parsed.ok) {
    return { kind: "ok", snapshot: parsed.snapshot };
  }
  var kind = parsed.error === "agy-login" || parsed.error === "muse-login" ? "login" : parsed.error;
  return { kind: kind, snapshot: null };
}

// Every provider state the panel and the widget branch on. The panel
// keeps its longer qsTr messages with the provider name in UsagePanel.qml
// (.pragma libraries cannot call qsTr); the widget uses SHORT_STATE_TEXT.
var USAGE_STATES = ["loading", "signed-out", "expired", "not-installed", "no-usage", "stale", "error", "ready"];

var SHORT_STATE_TEXT = {
  "loading": "--",
  "signed-out": "Signed out",
  "expired": "Expired",
  "not-installed": "Not installed",
  "no-usage": "No usage",
  "error": "Unavailable"
};

function shortStateText(state) {
  return Object.prototype.hasOwnProperty.call(SHORT_STATE_TEXT, state) ? SHORT_STATE_TEXT[state] : "--";
}

// Pure model behind the desktop widget card. serviceLike is
// { providers: { <id>: { state, snapshot, enabled } }, enabledIds, current }
// with plain objects in tests and the QML service in the shell.
function widgetModel(serviceLike, nowMs) {
  var providers = serviceLike && isPlainObject(serviceLike.providers) ? serviceLike.providers : {};
  var enabledIds = serviceLike && Array.isArray(serviceLike.enabledIds) ? serviceLike.enabledIds : [];
  var current = serviceLike ? serviceLike.current : "";
  var tabs = [];
  for (var i = 0; i < enabledIds.length; i++) {
    var id = enabledIds[i];
    tabs.push({ id: id, short: providerShort(id), icon: providerIcon(id), selected: id === current });
  }
  var entry = Object.prototype.hasOwnProperty.call(providers, current) ? providers[current] : null;
  var state = entry && typeof entry.state === "string" ? entry.state : "loading";
  var rows = [];
  var text = "";
  if (state !== "ready" && state !== "stale") {
    text = shortStateText(state);
  } else {
    var snapshot = entry && entry.snapshot ? project(entry.snapshot, nowMs) : null;
    var cards = snapshot ? groupWindows(snapshot).reduce(function (acc, group) {
      return acc.concat(group.cards);
    }, []) : [];
    var windows = cards.slice(0, 3);
    if (windows.length === 0) {
      text = "--";
    } else {
      var dim = state === "stale";
      for (var j = 0; j < windows.length; j++) {
        var window = windows[j];
        rows.push({
          title: cardTitle(window, snapshot.provider),
          percentText: Math.round(window.percent) + "%",
          percent: window.percent,
          status: status(window, nowMs),
          dim: dim
        });
      }
    }
  }
  return { tabs: tabs, rows: rows, text: text };
}

function tooltipRows(provider, plan, snapshot, nowMs) {
  const rows = [{ label: plan ? provider : "Provider", value: plan || provider }];
  if (snapshot && snapshot.windows) {
    for (const window of snapshot.windows.slice(0, 2)) {
      let value = Math.round(window.percent) + "%";
      if (window.endMs !== null && window.endMs !== undefined) {
        value += " · resets in " + spokenCountdown(window.endMs - nowMs);
      }
      rows.push({ label: cardTitle(window, snapshot.provider), value: value });
    }
  }
  return rows;
}
