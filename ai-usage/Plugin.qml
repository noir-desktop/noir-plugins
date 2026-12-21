import QtQuick
import Quickshell
import Quickshell.Io
import "lib/usage.js" as UsageLogic
import "lib/usage-cache.js" as Cache
import "lib/settings.js" as Settings

Scope {
  id: root

  required property string pluginVersion
  required property var theme
  required property string configDir
  required property var settings
  readonly property var hostSettings: Settings.mapHostSettings(settings)
  signal settingsRequested()
  readonly property var current: providers[barProvider]
  readonly property var currentSnapshot: current.snapshot ? UsageLogic.project(current.snapshot, nowMs) : null
  readonly property var primary: UsageLogic.primaryWindow(currentSnapshot)
  readonly property bool live: current.state === "ready" || current.state === "stale"
  readonly property string barIcon: UsageLogic.providerIcon(barProvider)
  readonly property string barText: live ? UsageLogic.barLabel(current.snapshot, nowMs) : "--"
  readonly property color barColor: !live ? theme.mutedForeground
    : UsageLogic.status(primary, nowMs) === "critical" ? theme.destructive
    : UsageLogic.status(primary, nowMs) === "ahead" ? theme.warning : theme.primary
  readonly property real barProgress: primary ? primary.percent / 100 : 0
  readonly property real barOpacity: current.state === "stale" ? 0.6 : 1
  readonly property string barDescription: primary
    ? UsageLogic.providerName(barProvider) + " · " + UsageLogic.describeWindow(primary, nowMs, "Usage")
    : UsageLogic.providerName(barProvider) + " · " + current.state
  readonly property var tooltipRows: UsageLogic.tooltipRows(UsageLogic.providerName(barProvider), current.plan, currentSnapshot, nowMs)
  readonly property int panelWidth: 464
  property Component panelComponent: UsagePanel {
    service: root
    theme: root.theme
  }

  readonly property int widgetWidth: 320
  readonly property var widgetData: UsageLogic.widgetModel({
    providers: root.providers,
    enabledIds: root.enabledProviders,
    current: root.barProvider
  }, root.nowMs)
  readonly property int widgetRows: root.widgetData.text !== "" ? 1 : Math.min(3, Math.max(1, root.widgetData.rows.length))
  // WidgetCard draws no title row, only 16 px padding: 32 + tabs 36 + (40 + gap 8) per row.
  readonly property int widgetHeight: 68 + 48 * root.widgetRows
  readonly property bool widgetInteractive: true
  property Component widgetComponent: UsageWidget {
    service: root
    theme: root.theme
  }

  function cycle(step: int): void {
    selectProvider(UsageLogic.nextProvider(enabledProviders, barProvider, step));
  }

  FileView {
    id: aiUsageSettingsFile
    path: root.configDir + "/ai-usage.json"
    blockAllReads: true
    printErrors: false
    watchChanges: true
    onSaved: console.log("noir-shell: ai-usage settings saved")
  }

  FileView {
    id: legacySettingsFile
    path: root.configDir + "/config.json"
    blockAllReads: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
  }

  function openSettings(): void {
    settingsRequested();
  }

  function migrateLegacySettings(): void {
    aiUsageSettingsFile.reload();
    if (aiUsageSettingsFile.text() !== "") {
      return;
    }
    legacySettingsFile.reload();
    const values = Settings.legacyValues(legacySettingsFile.text());
    const keys = ["show_codex", "show_agy", "show_muse", "bar_provider", "poll_minutes", "claude_user_agent"];
    const migrated = {};
    for (const key of keys) {
      if (Object.prototype.hasOwnProperty.call(values, key)) {
        migrated[key] = values[key];
      }
    }
    if (Object.keys(migrated).length === 0) {
      return;
    }
    aiUsageSettingsFile.setText(JSON.stringify(migrated, null, 2));
    console.log("ai-usage: migrated legacy settings");
  }

  Component.onCompleted: {
    migrateLegacySettings();
    start();
  }

  component Provider: QtObject {
    id: entry

    required property string providerId
    property bool enabled: true
    property string state: "loading"
    property var snapshot: null
    readonly property string plan: snapshot ? snapshot.plan : ""
    readonly property double fetchedAtMs: snapshot ? snapshot.fetchedAt : 0
    property bool busy: false
    property string outcome: ""
    property double nextAllowedMs: 0
    property double lastAttemptMs: 0
    property bool cacheWriteWarned: false
    readonly property FileView cache: FileView {
      path: Quickshell.cachePath("ai-usage-" + providerId + ".json")
      blockAllReads: true
      blockWrites: true
      watchChanges: true
      printErrors: false
      onFileChanged: if (root.started && !entry.busy) root.restore(entry, Date.now())
      onSaveFailed: {
        if (!cacheWriteWarned) {
          cacheWriteWarned = true;
          console.warn("noir-shell: could not save " + providerId + " usage cache");
        }
      }
    }
  }

  property Provider claude: Provider {
    providerId: "claude"
  }
  property Provider codex: Provider {
    providerId: "codex"
    enabled: root.hostSettings.showCodex
  }

  property Provider agy: Provider {
    providerId: "agy"
    enabled: root.hostSettings.showAgy
  }
  property Provider muse: Provider {
    providerId: "muse"
    enabled: root.hostSettings.showMuse
  }

  readonly property var providers: ({ claude: claude, codex: codex, agy: agy, muse: muse })
  readonly property var enabledProviders: Object.keys(providers).filter(id => providers[id].enabled)
  property string barProvider: "claude"
  readonly property string state: claude.state
  readonly property var snapshot: claude.snapshot
  readonly property string plan: claude.plan
  readonly property double fetchedAtMs: claude.fetchedAtMs
  readonly property bool busy: Object.values(providers).some(provider => provider.enabled && provider.busy)
  property double nowMs: Date.now()
  property bool started: false
  property bool checkingCache: false
  property bool forceRefreshPending: false
  readonly property int pollIntervalMs: root.hostSettings.pollMinutes * 60000
  readonly property bool canRefresh: started && !checkingCache
    && Object.values(providers).some(provider => isDue(provider, nowMs))
  readonly property bool canManualRefresh: started && !checkingCache
    && Object.values(providers).some(provider => provider.enabled && !provider.busy && nowMs >= provider.nextAllowedMs)

  function start(): void {
    if (started) {
      return;
    }
    const configured = root.hostSettings.barProvider;
    barProvider = enabledProviders.includes(configured) ? configured : "claude";
    started = true;
    console.log("noir-shell: ai-usage bar " + barProvider);
    nowTimer.start();
    for (const provider of Object.values(providers)) {
      restore(provider, nowMs);
    }
    refresh();
  }

  onBarProviderChanged: {
    if (started) {
      console.log("noir-shell: ai-usage bar " + barProvider);
    }
  }

  onEnabledProvidersChanged: {
    if (started && !enabledProviders.includes(barProvider)) {
      barProvider = "claude";
    }
  }

  function selectProvider(id: string): void {
    if (enabledProviders.includes(id)) {
      barProvider = id;
    }
  }

  function isDue(provider: Provider, now: real): bool {
    return provider.enabled && !provider.busy
      && Cache.due(provider.lastAttemptMs, provider.nextAllowedMs, now, pollIntervalMs);
  }

  function restore(provider: Provider, now: real): void {
    if (provider.busy) {
      return;
    }
    provider.cache.reload();
    const saved = Cache.decode(provider.cache.text(), provider.providerId, now);
    if (!saved || saved.lastAttemptMs < provider.lastAttemptMs) {
      return;
    }
    provider.lastAttemptMs = saved.lastAttemptMs;
    provider.nextAllowedMs = saved.nextAllowedMs;
    provider.snapshot = saved.snapshot;
    provider.outcome = saved.outcome || (saved.snapshot ? "ok" : "offline");
    provider.state = stateFor(provider, provider.outcome).state;
  }

  function save(provider: Provider): void {
    provider.cache.setText(JSON.stringify({
      version: 1,
      lastAttemptMs: provider.lastAttemptMs,
      nextAllowedMs: provider.nextAllowedMs,
      outcome: provider.outcome,
      snapshot: provider.snapshot
    }));
  }

  function refresh(force = false): void {
    nowMs = Date.now();
    if (force ? !canManualRefresh : !canRefresh) {
      return;
    }
    forceRefreshPending = force;
    checkingCache = true;
    const lock = cacheLock.createObject(root);
    lock.running = true;
  }

  function pollDueProviders(): void {
    const now = Date.now();
    const forced = forceRefreshPending;
    forceRefreshPending = false;
    for (const provider of Object.values(providers)) {
      restore(provider, now);
      const shouldPoll = forced
        ? provider.enabled && !provider.busy && now >= provider.nextAllowedMs
        : isDue(provider, now);
      if (!shouldPoll) {
        continue;
      }

      // Reserve the next interval before a request starts, even if the shell exits mid-fetch.
      provider.lastAttemptMs = now;
      save(provider);
      if (provider === claude) {
        fetchClaude(now);
      } else if (provider === codex) {
        fetchCodex();
      } else {
        fetchCli(provider);
      }
    }
  }

  function fetchClaude(now: real): void {
    claudeCredentials.reload();
    const token = UsageLogic.claudeToken(UsageLogic.decodeJson(claudeCredentials.text()), now);
    if (!token.ok) {
      applyOutcome(claude, token.error === "claude-expired" ? "expired" : "login", null);
      return;
    }
    const planName = token.plan;
    runFetch(claude, "https://api.anthropic.com/api/oauth/usage",
      UsageLogic.buildCurlConfig(token.token, root.hostSettings.claudeUserAgent),
      (data, now) => UsageLogic.parseClaudeUsage(data, planName, now));
  }

  function fetchCodex(): void {
    codexCredentials.reload();
    const token = UsageLogic.codexToken(UsageLogic.decodeJson(codexCredentials.text()));
    if (!token.ok) {
      applyOutcome(codex, "login", null);
      return;
    }
    runFetch(codex, "https://chatgpt.com/backend-api/wham/usage",
      UsageLogic.buildCodexConfig(token.token, token.accountId),
      UsageLogic.parseCodexUsage);
  }

  function runFetch(provider: Provider, url: string, config: var, parser: var): void {
    if (config === null) {
      applyOutcome(provider, "login", null);
      return;
    }
    const child = fetcher.createObject(root, { url: url, configText: config, parseUsage: parser });
    child.completed.connect((outcome, result, retryAfter) => {
      provider.busy = false;
      provider.nextAllowedMs = outcome === "rate-limited"
        ? UsageLogic.rateLimitRetryAt(retryAfter, Date.now(), pollIntervalMs)
        : 0;
      applyOutcome(provider, outcome, result);
    });
    provider.busy = true;
    child.running = true;
  }

  function fetchCli(provider: Provider): void {
    const args = provider === agy ? ["agy", "-p", "/quota", "--output-format", "json"] : ["muse", "usage", "--json"];
    const child = cliFetcher.createObject(root, { source: provider, command: args });
    provider.busy = true;
    child.running = true;
  }

  function finishCli(provider: Provider, outcome: string, snapshot: var): void {
    provider.busy = false;
    if (provider === agy) {
      provider.nextAllowedMs = outcome === "ok" ? 0 : Date.now() + 300000;
    }
    applyOutcome(provider, outcome, snapshot);
  }

  function stateFor(provider: Provider, outcome: string): var {
    if (outcome === "not-installed") {
      return { state: "not-installed", keepSnapshot: false };
    }
    return UsageLogic.nextState(provider.state, {
      kind: outcome === "timeout" ? "offline" : outcome, hasSnapshot: provider.snapshot !== null
    });
  }

  function applyOutcome(provider: Provider, outcome: string, result: var): void {
    const id = provider.providerId;
    const next = stateFor(provider, outcome);
    nowMs = Date.now();
    provider.outcome = outcome;
    if (outcome === "ok") {
      provider.snapshot = result;
    } else if (!next.keepSnapshot) {
      provider.snapshot = null;
    }
    provider.state = next.state;
    save(provider);
    const prefix = "noir-shell: ai-usage " + id + " ";
    if (outcome === "ok") {
      const percent = Math.round(UsageLogic.primaryWindow(result).percent);
      console.log(prefix + (id === "claude" ? "ok session=" : "ok primary=") + percent);
    } else if (outcome === "rate-limited") {
      console.log(prefix + "rate-limited");
    } else if (outcome === "parse" && (provider === agy || provider === muse)) {
      console.log(prefix + "parse-error");
    } else {
      console.log(prefix + (outcome === "timeout" ? "timeout" : provider.state));
    }
  }

  FileView {
    id: claudeCredentials

    path: Quickshell.env("HOME") + "/.claude/.credentials.json"
    blockAllReads: true
    printErrors: false
  }

  FileView {
    id: codexCredentials

    path: root.codex.enabled ? Quickshell.env("HOME") + "/.codex/auth.json" : ""
    blockAllReads: true
    printErrors: false
  }

  Timer {
    id: nowTimer

    interval: 30000
    repeat: true
    onTriggered: root.refresh()
  }

  Component {
    id: cacheLock

    Process {
      id: lock

      property bool didStart: false
      // cat echoes our line only after flock has acquired the lock.
      command: ["flock", "-n", "-F", "-E", "75", Quickshell.cachePath("ai-usage.lock"), "cat"]
      stdinEnabled: true

      stdout: SplitParser {
        onRead: line => {
          if (line === "locked") {
            try {
              root.pollDueProviders();
            } finally {
              lock.stdinEnabled = false;
            }
          }
        }
      }

      onStarted: {
        didStart = true;
        write("locked\n");
      }

      onRunningChanged: {
        if (!running && !didStart) {
          console.warn("noir-shell: could not start the AI usage cache lock");
          root.checkingCache = false;
          destroy();
        }
      }

      onExited: code => {
        if (code !== 0 && code !== 75) {
          console.warn("noir-shell: could not lock the AI usage cache");
        }
        root.checkingCache = false;
        destroy();
      }
    }
  }

  Component {
    id: fetcher

    UsageFetcher {}
  }
  Component {
    id: cliFetcher

    Process {
      id: child

      required property Provider source
      property bool didStart: false
      property bool timedOut: false

      stdout: StdioCollector {
        id: cliOutput
      }

      property Timer deadline: Timer {

        interval: 30000
        onTriggered: {
          child.timedOut = true;
          child.signal(9);
        }
      }

      onStarted: {
        didStart = true;
        deadline.start();
      }

      // A failed exec emits runningChanged(false), but neither started nor exited.
      onRunningChanged: {
        if (!running && !didStart) {
          root.finishCli(source, "not-installed", null);
          destroy();
        }
      }

      onExited: exitCode => {
        deadline.stop();
        if (timedOut) {
          root.finishCli(source, "timeout", null);
        } else {
          const result = UsageLogic.cliOutcome(source.providerId, exitCode, cliOutput.text, Date.now());
          root.finishCli(source, result.kind, result.snapshot);
        }
        destroy();
      }
    }
  }

}
