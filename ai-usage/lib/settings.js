.pragma library
.import "usage.js" as UsageLogic

function decode(text) {
  try {
    const data = JSON.parse(text);
    return data && typeof data === "object" && !Array.isArray(data) ? data : {};
  } catch (error) {
    return {};
  }
}

function mapHostSettings(values) {
  const raw = values && typeof values === "object" && !Array.isArray(values) ? values : {};
  const providers = ["claude", "codex", "agy", "muse"];
  return {
    showCodex: typeof raw.show_codex === "boolean" ? raw.show_codex : true,
    showAgy: typeof raw.show_agy === "boolean" ? raw.show_agy : true,
    showMuse: typeof raw.show_muse === "boolean" ? raw.show_muse : true,
    barProvider: providers.includes(raw.bar_provider) ? raw.bar_provider : "claude",
    pollMinutes: Number.isInteger(raw.poll_minutes) && raw.poll_minutes >= 2 && raw.poll_minutes <= 60 ? raw.poll_minutes : 5,
    claudeUserAgent: UsageLogic.isValidUserAgent(raw.claude_user_agent) ? raw.claude_user_agent : "claude-cli/2.1.281 (external, cli)"
  };
}

function legacyValues(text) {
  const root = decode(text);
  const raw = root.ai_usage && typeof root.ai_usage === "object" && !Array.isArray(root.ai_usage)
    ? root.ai_usage
    : {};
  const validValues = {};
  if (typeof raw.show_codex === "boolean") validValues.show_codex = raw.show_codex;
  if (typeof raw.show_agy === "boolean") validValues.show_agy = raw.show_agy;
  if (typeof raw.show_muse === "boolean") validValues.show_muse = raw.show_muse;
  if (["claude", "codex", "agy", "muse"].includes(raw.bar_provider)) validValues.bar_provider = raw.bar_provider;
  if (Number.isInteger(raw.poll_minutes) && raw.poll_minutes >= 2 && raw.poll_minutes <= 60) {
    validValues.poll_minutes = raw.poll_minutes;
  }
  if (UsageLogic.isValidUserAgent(raw.claude_user_agent)) {
    validValues.claude_user_agent = raw.claude_user_agent;
  }
  const mapped = mapHostSettings(validValues);
  let valid = root.ai_usage === undefined || (typeof root.ai_usage === "object" && !Array.isArray(root.ai_usage));
  valid = valid && Object.keys(validValues).length === Object.keys(raw).filter(key => raw[key] !== undefined).length;
  mapped.valid = valid;
  for (const key of Object.keys(validValues)) {
    mapped[key] = validValues[key];
  }
  return mapped;
}
