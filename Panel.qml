import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "stock" as Stock

// ncr.agents: Omarchy's own agents panel, with a different bar button.
//
// `stock` links to the agents plugin Omarchy ships, so the panel, its
// collectors and its marks are always the installed version's (4.5 or the
// next one); this file only swaps the bar icon for each chosen provider's
// weekly limit, "mark NN%", with seven dots under it for the days left until
// that limit resets. It reads the same usage records the panel does
// (~/.local/state/omarchy/agents/usage/<id>.json), whose shape both versions
// share, and touches nothing else of the panel.
Stock.Panel {
  id: root

  // Settings edits go to this widget's own entry in shell.json. The IPC
  // target stays omarchy.agents, so the sign-in commands still reach the
  // panel while the stock widget is off.
  moduleName: "ncr.agents"

  implicitWidth: weeklyButton.implicitWidth
  implicitHeight: weeklyButton.implicitHeight

  readonly property var barProviderIds: {
    var chosen = setting("barProviders", null)
    return Array.isArray(chosen) && chosen.length > 0 ? chosen : ["claude", "codex", "agy"]
  }
  readonly property string usageDir: (Quickshell.env("XDG_STATE_HOME")
    || Quickshell.env("HOME") + "/.local/state") + "/omarchy/agents/usage"

  property double barNowMs: Date.now()

  // While the panel is open the dots take the accent colour instead of the
  // bar's own open-panel underline, which would sit right under them. The bar
  // draws that mark under whatever openPanelIndicatorItem names, so it is
  // pointed at an empty item far off screen.
  readonly property color dotColor: opened ? Commons.Color.accent : weeklyButton.foreground
  readonly property Item openPanelIndicatorItem: offscreenMark

  Item {
    id: offscreenMark
    x: -100000
    y: -100000
    width: 0
    height: 0
  }

  // The bar dots count whole days, so a slow tick is enough.
  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.barNowMs = Date.now()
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

  function hasReset(entry) {
    return !!entry && isFinite(new Date(String(entry.resetsAt || "")).getTime())
  }

  function percentText(entry) {
    if (!entry || entry.percent === null || entry.percent === undefined) return "—"
    var value = Number(entry.percent)
    if (!isFinite(value) || value < 0) return "—"
    // A window whose reset has passed is empty until the collector catches up.
    var reset = new Date(String(entry.resetsAt || "")).getTime()
    if (isFinite(reset) && reset <= barNowMs) value = 0
    return Math.round(Math.max(0, Math.min(1, value)) * 100) + "%"
  }

  // Days until the reset, rounded up (2d 17h counts as 3), or -1 without one.
  function daysLeft(entry) {
    if (!hasReset(entry)) return -1
    var ms = new Date(String(entry.resetsAt)).getTime() - barNowMs
    return Math.max(0, Math.min(7, Math.ceil(ms / 86400000)))
  }

  function markFor(id) {
    return id === "claude" ? Qt.resolvedUrl("marks/claude.svg") : Qt.resolvedUrl("stock/assets/" + id + ".svg")
  }

  // ------------------------------------------------ Antigravity's own answer
  //
  // Omarchy 4.5's Antigravity collector misses the weekly quota (it reads 0%
  // with no reset). Where the record has no weekly reset time, the bar asks
  // the agy CLI itself, as the next Omarchy's collector does; where the
  // record has one, this never runs.

  property var agyWeekly: null
  property bool agyNeeded: false

  function probeAgy() {
    if (agyNeeded && !agyProcess.running) agyProcess.running = true
  }

  Process {
    id: agyProcess
    command: ["sh", "-c", "command -v agy >/dev/null && exec agy -p /usage --output-format json --log-file /dev/null"]
    stdout: StdioCollector {
      onStreamFinished: root.agyWeekly = root.parseAgyUsage(text) || root.agyWeekly
    }
  }

  Timer {
    interval: 600000
    running: root.agyNeeded
    repeat: true
    triggeredOnStart: true
    onTriggered: root.probeAgy()
  }

  function parseAgyUsage(text) {
    var payload
    try { payload = JSON.parse(text) } catch (e) { return null }
    var data = payload && payload.command && payload.command.data
    var groups = data && Array.isArray(data.groups) ? data.groups : []
    for (var i = 0; i < groups.length; i++) {
      if (String(groups[i].name || groups[i].displayName || "").toLowerCase().indexOf("gemini") < 0) continue
      var buckets = Array.isArray(groups[i].buckets) ? groups[i].buckets : []
      for (var j = 0; j < buckets.length; j++) {
        var b = buckets[j]
        var remaining = Number(b.remaining_fraction !== undefined ? b.remaining_fraction : b.remainingFraction)
        if (String(b.window || "").toLowerCase() !== "weekly" || !isFinite(remaining)) continue
        var reset = String(b.reset_time || b.resetTime || "")
        // Go's zero time and the epoch mean no reset is pending.
        if (!(new Date(reset).getTime() > 0)) reset = ""
        return { label: "Weekly (7-day)", percent: 1 - remaining, resetsAt: reset }
      }
    }
    return null
  }

  // --------------------------------------------------------------- the bar

  // The stock icon stays in place, unseen and untouchable, so the panel keeps
  // opening from it as it does in every version.
  Component.onCompleted: {
    for (var i = 0; i < children.length; i++) {
      var child = children[i]
      if (child !== weeklyButton && child.iconComponent !== undefined) {
        child.opacity = 0
        child.enabled = false
      }
    }
  }

  WidgetButton {
    id: weeklyButton
    anchors.fill: parent
    z: 1
    bar: root.bar
    text: ""
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.bar && root.bar.vertical
      ? -1
      : Math.round(barContent.implicitWidth + Style.spaceReal(horizontalMargin) * 2)
    tooltipText: "Weekly limits: " + barContent.names.join(", ") + "\nDots: days until the limit resets"

    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.launchAgent()
      else if (buttonCode === Qt.MiddleButton) { root.refreshNow(); root.probeAgy() }
      else root.toggle()
    }

    Row {
      id: barContent
      anchors.centerIn: parent
      spacing: Style.space(12)
      scale: weeklyButton.pressScale

      property var names: []
      function updateNames() {
        var out = []
        for (var i = 0; i < repeater.count; i++) {
          var item = repeater.itemAt(i)
          if (item) out.push(item.name)
        }
        names = out
      }

      Repeater {
        id: repeater
        model: root.barProviderIds
        onItemAdded: barContent.updateNames()
        onItemRemoved: barContent.updateNames()

        Item {
          id: barItem
          required property string modelData

          property var record: null
          readonly property string name: record && record.name ? String(record.name) : modelData
          readonly property var recorded: root.weeklyEntry(record)
          readonly property bool needsAgy: modelData === "agy" && !root.hasReset(recorded)
          readonly property var entry: needsAgy && root.agyWeekly ? root.agyWeekly : recorded
          readonly property int daysLeft: root.daysLeft(entry)
          readonly property real markSize: Math.round(weeklyButton.fontSize * 1.1)

          onNameChanged: barContent.updateNames()
          onNeedsAgyChanged: root.agyNeeded = needsAgy
          Component.onCompleted: if (needsAgy) root.agyNeeded = true
          Component.onDestruction: if (modelData === "agy") root.agyNeeded = false

          implicitWidth: markSize + Style.space(5) + barLabel.implicitWidth
          implicitHeight: barLabel.implicitHeight

          FileView {
            path: root.usageDir + "/" + barItem.modelData + ".json"
            watchChanges: true
            onFileChanged: reload()
            onLoaded: {
              try { barItem.record = JSON.parse(text()) } catch (e) {}
            }
          }

          // The marks ship white; the effect recolors them to the bar text
          // colour, as the tray does with symbolic icons, so they follow the
          // theme.
          Image {
            id: barMark
            width: barItem.markSize
            height: barItem.markSize
            // Centred on the digits, not the line box with its descender room.
            y: Math.round(barLabel.baselineOffset - barMetrics.capHeight / 2 - height / 2)
            source: root.markFor(barItem.modelData)
            sourceSize.width: Math.round(width * Screen.devicePixelRatio)
            sourceSize.height: Math.round(height * Screen.devicePixelRatio)
            fillMode: Image.PreserveAspectFit
            visible: false
            layer.enabled: true
          }

          MultiEffect {
            anchors.fill: barMark
            source: barMark
            colorization: 1.0
            colorizationColor: weeklyButton.foreground
          }

          FontMetrics {
            id: barMetrics
            font: barLabel.font
          }

          Text {
            id: barLabel
            x: barItem.markSize + Style.space(5)
            textFormat: Text.PlainText
            text: root.percentText(barItem.entry)
            color: weeklyButton.foreground
            font.family: weeklyButton.fontFamily
            font.pixelSize: weeklyButton.fontSize
            renderType: Text.NativeRendering
          }

          // One dot per day of the week: bright for the days left until the
          // reset, faint for the days gone. They hang below the text's line
          // box, so the label sits where every other bar item's does.
          Row {
            visible: barItem.daysLeft >= 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: barLabel.implicitHeight
            spacing: 3

            Repeater {
              model: 7

              Rectangle {
                required property int index
                width: 3
                height: 3
                radius: 1.5
                color: index < barItem.daysLeft
                  ? root.dotColor
                  : Qt.rgba(root.dotColor.r, root.dotColor.g, root.dotColor.b, 0.25)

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
}
