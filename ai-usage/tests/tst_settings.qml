import QtQuick
import QtTest
import "../lib/settings.js" as Settings

TestCase {
  name: "AiUsageSettings"
  function readLegacy(input) { return Settings.legacyValues(input); }
  function hostMap(input) { return Settings.mapHostSettings(input); }

  function test_map_host_settings() {
    const mapped = hostMap({
      show_codex: false,
      show_agy: false,
      show_muse: true,
      bar_provider: "muse",
      poll_minutes: 9,
      claude_user_agent: "test-agent/1.0"
    });
    compare(mapped.showCodex, false);
    compare(mapped.showAgy, false);
    compare(mapped.showMuse, true);
    compare(mapped.barProvider, "muse");
    compare(mapped.pollMinutes, 9);
    compare(mapped.claudeUserAgent, "test-agent/1.0");
  }

  function test_legacy_values_are_validated_independently() {
    const result = readLegacy('{"ai_usage":{"show_codex":false,"show_agy":1,"poll_minutes":99,"claude_user_agent":"my-agent/1.0"}}');
    compare(result.showCodex, false);
    compare(result.showAgy, true);
    compare(result.pollMinutes, 5);
    compare(result.claudeUserAgent, "my-agent/1.0");
  }
  function test_usage_provider_defaults() {
    for (const input of ["", "invalid", "{}", '{"ai_usage":{}}', '{"ai_usage":false}']) {
      const config = readLegacy(input);
      compare(config.showCodex, true);
      compare(config.showAgy, true);
      compare(config.showMuse, true);
      compare(config.barProvider, "claude");
    }
  }

  function test_usage_provider_validation() {
    const config = readLegacy('{"ai_usage":{"show_codex":false,"show_agy":1,"show_muse":false,"bar_provider":"muse","poll_minutes":9}}');
    compare(config.valid, false);
    compare(config.showCodex, false);
    compare(config.showAgy, true);
    compare(config.showMuse, false);
    compare(config.barProvider, "muse");
    compare(config.pollMinutes, 9);
    compare(readLegacy('{"ai_usage":{"bar_provider":"other"}}').barProvider, "claude");
    compare(readLegacy('{"ai_usage":{"bar_provider":"other"}}').valid, false);
  }

  function test_ai_usage_defaults() {
    for (const input of [undefined, "", "{}", '{"ai_usage":{}}']) {
      const result = readLegacy(input);
      compare(result.pollMinutes, 5);
      compare(result.claudeUserAgent, "claude-cli/2.1.281 (external, cli)");
    }
    verify(readLegacy("{}").valid);
  }

  function test_ai_usage_early_returns_carry_defaults() {
    for (const input of ["not json", "[]", "null"]) {
      const result = readLegacy(input);
      compare(result.pollMinutes, 5);
      compare(result.claudeUserAgent, "claude-cli/2.1.281 (external, cli)");
    }
  }

  function test_ai_usage_poll_minutes_validation() {
    const good = readLegacy('{"ai_usage":{"poll_minutes":10}}');
    compare(good.pollMinutes, 10);
    verify(good.valid);
    const badMinutes = ["5", 1, 61, 2.5, null, true];
    for (const minutes of badMinutes) {
      const result = readLegacy(JSON.stringify({ ai_usage: { poll_minutes: minutes }, bar: { height: 48 } }));
      compare(result.pollMinutes, 5);
      verify(!result.valid);
    }
    compare(readLegacy('{"ai_usage":{"poll_minutes":2}}').pollMinutes, 2);
    compare(readLegacy('{"ai_usage":{"poll_minutes":60}}').pollMinutes, 60);
  }

  function test_ai_usage_user_agent_validation() {
    const custom = readLegacy('{"ai_usage":{"claude_user_agent":"my-agent/1.0"}}');
    compare(custom.claudeUserAgent, "my-agent/1.0");
    verify(custom.valid);
    const badAgents = ["", "x".repeat(201), "has\\nnewline", "tab\\there", 42, null];
    for (const agent of badAgents) {
      const result = readLegacy(JSON.stringify({ ai_usage: { claude_user_agent: agent }, bar: { height: 48 } }));
      compare(result.claudeUserAgent, "claude-cli/2.1.281 (external, cli)");
      verify(!result.valid);
    }
    const quoted = readLegacy('{"ai_usage":{"claude_user_agent":"quote\\"here"},"bar":{"height":48}}');
    compare(quoted.claudeUserAgent, "claude-cli/2.1.281 (external, cli)");
    verify(!quoted.valid);
    const slashed = readLegacy('{"ai_usage":{"claude_user_agent":"back\\\\slash"},"bar":{"height":48}}');
    compare(slashed.claudeUserAgent, "claude-cli/2.1.281 (external, cli)");
    verify(!slashed.valid);
  }

  function test_ai_usage_non_object_is_invalid() {
    const result = readLegacy('{"ai_usage":"x","bar":{"height":48}}');
    compare(result.pollMinutes, 5);
    compare(result.claudeUserAgent, "claude-cli/2.1.281 (external, cli)");
    verify(!result.valid);
  }

  function test_ai_usage_keys_validated_independently() {
    const result = readLegacy('{"ai_usage":{"poll_minutes":99,"claude_user_agent":"my-agent/1.0"}}');
    compare(result.pollMinutes, 5);
    compare(result.claudeUserAgent, "my-agent/1.0");
    verify(!result.valid);
  }

}
