import QtQuick
import Quickshell.Io
import "Model.js" as Model

// The custom bar exposes a restricted shell API. Use the service's IPC
// interface so the widget can still control the single background timer.
Item {
  id: root
  property bool available: false
  property bool countdownVisible: false
  readonly property int pollInterval: timerState === "RUNNING"
    ? (countdownVisible ? 1000 : 5000) : 30000

  // Catch up as soon as the countdown is revealed, including while paused.
  onCountdownVisibleChanged: if (countdownVisible) refresh()
  property string timerState: "READY"
  property int currentPhase: 0
  property int remainingSeconds: 1500
  property int totalDurationSeconds: 1500
  property int currentCycle: 1
  property int sessionsToday: 0
  property int focusedMinutesToday: 0
  property string currentTask: ""
  property int focusDuration: 25
  property int shortBreakDuration: 5
  property int longBreakDuration: 15
  property int longBreakInterval: 4
  property bool soundEnabled: true
  property bool autoStartBreaks: false
  property var pending: []
  property string pendingTask: ""

  readonly property string displayTime: Model.formatTime(remainingSeconds)
  readonly property string currentPhaseTag: Model.phaseTag(currentPhase)
  readonly property string currentSubtitle: Model.phaseSubtitle(currentPhase)
  readonly property string currentStatusText: Model.statusText(timerState, currentPhase)
  readonly property real progress: totalDurationSeconds > 0
    ? Math.max(0, Math.min(1, 1 - remainingSeconds / totalDurationSeconds)) : 0

  function enqueue(method, args) {
    var items = pending.slice()
    items.push([method].concat(args || []))
    pending = items
    runNext()
  }
  function runNext() {
    if (command.running || !pending.length) return
    var items = pending.slice()
    var next = items.shift()
    pending = items
    command.command = ["omarchy-shell", "pomodoro"].concat(next)
    command.running = true
  }
  function toggle() { enqueue("toggle") }
  function reset() { enqueue("reset") }
  function skip() { enqueue("skip") }
  function setPhase(phase) {
    enqueue(phase === Model.PHASE_SHORT_BREAK ? "shortBreak" : phase === Model.PHASE_LONG_BREAK ? "longBreak" : "focus")
  }
  function setTask(task) {
    currentTask = task
    pendingTask = task
    taskDebounce.restart()
  }
  function applySettings(f, s, l, i, sound, autoBreak) {
    enqueue("settings", [JSON.stringify({ focusDuration: f, shortBreakDuration: s,
      longBreakDuration: l, longBreakInterval: i, soundEnabled: sound, autoStartBreaks: autoBreak })])
  }
  function refresh() {
    if (!status.running && !command.running && !pending.length) status.running = true
  }
  function updateStatus(text) {
    try {
      var data = JSON.parse(text)
      if (typeof data.currentPhase !== "number") { available = false; return }
      timerState = data.state
      currentPhase = data.currentPhase
      remainingSeconds = data.remainingSeconds
      totalDurationSeconds = data.totalDurationSeconds
      currentCycle = data.cycle
      sessionsToday = data.sessionsToday
      focusedMinutesToday = data.focusedMinutesToday
      if (!taskDebounce.running && !command.running && !pending.length) currentTask = data.task
      focusDuration = data.focusDuration
      shortBreakDuration = data.shortBreakDuration
      longBreakDuration = data.longBreakDuration
      longBreakInterval = data.longBreakInterval
      soundEnabled = data.soundEnabled
      autoStartBreaks = data.autoStartBreaks
      available = true
    } catch (e) {
      available = false
    }
  }
  Timer {
    interval: root.pollInterval
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
  Timer { id: taskDebounce; interval: 300; onTriggered: root.enqueue("setTask", [root.pendingTask]) }
  Process {
    id: status
    command: ["omarchy-shell", "pomodoro", "status"]
    stdout: StdioCollector { id: statusOutput; waitForEnd: true }
    onExited: function(code) { if (code === 0) root.updateStatus(statusOutput.text); else root.available = false }
  }
  Process {
    id: command
    onExited: function(code) {
      if (code !== 0) console.warn("Pomodoro IPC command failed:", code)
      root.runNext()
      if (!running && !root.pending.length) root.refresh()
    }
  }
}
