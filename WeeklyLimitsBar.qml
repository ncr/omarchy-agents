import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The agents widget's bar button as each chosen provider's weekly limit.
// The provider's mark is the fuel gauge: its lit part falls as the week's
// allowance is used, the rest stays faint. Seven dots under it are the days
// left until the limit resets. The last 5% is the reserve: the mark turns
// the urgent colour, shows that 5% as a full gauge falling again, and a small
// percentage sits at its top right. No other numbers on the bar; the tooltip
// and the panel have them. While the panel is open the dots take the accent
// colour, standing in for the bar's open-panel mark.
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

  // The share of the allowance shown as the reserve.
  readonly property real reserveShare: 0.05
  readonly property color dotColor: panelOpen ? Commons.Color.accent : foreground

  text: ""
  labelVisible: false
  hasVisualContent: true
  fixedWidth: bar && bar.vertical ? -1 : Math.round(content.implicitWidth + Style.spaceReal(horizontalMargin) * 2)
  tooltipText: content.tooltipLines.join("\n")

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

  // The share of the allowance left, 0 to 1, or -1 when it is not known.
  function remaining(entry) {
    if (!entry || entry.percent === null || entry.percent === undefined) return -1
    var used = Number(entry.percent)
    if (!isFinite(used) || used < 0) return -1
    // A window whose reset has passed is full until the collector catches up.
    var reset = new Date(String(entry.resetsAt || "")).getTime()
    if (isFinite(reset) && reset <= nowMs) used = 0
    return 1 - Math.max(0, Math.min(1, used))
  }

  function tooltipLine(name, entry) {
    var left = remaining(entry)
    if (left < 0) return Commons.I18n.t("agents.weeklyBarUnknown", "%1: weekly limit not known yet").arg(name)
    var line = Commons.I18n.t("agents.weeklyBarLeft", "%1: %2% of the weekly limit left").arg(name).arg(Math.round(left * 100))
    var days = daysLeft(entry)
    return days < 0 ? line : line + ", " + Commons.I18n.t("agents.weeklyBarResets", "resets in %1 d").arg(days)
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

    readonly property var tooltipLines: {
      var out = []
      for (var i = 0; i < root.providerIds.length; i++) {
        var id = root.providerIds[i]
        var record = root.records ? root.records[id] : null
        out.push(root.tooltipLine(record && record.name ? String(record.name) : id, root.entryFor(id)))
      }
      return out
    }

    Repeater {
      model: root.providerIds

      Item {
        id: item
        required property string modelData

        readonly property var entry: root.entryFor(modelData)
        readonly property real share: root.remaining(entry)
        readonly property bool reserve: share >= 0 && share <= root.reserveShare
        // How full the mark is, 0 to 1: the whole allowance, or the reserve
        // magnified to the whole mark.
        readonly property real level: share < 0 ? 0 : (reserve ? share / root.reserveShare : share)
        readonly property color markColor: reserve ? root.activeColor : root.foreground
        readonly property int daysLeft: root.daysLeft(entry)
        readonly property real markSize: Math.round(root.fontSize * 1.1)

        // The mark is centred over the dots; the reserve percentage hangs off
        // its top right and counts in the width, so the next item makes room
        // for it instead of being written over.
        readonly property real centre: Math.max(days.implicitWidth, markSize) / 2
        readonly property real markRight: centre + markSize / 2
        implicitWidth: Math.max(centre * 2, reserveLabel.visible ? markRight + 1 + reserveLabel.implicitWidth : 0)
        implicitHeight: metrics.height

        FontMetrics {
          id: metrics
          font.family: root.fontFamily
          font.pixelSize: root.fontSize
        }

        // The marks are drawn in one colour and recoloured, as the tray does
        // with symbolic icons, so they follow the theme.
        Image {
          id: mark
          width: item.markSize
          height: item.markSize
          x: Math.round(item.centre - width / 2)
          // Where the bar's digits would be centred, so the mark sits on the
          // line every other bar item's text does.
          y: Math.round(metrics.ascent - metrics.capHeight / 2 - height / 2)
          source: root.markUrl(item.modelData)
          sourceSize.width: Math.round(width * Screen.devicePixelRatio)
          sourceSize.height: Math.round(height * Screen.devicePixelRatio)
          fillMode: Image.PreserveAspectFit
          visible: false
          layer.enabled: true
        }

        // The empty part of the gauge.
        MultiEffect {
          anchors.fill: mark
          source: mark
          colorization: 1.0
          colorizationColor: item.markColor
          opacity: 0.26
        }

        // The fuel left: the mark again, cut off above the level.
        Item {
          x: mark.x
          y: mark.y + mark.height - height
          width: mark.width
          height: Math.round(mark.height * item.level)
          clip: true

          Behavior on height {
            NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic }
          }

          MultiEffect {
            x: 0
            y: parent.height - mark.height
            width: mark.width
            height: mark.height
            source: mark
            colorization: 1.0
            colorizationColor: item.markColor
          }
        }

        Text {
          id: reserveLabel
          visible: item.reserve
          x: Math.round(item.markRight + 1)
          y: mark.y - Math.round(height * 0.3)
          textFormat: Text.PlainText
          text: Math.round(item.share * 100) + "%"
          color: root.activeColor
          font.family: root.fontFamily
          font.pixelSize: Math.round(root.fontSize * 0.55)
          font.weight: Font.DemiBold
          renderType: Text.NativeRendering
        }

        // The days hang below the line box, so the mark sits where every
        // other bar item's text does.
        Row {
          id: days
          visible: item.daysLeft >= 0
          x: Math.round(item.centre - implicitWidth / 2)
          y: metrics.height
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
