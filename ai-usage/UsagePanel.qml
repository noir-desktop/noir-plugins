pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/usage.js" as UsageLogic
import "noir-ui/qml" as NoirUi

ColumnLayout {
  id: root
  required property var service
  required property var theme
  property bool panelOpen: false
  readonly property var provider: service.current
  readonly property var snapshot: service.currentSnapshot
  readonly property var cards: {
    if (!snapshot) return [];
    const result = [];
    for (const group of UsageLogic.groupWindows(snapshot)) {
      for (let i = 0; i < group.cards.length; i++) {
        result.push({ heading: i === 0 ? group.heading : "", window: group.cards[i] });
      }
    }
    return result;
  }
  readonly property var extra: snapshot ? snapshot.extra : null
  spacing: 12

  function statusMessage(): string {
    if (!UsageLogic.USAGE_STATES.includes(provider.state)) {
      return "";
    }
    const name = UsageLogic.providerName(service.barProvider);
    switch (provider.state) {
    case "loading": return qsTr("Reading usage…");
    case "signed-out": return qsTr("%1 is not signed in. Open the CLI and sign in.").arg(name);
    case "expired": return qsTr("%1 session expired. Open the CLI to renew it.").arg(name);
    case "not-installed": return qsTr("%1 is not installed.").arg(name);
    case "no-usage": return qsTr("%1 did not report subscription usage.").arg(name);
    case "stale": return qsTr("Showing cached usage from %1.").arg(UsageLogic.formatUpdated(service.nowMs - provider.fetchedAtMs));
    case "error": return provider.outcome === "rate-limited" ? qsTr("Too many usage requests. Retrying automatically.") : qsTr("Usage service unavailable.");
    default: return "";
    }
  }

  component ActionButton: Controls.AbstractButton {
    id: button
    property string iconName: ""
    implicitHeight: 30
    implicitWidth: label.implicitWidth + 24 + (iconName ? 22 : 0)
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.Button
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    HoverHandler { cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    contentItem: Item {
      implicitWidth: label.implicitWidth + (button.iconName ? 22 : 0)

      Row {
        anchors.centerIn: parent
        spacing: 6

        NoirUi.Icon {
          visible: button.iconName !== ""
          name: button.iconName
          tint: root.theme.mutedForeground
        }

        Text {
          id: label
          text: button.text
          color: button.enabled ? root.theme.foreground : root.theme.mutedForeground
          font.family: "Inter"
          font.pixelSize: 12
          verticalAlignment: Text.AlignVCenter
        }
      }
    }
    background: Rectangle {
      radius: 6
      color: button.hovered ? root.theme.border : root.theme.elevated
      border.width: button.visualFocus ? 2 : 1
      border.color: button.visualFocus ? root.theme.primary : root.theme.border
    }
  }

  ProviderTabs {
    Layout.fillWidth: true
    theme: root.theme
    providers: root.service.enabledProviders
    current: root.service.barProvider
    onPicked: id => root.service.selectProvider(id)
  }

  RowLayout {
    Layout.fillWidth: true
    NoirUi.Icon {
      Layout.preferredWidth: 16
      Layout.preferredHeight: 16
      name: UsageLogic.providerIcon(root.service.barProvider)
      tint: root.theme.primary
    }
    Text {
      Layout.fillWidth: true
      text: UsageLogic.providerName(root.service.barProvider) + (root.provider.plan ? " · " + root.provider.plan : "")
      textFormat: Text.PlainText
      color: root.theme.foreground
      font.family: "Inter"
      font.pixelSize: 14
      font.weight: Font.DemiBold
      elide: Text.ElideRight
    }
    ActionButton {
      text: qsTr("Refresh")
      iconName: "refresh-cw"
      enabled: root.service.canManualRefresh && !root.service.busy
      onClicked: root.service.refresh(true)
    }
    ActionButton {
      text: qsTr("Settings")
      iconName: "settings"
      onClicked: root.service.openSettings()
    }
  }

  Text {
    Layout.fillWidth: true
    visible: text !== ""
    text: root.statusMessage()
    textFormat: Text.PlainText
    color: root.theme.mutedForeground
    wrapMode: Text.WordWrap
    font.family: "Inter"
    font.pixelSize: 13
  }

  Repeater {
    model: root.cards
    ColumnLayout {
      required property var modelData
      readonly property var window: modelData.window
      Layout.fillWidth: true
      spacing: 8
      Text {
        visible: text !== ""
        Layout.fillWidth: true
        text: modelData.heading
        textFormat: Text.PlainText
        color: root.theme.mutedForeground
        font.family: "Inter"
        font.pixelSize: 13
        Accessible.role: Accessible.Heading
      }
      UsageCard {
        theme: root.theme
        cardTitle: UsageLogic.cardTitle(window, root.service.barProvider)
        percent: window.percent
        status: UsageLogic.status(window, root.service.nowMs)
        elapsed: UsageLogic.pace(window, root.service.nowMs).elapsed ?? -1
        caption: UsageLogic.paceCaption(window, root.service.nowMs)
        Accessible.name: UsageLogic.describeWindow(window, root.service.nowMs, cardTitle)
      }
    }
  }

  UsageCard {
    visible: !!root.extra
    theme: root.theme
    cardTitle: qsTr("Extra usage")
    percent: root.extra ? root.extra.percent : 0
    status: percent >= 90 ? "critical" : "ok"
    showMarker: false
    captionMono: true
    caption: root.extra ? UsageLogic.formatMoney(root.extra.used, root.extra.limit, root.extra.currency) : ""
  }

  Text {
    Layout.alignment: Qt.AlignHCenter
    visible: !!root.snapshot
    color: root.theme.mutedForeground
    font.family: "Inter"
    font.pixelSize: 12
    text: qsTr("Updated %1").arg(UsageLogic.formatUpdated(root.service.nowMs - root.provider.fetchedAtMs))
  }
}
