import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "stock" as Stock

// ncr.agents: Omarchy's own agents panel, with the option of the weekly
// limits on the bar instead of its icon.
//
// `stock` links to the agents plugin Omarchy ships, so the panel, its
// collectors and its marks are always the installed version's (4.5 or the
// next one). WeeklyLimitsBar.qml is the bar button, written to move into that
// plugin as it is; this file is only the glue a plugin outside Omarchy needs:
// it reads the usage records itself, asks agy where 4.5's record is wrong,
// and hides the bar's open-panel mark, which only the bar could leave out.
Stock.Panel {
  id: root

  // Settings edits go to this widget's own entry in shell.json. The IPC
  // target stays omarchy.agents, so the sign-in commands still reach the
  // panel while the stock widget is off.
  moduleName: "ncr.agents"

  readonly property bool weeklyOnBar: {
    var value = setting("weeklyLimitsOnBar", true)
    return value !== false && value !== "false"
  }
  readonly property var barProviderIds: {
    var chosen = setting("barProviders", null)
    return Array.isArray(chosen) && chosen.length > 0 ? chosen : ["claude", "codex", "agy"]
  }
  readonly property string usageDir: (Quickshell.env("XDG_STATE_HOME")
    || Quickshell.env("HOME") + "/.local/state") + "/omarchy/agents/usage"

  property Item stockButton: null
  property var barRecords: ({})

  // The chosen providers that have a weekly limit to show. One not signed in
  // stays off the bar: its collector says "Waiting for auth", and its record
  // has no limits or (Claude's) placeholder ones at 0% with no reset.
  readonly property var shownProviderIds: {
    var out = []
    for (var i = 0; i < barProviderIds.length; i++) {
      var id = barProviderIds[i]
      var record = barRecords[id]
      if (!weeklyBar.weeklyEntry(record)) continue
      if (String(record.usageStatusText || "") === "Waiting for auth") continue
      out.push(id)
    }
    return out
  }
  // With none to show, the bar keeps Omarchy's icon, so the panel (and its
  // sign-in) is still a click away.
  readonly property bool weeklyShown: weeklyOnBar && shownProviderIds.length > 0

  implicitWidth: weeklyShown || !stockButton ? weeklyBar.implicitWidth : stockButton.implicitWidth
  implicitHeight: weeklyShown || !stockButton ? weeklyBar.implicitHeight : stockButton.implicitHeight

  // The bar draws its open-panel mark under whatever openPanelIndicatorItem
  // names; with the weekly limits on, the dots stand in for it, so it is
  // pointed at an empty item far off screen.
  readonly property Item openPanelIndicatorItem: weeklyShown ? offscreenMark : null

  Item {
    id: offscreenMark
    x: -100000
    y: -100000
  }

  // With the weekly limits on, the stock icon stays in place, unseen and
  // untouchable, so the panel keeps opening from it as in every version;
  // with them off, it is the bar button again.
  Component.onCompleted: {
    for (var i = 0; i < children.length; i++) {
      var child = children[i]
      if (child !== weeklyBar && child.iconComponent !== undefined) {
        stockButton = child
        child.opacity = Qt.binding(function() { return root.weeklyShown ? 0 : 1 })
        child.enabled = Qt.binding(function() { return !root.weeklyShown })
      }
    }
  }

  // One record per agent on the bar, followed as omarchy-agent-usage-update
  // rewrites it.
  Instantiator {
    model: root.weeklyOnBar ? root.barProviderIds : []

    FileView {
      required property string modelData
      path: root.usageDir + "/" + modelData + ".json"
      watchChanges: true
      onFileChanged: reload()
      onLoaded: {
        var record
        try { record = JSON.parse(text()) } catch (e) { return }
        var next = Object.assign({}, root.barRecords)
        next[modelData] = record
        root.barRecords = next
      }
    }
  }

  // ------------------------------------------------ Antigravity on 4.5
  //
  // Omarchy 4.5's Antigravity collector misses the weekly quota (it reads 0%
  // with no reset). While the record has no weekly reset time, the bar asks
  // the agy CLI itself, as the next Omarchy's collector does; once the record
  // has one, this stops.

  property var agyWeekly: null
  readonly property bool agyNeeded: weeklyOnBar
    && barProviderIds.indexOf("agy") >= 0
    && shownProviderIds.indexOf("agy") >= 0
    && !weeklyBar.hasReset(weeklyBar.weeklyEntry(barRecords.agy))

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

  // The weekly bucket of the Gemini group in `agy -p /usage` JSON.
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

  // ------------------------------------------- the bar's look, from the panel
  //
  // A button in the panel's header, beside its + and instructions, that
  // switches the bar between the weekly limits and Omarchy's own icon. Like
  // an agent's star, it shows only while the pointer is over the header, and
  // it keeps its place while hidden, so the title never shifts. The panel is
  // Omarchy's, built when it first opens, so the button is put into its
  // header then.

  property Item heroToggle: null

  // The header is built on the first open, a moment after `opened` turns on.
  // A pin from the last switch comes off as the panel opens again, before it
  // is placed, so it never moves while shown or while fading out.
  onOpenedChanged: {
    if (!opened) return
    unpinPanel()
    Qt.callLater(addHeroToggle)
  }

  function findHero(item) {
    if (!item) return null
    if (item.trailingControl !== undefined && item.iconComponent !== undefined && item.meta !== undefined) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findHero(kids[i])
      if (found) return found
    }
    return null
  }

  function addHeroToggle() {
    if (heroToggle || !panelFlick) return
    var hero = findHero(panelFlick)
    if (!hero) return
    var row = null
    for (var i = 0; i < hero.children.length; i++) {
      var child = hero.children[i]
      if (child.sourceComponent === hero.trailingControl && child.item) row = child.item
    }
    if (!row) return
    // A handler made from code doesn't attach to an item, so an empty layer
    // under the header carries it; it takes no clicks, and being under, it
    // leaves the buttons their own hover and tooltips.
    var hover = Qt.createQmlObject("import QtQuick; Item { anchors.fill: parent; z: -1; readonly property bool hovered: handler.hovered; HoverHandler { id: handler } }", hero, "ncr.agents.heroHover")
    heroToggle = heroToggleComponent.createObject(row, { heroHover: hover })
    // First in the row, so the + stays at the corner: a Row lays out its
    // children in order, and reparenting puts one at the end.
    var others = []
    for (var j = 0; j < row.children.length; j++) if (row.children[j] !== heroToggle) others.push(row.children[j])
    for (var k = 0; k < others.length; k++) { others[k].parent = null; others[k].parent = row }
  }

  // The panel hangs centred under its anchor and follows it as it moves, so
  // the bar button growing from one icon to three marks would pull it
  // sideways. Switching pins the panel to where the button is now, an empty
  // stand-in in the bar's window, until the panel opens again.
  property var popup: null
  property Item pinnedAnchor: null

  function findPopup() {
    for (var i = 0; i < data.length; i++) {
      var item = data[i]
      if (item && item.anchorItem !== undefined && item.loadedContent !== undefined) return item
    }
    return null
  }

  function pinPanel() {
    if (!popup) popup = findPopup()
    if (!popup || !stockButton || pinnedAnchor) return
    var window = stockButton.QsWindow.window
    if (!window) return
    var at = stockButton.mapToItem(window.contentItem, 0, 0)
    pinnedAnchor = Qt.createQmlObject("import QtQuick; Item {}", window.contentItem, "ncr.agents.pinnedAnchor")
    pinnedAnchor.x = at.x
    pinnedAnchor.y = at.y
    pinnedAnchor.width = stockButton.width
    pinnedAnchor.height = stockButton.height
    popup.anchorItem = pinnedAnchor
  }

  function unpinPanel() {
    if (!pinnedAnchor) return
    if (popup) popup.anchorItem = stockButton
    pinnedAnchor.destroy()
    pinnedAnchor = null
  }

  function setWeeklyOnBar(on) {
    pinPanel()
    weeklySetter.command = ["omarchy", "bar", "set", "ncr.agents", "weeklyLimitsOnBar", on ? "true" : "false", "--json"]
    weeklySetter.running = true
  }

  Process { id: weeklySetter }

  Component {
    id: heroToggleComponent

    HeroButton {
      property var heroHover: null
      readonly property bool shown: (heroHover && heroHover.hovered) || hot

      opacity: shown ? 1 : 0
      enabled: shown
      fontFamily: root.fontFamily
      glyph: root.weeklyOnBar ? (root.stockButton ? root.stockButton.text : "󱚣") : "󰊚"
      tooltip: root.weeklyOnBar
        ? Commons.I18n.t("agents.barShowIcon", "Show Omarchy's icon on the bar")
        : Commons.I18n.t("agents.barShowWeekly", "Show the weekly limits on the bar")
      onClicked: root.setWeeklyOnBar(!root.weeklyOnBar)

      Behavior on opacity {
        NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
      }
    }
  }

  // --------------------------------------------------------------- the bar

  WeeklyLimitsBar {
    id: weeklyBar
    anchors.fill: parent
    z: 1
    visible: root.weeklyShown
    bar: root.bar
    providerIds: root.weeklyShown ? root.shownProviderIds : []
    records: root.barRecords
    // Until agy answers, a dash rather than the record's wrong 0%.
    overrides: root.agyNeeded ? { agy: root.agyWeekly || { percent: null } } : ({})
    panelOpen: root.opened
    markUrl: function(id) {
      return id === "claude" ? Qt.resolvedUrl("marks/claude.svg") : Qt.resolvedUrl("stock/assets/" + id + ".svg")
    }

    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.launchAgent()
      else if (buttonCode === Qt.MiddleButton) { root.refreshNow(); root.probeAgy() }
      else root.toggle()
    }
  }
}
