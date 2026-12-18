import QtQuick
import Quickshell.Io
import "lib/usage.js" as UsageLogic

Process {
  id: root

  required property string url
  required property string configText
  required property var parseUsage
  property bool didStart: false
  property bool finished: false

  signal completed(string outcome, var snapshot, string retryAfter)

  command: ["curl", "-q", "-sS", "--max-time", "15", "--proto", "=https",
    "--config", "-", "-w", "\n%{http_code} %header{retry-after}", url]
  stdinEnabled: true
  stdout: StdioCollector {
    id: output
  }

  function complete(outcome: string, snapshot: var, retryAfter: string): void {
    if (finished) {
      return;
    }
    finished = true;
    completed(outcome, snapshot, retryAfter);
    destroy();
  }

  // Closing stdin after write delivers EOF to curl's config reader.
  onStarted: {
    didStart = true;
    write(configText);
    configText = "";
    stdinEnabled = false;
  }

  // Quickshell 0.3.2 emits runningChanged(false), without exited, on start failure.
  onRunningChanged: {
    if (!running && !didStart) {
      complete("offline", null, "");
    }
  }

  onExited: exitCode => {
    if (exitCode !== 0) {
      complete("offline", null, "");
      return;
    }
    const response = UsageLogic.splitResponse(output.text);
    switch (response.status) {
    case 200: {
      const parsed = parseUsage(UsageLogic.decodeJson(response.body), Date.now());
      complete(parsed.ok ? "ok" : "parse", parsed.ok ? parsed.snapshot : null, "");
      break;
    }
    case 401:
    case 403:
      complete("denied", null, "");
      break;
    case 429:
      complete("rate-limited", null, response.retryAfter);
      break;
    default:
      complete("offline", null, "");
    }
  }
}
