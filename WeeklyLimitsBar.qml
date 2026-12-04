import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The agents widget's bar button as each chosen provider's weekly limit:
// its mark, the share of the week's allowance used, and seven dots under it,
// one per day of the week, lit for the days left until the limit resets.
// While the panel is open the dots take the accent colour, standing in for
// the bar's open-panel mark.
//
// It knows nothing of where records come from: `records` maps an agent id to
// its usage record (the JSON omarchy-agent-usage-update writes), and
// `overrides` maps an id to a weekly entry that stands in for a record's own.
WidgetButton {
  id: root

  property var providerIds: []
  property var records: ({})
  property var overrides: ({})
  property bool panelOpen: false
  property var markUrl: function(id) { return Qt.resolvedUrl("assets/" + id + ".svg") }

  // Countdowns read this instead of Date.now(); whole days need no finer tick.
  property double nowMs: Date.now()

  readonly property color dotColor: panelOpen ? Commons.Color.accent : foreground

  text: ""
  labelVisible: false
  hasVisualContent: true
  fixedWidth: bar && bar.vertical ? -1 : Math.round(content.implicitWidth + Style.spaceReal(horizontalMargin) * 2)
  tooltipText: Commons.I18n.t("agents.weeklyBarTooltip", "Weekly limits: %1\nDots: days until each limit resets")
    .arg(content.names.join(", "))

  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.nowMs = Date.now()
  }

  // The overall weekly window of a record: the plain "Weekly (7-day)" one,
  // never a model's own allowance (titled "Fable Weekly" and the like).
  function weeklyEntry(record) {
    var entries = record && Array.isArray(record.limits) ? record.limits : []
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      var label = String(entry.label || "").toLowerCase()
      var title = String(entry.title || "").trim().toLowerCase()
      var weekly = label.indexOf("week") >= 0 || label.indexOf("7-day") >= 0 || label.indexOf("7d") >= 0
      if (weekly && (title === "" || title === "weekly")) return entry
    }
    return null
  }

  function entryFor(id) {
    return overrides && overrides[id] ? overrides[id] : weeklyEntry(records ? records[id] : null)
  }

  function hasReset(entry) {
    return !!entry && isFinite(new Date(String(entry.resetsAt || "")).getTime())
  }

  function percentText(entry) {
    if (!entry || entry.percent === null || entry.percent === undefined) return "—"
    var value = Number(entry.percent)
    if (!isFinite(value) || value < 0) return "—"
    // A window whose reset has passed is empty until the collector catches up.
    var reset = new Date(String(entry.resetsAt || "")).getTime()
    if (isFinite(reset) && reset <= nowMs) value = 0
    return Math.round(Math.max(0, Math.min(1, value)) * 100) + "%"
  }

  // Days until the reset, rounded up (2d 17h counts as 3), or -1 without one.
  function daysLeft(entry) {
    if (!hasReset(entry)) return -1
    var ms = new Date(String(entry.resetsAt)).getTime() - nowMs
    return Math.max(0, Math.min(7, Math.ceil(ms / 86400000)))
  }

  Row {
    id: content
    anchors.centerIn: parent
    spacing: Style.space(12)
    scale: root.pressScale

    readonly property var names: {
      var out = []
      for (var i = 0; i < root.providerIds.length; i++) {
        var id = root.providerIds[i]
        var record = root.records ? root.records[id] : null
        out.push(record && record.name ? String(record.name) : id)
      }
      return out
    }

    Repeater {
      model: root.providerIds

      Item {
        id: item
        required property string modelData

        readonly property var entry: root.entryFor(modelData)
        readonly property int daysLeft: root.daysLeft(entry)
        readonly property real markSize: Math.round(root.fontSize * 1.1)

        implicitWidth: markSize + Style.space(5) + label.implicitWidth
        implicitHeight: label.implicitHeight

        // The marks are drawn in one colour and recoloured to the bar's text
        // colour, as the tray does with symbolic icons, so they follow the
        // theme.
        Image {
          id: mark
          width: item.markSize
          height: item.markSize
          // Centred on the digits, not the line box with its descender room.
          y: Math.round(label.baselineOffset - metrics.capHeight / 2 - height / 2)
          source: root.markUrl(item.modelData)
          sourceSize.width: Math.round(width * Screen.devicePixelRatio)
          sourceSize.height: Math.round(height * Screen.devicePixelRatio)
          fillMode: Image.PreserveAspectFit
          visible: false
          layer.enabled: true
        }

        MultiEffect {
          anchors.fill: mark
          source: mark
          colorization: 1.0
          colorizationColor: root.foreground
        }

        FontMetrics {
          id: metrics
          font: label.font
        }

        Text {
          id: label
          x: item.markSize + Style.space(5)
          textFormat: Text.PlainText
          text: root.percentText(item.entry)
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: root.fontSize
          renderType: Text.NativeRendering
        }

        // They hang below the text's line box, so the label sits where every
        // other bar item's does.
        Row {
          visible: item.daysLeft >= 0
          anchors.horizontalCenter: parent.horizontalCenter
          y: label.implicitHeight
          spacing: 3

          Repeater {
            model: 7

            Rectangle {
              required property int index
              width: 3
              height: 3
              radius: 1.5
              color: index < item.daysLeft ? root.dotColor : Qt.rgba(root.dotColor.r, root.dotColor.g, root.dotColor.b, 0.25)

              Behavior on color {
                ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
              }
            }
          }
        }
      }
    }
  }
}
