.pragma library

var PHASE_FOCUS = 0;
var PHASE_SHORT_BREAK = 1;
var PHASE_LONG_BREAK = 2;

function formatTime(totalSeconds) {
  var sec = Math.max(0, Math.floor(totalSeconds || 0));
  var m = Math.floor(sec / 60);
  var s = sec % 60;
  var mm = m < 10 ? "0" + m : "" + m;
  var ss = s < 10 ? "0" + s : "" + s;
  return mm + ":" + ss;
}

function phaseTag(phase) {
  if (phase === PHASE_SHORT_BREAK) return "SHORT BREAK";
  if (phase === PHASE_LONG_BREAK) return "LONG BREAK";
  return "FOCUS";
}

function phaseName(phase) {
  if (phase === PHASE_SHORT_BREAK) return "Short break";
  if (phase === PHASE_LONG_BREAK) return "Long break";
  return "Focus";
}

function phaseSubtitle(phase) {
  if (phase === PHASE_SHORT_BREAK) return "Time to recharge and stretch";
  if (phase === PHASE_LONG_BREAK) return "Deep rest, you earned it";
  return "Make this block count";
}

function statusText(timerState, phase) {
  if (timerState === "READY") return "READY";
  if (timerState === "PAUSED") return "PAUSED";
  if (timerState === "RUNNING") {
    return phase === PHASE_FOCUS ? "FOCUSING" : "ON BREAK";
  }
  return "READY";
}

function dayKey(date) {
  if (!date) date = new Date();
  var y = date.getFullYear();
  var m = date.getMonth() + 1;
  var d = date.getDate();
  return y + "-" + (m < 10 ? "0" + m : "" + m) + "-" + (d < 10 ? "0" + d : "" + d);
}

function safeNumber(v, fallback) {
  var n = Number(v);
  return isFinite(n) && n > 0 ? n : fallback;
}
