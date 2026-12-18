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

function parse(text, legacyText) {
  const legacyRaw = decode(legacyText).ai_usage;
  const legacy = legacyRaw && typeof legacyRaw === "object" && !Array.isArray(legacyRaw) ? legacyRaw : {};
  const raw = Object.assign({}, legacy, decode(text));
  const providers = ["claude", "codex", "agy", "muse"];
  const valid = (legacyRaw === undefined || legacy === legacyRaw)
    && ["show_codex", "show_agy", "show_muse"].every(key => raw[key] === undefined || typeof raw[key] === "boolean")
    && (raw.bar_provider === undefined || providers.includes(raw.bar_provider))
    && (raw.poll_minutes === undefined || Number.isInteger(raw.poll_minutes) && raw.poll_minutes >= 2 && raw.poll_minutes <= 60)
    && (raw.claude_user_agent === undefined || UsageLogic.isValidUserAgent(raw.claude_user_agent));
  return {
    valid: valid,
    showCodex: typeof raw.show_codex === "boolean" ? raw.show_codex : true,
    showAgy: typeof raw.show_agy === "boolean" ? raw.show_agy : true,
    showMuse: typeof raw.show_muse === "boolean" ? raw.show_muse : true,
    barProvider: providers.includes(raw.bar_provider) ? raw.bar_provider : "claude",
    pollMinutes: Number.isInteger(raw.poll_minutes) && raw.poll_minutes >= 2 && raw.poll_minutes <= 60 ? raw.poll_minutes : 5,
    claudeUserAgent: UsageLogic.isValidUserAgent(raw.claude_user_agent) ? raw.claude_user_agent : "claude-cli/2.1.281 (external, cli)"
  };
}
