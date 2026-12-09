import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Headless background service for the Pomodoro Timer.
// Maintains countdown, phase transitions, audio/desktop notifications,
// daily stats persistence, and IPC control across the desktop session.
Item {
  id: root

  property var shell: null

  readonly property string home: Quickshell.env("HOME")
  readonly property string dataDir: home + "/.config/omarchy/pomodoro"
  readonly property string historyPath: dataDir + "/history.json"
  readonly property string configPath: dataDir + "/config.json"

  // ---- Configurable Settings (in minutes / counts) -------------------------
  property int focusDuration: 25
  property int shortBreakDuration: 5
  property int longBreakDuration: 15
  property int longBreakInterval: 4
  property bool soundEnabled: true
  property bool autoStartBreaks: false

  // ---- Live Timer State ---------------------------------------------------
  property int currentPhase: Model.PHASE_FOCUS
  property string timerState: "READY" // "READY", "RUNNING", "PAUSED"
  property int remainingSeconds: focusDuration * 60
  property int totalDurationSeconds: focusDuration * 60
  property int currentCycle: 1 // 1 to longBreakInterval
  property string currentTask: ""

  // ---- Daily Statistics ----------------------------------------------------
  property string todayKey: Model.dayKey(new Date())
  property var history: ({})
  property int sessionsToday: 0
  property int focusedMinutesToday: 0

  readonly property real progress: totalDurationSeconds > 0
    ? Math.max(0.0, Math.min(1.0, 1.0 - (remainingSeconds / totalDurationSeconds)))
    : 0.0

  readonly property string displayTime: Model.formatTime(remainingSeconds)
  readonly property string currentPhaseName: Model.phaseName(currentPhase)
  readonly property string currentPhaseTag: Model.phaseTag(currentPhase)
  readonly property string currentSubtitle: Model.phaseSubtitle(currentPhase)
  readonly property string currentStatusText: Model.statusText(timerState, currentPhase)

  function getPhaseDurationSeconds(phase) {
    if (phase === Model.PHASE_SHORT_BREAK) return Math.max(1, root.shortBreakDuration) * 60;
    if (phase === Model.PHASE_LONG_BREAK) return Math.max(1, root.longBreakDuration) * 60;
    return Math.max(1, root.focusDuration) * 60;
  }

  // ---- Control Methods ----------------------------------------------------

  function start() {
    if (root.remainingSeconds <= 0) {
      root.remainingSeconds = root.getPhaseDurationSeconds(root.currentPhase);
      root.totalDurationSeconds = root.remainingSeconds;
    }
    root.timerState = "RUNNING";
  }

  function pause() {
    root.timerState = "PAUSED";
  }

  function toggle() {
    if (root.timerState === "RUNNING") {
      root.pause();
    } else {
      root.start();
    }
  }

  function reset() {
    root.timerState = "READY";
    root.remainingSeconds = root.getPhaseDurationSeconds(root.currentPhase);
    root.totalDurationSeconds = root.remainingSeconds;
  }

  function setPhase(phase) {
    if (phase !== Model.PHASE_FOCUS && phase !== Model.PHASE_SHORT_BREAK && phase !== Model.PHASE_LONG_BREAK) return;
    root.currentPhase = phase;
    root.timerState = "READY";
    root.remainingSeconds = root.getPhaseDurationSeconds(phase);
    root.totalDurationSeconds = root.remainingSeconds;
  }

  function skip() {
    root.timerState = "READY";
    if (root.currentPhase === Model.PHASE_FOCUS) {
      if (root.currentCycle >= root.longBreakInterval) {
        root.currentPhase = Model.PHASE_LONG_BREAK;
        root.currentCycle = 1;
      } else {
        root.currentPhase = Model.PHASE_SHORT_BREAK;
        root.currentCycle += 1;
      }
    } else {
      root.currentPhase = Model.PHASE_FOCUS;
    }
    root.remainingSeconds = root.getPhaseDurationSeconds(root.currentPhase);
    root.totalDurationSeconds = root.remainingSeconds;
  }

  function setTask(task) {
    root.currentTask = task || "";
  }

  function applySettings(fDur, sDur, lDur, lInt, sound, autoBreak) {
    root.focusDuration = Math.max(1, fDur || 25);
    root.shortBreakDuration = Math.max(1, sDur || 5);
    root.longBreakDuration = Math.max(1, lDur || 15);
    root.longBreakInterval = Math.max(1, lInt || 4);
    root.soundEnabled = sound === true;
    root.autoStartBreaks = autoBreak === true;

    if (root.timerState === "READY") {
      root.remainingSeconds = root.getPhaseDurationSeconds(root.currentPhase);
      root.totalDurationSeconds = root.remainingSeconds;
    }
    root.saveConfig();
  }

  // ---- Timer Tick ---------------------------------------------------------

  function tick() {
    if (root.timerState !== "RUNNING") return;

    if (root.remainingSeconds > 1) {
      root.remainingSeconds -= 1;
    } else {
      root.remainingSeconds = 0;
      root.onPhaseComplete();
    }
  }

  function onPhaseComplete() {
    var completedPhase = root.currentPhase;
    var completedTask = root.currentTask;
    var durationMins = Math.round(root.totalDurationSeconds / 60);

    // Audio chime
    if (root.soundEnabled && !soundProc.running) {
      soundProc.running = true;
    }

    // Next Phase calculation
    var nextPhase = Model.PHASE_FOCUS;
    var notifyTitle = "";
    var notifyBody = "";

    if (completedPhase === Model.PHASE_FOCUS) {
      // Accrue stats
      root.sessionsToday += 1;
      root.focusedMinutesToday += durationMins;
      root.recordCompletedSession(durationMins, completedTask);

      if (root.currentCycle >= root.longBreakInterval) {
        nextPhase = Model.PHASE_LONG_BREAK;
        root.currentCycle = 1;
        notifyTitle = "Focus Session Complete!";
        notifyBody = "Great work! Time for a " + root.longBreakDuration + "-minute long break.";
      } else {
        nextPhase = Model.PHASE_SHORT_BREAK;
        root.currentCycle += 1;
        notifyTitle = "Focus Session Complete!";
        notifyBody = "Well done! Take a " + root.shortBreakDuration + "-minute break.";
      }
    } else {
      nextPhase = Model.PHASE_FOCUS;
      notifyTitle = "Break Finished!";
      notifyBody = "Ready to start your next focus session?";
    }

    // Send desktop notification
    root.sendNotification(notifyTitle, notifyBody);

    root.currentPhase = nextPhase;
    root.remainingSeconds = root.getPhaseDurationSeconds(nextPhase);
    root.totalDurationSeconds = root.remainingSeconds;

    if (root.autoStartBreaks && (nextPhase === Model.PHASE_SHORT_BREAK || nextPhase === Model.PHASE_LONG_BREAK)) {
      root.timerState = "RUNNING";
    } else {
      root.timerState = "READY";
    }
  }

  function sendNotification(title, message) {
    notifyProc.command = [
      "notify-send",
      "-a", "Pomodoro",
      "-i", "alarm-symbolic",
      "-u", "normal",
      title,
      message
    ];
    if (!notifyProc.running) notifyProc.running = true;
  }

  // ---- Persistence --------------------------------------------------------

  function checkDateRollover() {
    var key = Model.dayKey(new Date());
    if (key !== root.todayKey) {
      root.todayKey = key;
      root.loadHistoryForToday();
    }
  }

  function recordCompletedSession(mins, task) {
    checkDateRollover();
    var hist = Object.assign({}, root.history);
    var dayEntry = hist[root.todayKey] || { sessions: 0, focusedMinutes: 0, tasks: [] };
    var tasks = Array.isArray(dayEntry.tasks) ? dayEntry.tasks.slice() : [];
    if (task && task.trim().length > 0) {
      tasks.push({ task: task.trim(), time: new Date().toLocaleTimeString([], {hour: '2-digit', minute:'2-digit'}) });
    }

    hist[root.todayKey] = {
      sessions: (dayEntry.sessions || 0) + 1,
      focusedMinutes: (dayEntry.focusedMinutes || 0) + mins,
      tasks: tasks
    };

    root.history = hist;
    root.sessionsToday = hist[root.todayKey].sessions;
    root.focusedMinutesToday = hist[root.todayKey].focusedMinutes;

    saveHistoryTimer.restart();
  }

  function loadHistoryForToday() {
    if (root.history && root.history[root.todayKey]) {
      var d = root.history[root.todayKey];
      root.sessionsToday = Number(d.sessions) || 0;
      root.focusedMinutesToday = Number(d.focusedMinutes) || 0;
    } else {
      root.sessionsToday = 0;
      root.focusedMinutesToday = 0;
    }
  }

  function parseLoadedHistory(content) {
    try {
      if (content && content.trim().length > 0) {
        var parsed = JSON.parse(content);
        if (parsed && typeof parsed === "object") {
          root.history = parsed;
          root.loadHistoryForToday();
        }
      }
    } catch (e) {
      console.warn("pierooo.pomodoro: failed to parse history.json", e);
    }
  }

  function parseLoadedConfig(content) {
    try {
      if (content && content.trim().length > 0) {
        var cfg = JSON.parse(content);
        if (cfg) {
          if (cfg.focusDuration) root.focusDuration = Number(cfg.focusDuration);
          if (cfg.shortBreakDuration) root.shortBreakDuration = Number(cfg.shortBreakDuration);
          if (cfg.longBreakDuration) root.longBreakDuration = Number(cfg.longBreakDuration);
          if (cfg.longBreakInterval) root.longBreakInterval = Number(cfg.longBreakInterval);
          if (cfg.soundEnabled !== undefined) root.soundEnabled = cfg.soundEnabled === true;
          if (cfg.autoStartBreaks !== undefined) root.autoStartBreaks = cfg.autoStartBreaks === true;
          if (cfg.currentTask) root.currentTask = String(cfg.currentTask);

          if (root.timerState === "READY") {
            root.remainingSeconds = root.getPhaseDurationSeconds(root.currentPhase);
            root.totalDurationSeconds = root.remainingSeconds;
          }
        }
      }
    } catch (e) {
      console.warn("pierooo.pomodoro: failed to parse config.json", e);
    }
  }

  function saveConfig() {
    var cfg = {
      focusDuration: root.focusDuration,
      shortBreakDuration: root.shortBreakDuration,
      longBreakDuration: root.longBreakDuration,
      longBreakInterval: root.longBreakInterval,
      soundEnabled: root.soundEnabled,
      autoStartBreaks: root.autoStartBreaks,
      currentTask: root.currentTask
    };
    saveConfigProc.command = [
      "bash", "-c",
      "mkdir -p \"$HOME/.config/omarchy/pomodoro\" && printf '%s\\n' \"$1\" > \"$HOME/.config/omarchy/pomodoro/config.json\"",
      "pomodoro", JSON.stringify(cfg, null, 2)
    ];
    if (!saveConfigProc.running) saveConfigProc.running = true;
  }

  function saveHistoryToDisk() {
    saveHistoryProc.command = [
      "bash", "-c",
      "mkdir -p \"$HOME/.config/omarchy/pomodoro\" && printf '%s\\n' \"$1\" > \"$HOME/.config/omarchy/pomodoro/history.json\"",
      "pomodoro", JSON.stringify(root.history, null, 2)
    ];
    if (!saveHistoryProc.running) saveHistoryProc.running = true;
  }

  // ---- Processes & Timers -------------------------------------------------

  Timer {
    id: tickTimer
    interval: 1000
    repeat: true
    running: root.timerState === "RUNNING"
    onTriggered: root.tick()
  }

  Timer {
    id: saveHistoryTimer
    interval: 1000
    repeat: false
    onTriggered: root.saveHistoryToDisk()
  }

  Timer {
    id: rolloverTimer
    interval: 60000
    repeat: true
    running: true
    onTriggered: root.checkDateRollover()
  }

  Process {
    id: soundProc
    command: ["bash", "-c", "pw-play /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || paplay /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || aplay /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || true"]
  }

  Process {
    id: notifyProc
    command: ["notify-send", "-a", "Pomodoro", "Pomodoro Alert"]
  }

  Process {
    id: saveConfigProc
    command: ["true"]
  }

  Process {
    id: saveHistoryProc
    command: ["true"]
  }

  Process {
    id: loadHistoryProc
    command: ["bash", "-c", "mkdir -p \"$HOME/.config/omarchy/pomodoro\"; cat \"$HOME/.config/omarchy/pomodoro/history.json\" 2>/dev/null || echo '{}'"]
    stdout: StdioCollector {
      id: historyOut
      waitForEnd: true
    }
    onExited: root.parseLoadedHistory(historyOut.text)
  }

  Process {
    id: loadConfigProc
    command: ["bash", "-c", "cat \"$HOME/.config/omarchy/pomodoro/config.json\" 2>/dev/null || echo '{}'"]
    stdout: StdioCollector {
      id: configOut
      waitForEnd: true
    }
    onExited: root.parseLoadedConfig(configOut.text)
  }

  // ---- IPC Target 'pomodoro' -----------------------------------------------

  IpcHandler {
    target: "pomodoro"

    function status(): string {
      return JSON.stringify({
        state: root.timerState,
        phase: root.currentPhaseName,
        remainingSeconds: root.remainingSeconds,
        displayTime: root.displayTime,
        cycle: root.currentCycle,
        sessionsToday: root.sessionsToday,
        focusedMinutesToday: root.focusedMinutesToday,
        task: root.currentTask,
        currentPhase: root.currentPhase,
        totalDurationSeconds: root.totalDurationSeconds,
        focusDuration: root.focusDuration,
        shortBreakDuration: root.shortBreakDuration,
        longBreakDuration: root.longBreakDuration,
        longBreakInterval: root.longBreakInterval,
        soundEnabled: root.soundEnabled,
        autoStartBreaks: root.autoStartBreaks
      });
    }

    function setTask(task: string): string {
      root.setTask(task);
      return "ok";
    }

    function settings(json: string): string {
      try {
        var cfg = JSON.parse(json);
        root.applySettings(cfg.focusDuration, cfg.shortBreakDuration, cfg.longBreakDuration,
                           cfg.longBreakInterval, cfg.soundEnabled, cfg.autoStartBreaks);
        return "ok";
      } catch (e) {
        return "invalid settings";
      }
    }

    function toggle(): string {
      root.toggle();
      return "ok";
    }

    function start(): string {
      root.start();
      return "ok";
    }

    function pause(): string {
      root.pause();
      return "ok";
    }

    function reset(): string {
      root.reset();
      return "ok";
    }

    function skip(): string {
      root.skip();
      return "ok";
    }

    function focus(): string {
      root.setPhase(Model.PHASE_FOCUS);
      return "ok";
    }

    function shortBreak(): string {
      root.setPhase(Model.PHASE_SHORT_BREAK);
      return "ok";
    }

    function longBreak(): string {
      root.setPhase(Model.PHASE_LONG_BREAK);
      return "ok";
    }
  }

  Component.onCompleted: {
    loadConfigProc.running = true;
    loadHistoryProc.running = true;
  }
}
