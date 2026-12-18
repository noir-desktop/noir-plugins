.pragma library

var outcomes = ["ok", "login", "expired", "denied", "offline", "parse", "rate-limited",
  "no-usage", "timeout", "not-installed"];

function due(lastAttemptMs, nextAllowedMs, nowMs, intervalMs) {
  return nowMs >= nextAllowedMs && (lastAttemptMs === 0 || nowMs - lastAttemptMs >= intervalMs);
}

function timestamp(value) {
  return Number.isSafeInteger(value) && value >= 0;
}

function percent(value) {
  return Number.isFinite(value) && value >= 0 && value <= 100;
}

function optionalTime(value) {
  return timestamp(value) ? value : null;
}

function cachedSnapshot(snapshot, provider, nowMs) {
  if (!snapshot || snapshot.provider !== provider || !timestamp(snapshot.fetchedAt)
      || snapshot.fetchedAt > nowMs || !Array.isArray(snapshot.windows)) {
    return null;
  }
  var windows = snapshot.windows.filter(window => window && typeof window.id === "string"
    && percent(window.percent)).map(window => ({
    id: window.id,
    percent: window.percent,
    startMs: optionalTime(window.startMs),
    endMs: optionalTime(window.endMs),
    group: typeof window.group === "string" ? window.group : undefined,
    span: typeof window.span === "string" ? window.span : undefined
  }));
  if (!windows.length) {
    return null;
  }
  var extra = snapshot.extra;
  return {
    provider: provider,
    plan: typeof snapshot.plan === "string" ? snapshot.plan : "",
    fetchedAt: snapshot.fetchedAt,
    primary: snapshot.primary === "max" ? "max" : undefined,
    windows: windows,
    extra: extra && Number.isFinite(extra.used) && Number.isFinite(extra.limit) && percent(extra.percent)
      ? { used: extra.used, limit: extra.limit, percent: extra.percent,
          currency: typeof extra.currency === "string" ? extra.currency : "" }
      : null
  };
}

function decode(text, provider, nowMs) {
  var entry;
  try {
    entry = JSON.parse(text);
  } catch (error) {
    return null;
  }
  if (!entry || entry.version !== 1 || !timestamp(entry.lastAttemptMs) || entry.lastAttemptMs > nowMs) {
    return null;
  }
  return {
    lastAttemptMs: entry.lastAttemptMs,
    nextAllowedMs: timestamp(entry.nextAllowedMs) ? entry.nextAllowedMs : 0,
    outcome: outcomes.includes(entry.outcome) ? entry.outcome : "",
    snapshot: cachedSnapshot(entry.snapshot, provider, nowMs)
  };
}
