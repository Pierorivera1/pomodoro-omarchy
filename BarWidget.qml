import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Bar widget for the Pomodoro Timer.
// Lives in the center section of the bar.
// Always visible in the bar.
BarWidget {
  id: root
  moduleName: "pierooo.pomodoro"

  readonly property var service: bridge.available ? bridge : null

  ServiceBridge {
    id: bridge
    countdownVisible: true
  }

  onOpenedChanged: if (opened) bridge.refresh()

  readonly property string displayTime: service ? service.displayTime : "25:00"
  readonly property string timerState: service ? service.timerState : "READY"
  readonly property int currentPhase: service ? service.currentPhase : 0
  readonly property bool isRunning: timerState === "RUNNING"
  readonly property bool isPaused: timerState === "PAUSED"

  readonly property string glyph: currentPhase === Model.PHASE_FOCUS ? "󰔟" : (currentPhase === Model.PHASE_SHORT_BREAK ? "󰒲" : "󰒳")
  readonly property string fullLabel: glyph + " " + displayTime

  readonly property color stateColor: {
    if (isRunning) return currentPhase === Model.PHASE_FOCUS ? Color.urgent : Color.accent;
    if (isPaused) return Color.accent;
    return bar ? bar.barForeground : Color.foreground;
  }

  // Panel state & routing
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() { if (panelLoader.item) panelLoader.item.open() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function togglePanel() { if (panelLoader.item) panelLoader.item.toggle() }

  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
    if ("service" in target) target.service = root.service
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property real openPanelIndicatorWidth: button.labelWidth
  readonly property real openPanelIndicatorHeight: Math.max(Style.space(10), Math.round(Style.bar.iconSlot * 0.55))

  onBarChanged: injectPanel()
  onServiceChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  IpcHandler {
    target: "pierooo.pomodoro"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.togglePanel() }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.fullLabel
    labelVisible: true
    hasVisualContent: text !== ""
    horizontalMargin: 8.5
    verticalPadding: 6
    foreground: root.stateColor
    active: root.isRunning
    activeColor: root.stateColor

    onPressed: function(b) {
      if (b === Qt.RightButton) {
        if (root.service) root.service.toggle()
      } else {
        root.togglePanel()
      }
    }
  }
}
