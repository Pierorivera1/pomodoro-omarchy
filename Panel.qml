import QtQuick
import Quickshell
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Rich popup panel for the Pomodoro Timer.
// Matches the reference UI design with theme reactivity, circular countdown gauge,
// task input, cycle indicators, phase switchers, stats card, and keyboard controls.
Panel {
  id: root
  moduleName: "pierooo.pomodoro"

  property var anchorItem: null
  property var hostWidget: null
  property var service: null
  readonly property var barIdentity: hostWidget || root

  property bool settingsOpen: false

  // Local settings editor state
  property int editFocusDuration: service ? service.focusDuration : 25
  property int editShortBreakDuration: service ? service.shortBreakDuration : 5
  property int editLongBreakDuration: service ? service.longBreakDuration : 15
  property int editLongBreakInterval: service ? service.longBreakInterval : 4
  property bool editSoundEnabled: service ? service.soundEnabled : true
  property bool editAutoStartBreaks: service ? service.autoStartBreaks : false

  function openSettings() {
    if (service) {
      editFocusDuration = service.focusDuration;
      editShortBreakDuration = service.shortBreakDuration;
      editLongBreakDuration = service.longBreakDuration;
      editLongBreakInterval = service.longBreakInterval;
      editSoundEnabled = service.soundEnabled;
      editAutoStartBreaks = service.autoStartBreaks;
    }
    settingsOpen = true;
  }

  function saveAndCloseSettings() {
    if (service) {
      service.applySettings(
        editFocusDuration,
        editShortBreakDuration,
        editLongBreakDuration,
        editLongBreakInterval,
        editSoundEnabled,
        editAutoStartBreaks
      );
    }
    settingsOpen = false;
  }

  function setCenterHoverRevealSuppressed(value) {
    if (root.bar && typeof root.bar.setCenterHoverRevealSuppressed === "function")
      root.bar.setCenterHoverRevealSuppressed(value);
    else if (root.bar && "centerHoverRevealSuppressed" in root.bar) {
      try {
        root.bar.centerHoverRevealSuppressed = value;
      } catch (e) {}
    }
  }

  function open() {
    settingsOpen = false;
    root.controller.show();
    Qt.callLater(function() {
      if (root.opened)
        setCenterHoverRevealSuppressed(true);
    });
  }

  function close() {
    setCenterHoverRevealSuppressed(false);
    settingsOpen = false;
    root.controller.hide();
  }

  function toggle() {
    if (root.opened) root.close();
    else root.open();
  }

  readonly property color contentForeground: bar ? bar.foreground : Color.foreground
  readonly property color accentColor: Color.accent
  readonly property color urgentColor: Color.urgent
  readonly property color mutedColor: Color.muted

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: true
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(330))
    contentHeight: panel.fittedContentHeight(contentContainer.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: taskInput.activeFocus || root.settingsOpen

      onCloseRequested: root.close()
      onActivateRequested: if (root.service) root.service.toggle()
      onTextKey: function(t) {
        if (t === " ") {
          if (root.service) root.service.toggle();
        } else if (t === "r" || t === "R") {
          if (root.service) root.service.reset();
        } else if (t === "s" || t === "S") {
          if (root.service) root.service.skip();
        } else if (t === "1") {
          if (root.service) root.service.setPhase(Model.PHASE_FOCUS);
        } else if (t === "2") {
          if (root.service) root.service.setPhase(Model.PHASE_SHORT_BREAK);
        } else if (t === "3") {
          if (root.service) root.service.setPhase(Model.PHASE_LONG_BREAK);
        } else if (t === "g" || t === "G") {
          if (root.settingsOpen) root.saveAndCloseSettings();
          else root.openSettings();
        }
      }

      Item {
        id: contentContainer
        width: parent.width
        implicitHeight: root.settingsOpen ? settingsColumn.implicitHeight : mainColumn.implicitHeight

        // ====================================================================
        // MAIN VIEW
        // ====================================================================
        Column {
          id: mainColumn
          width: parent.width
          visible: !root.settingsOpen
          spacing: Style.space(14)

          // ---- 1. Header: Phase Tag + Subtitle + Settings Icon ------------
          Row {
            width: parent.width
            height: headerTexts.implicitHeight

            Column {
              id: headerTexts
              width: parent.width - settingsBtn.width
              spacing: Style.space(2)

              Text {
                text: root.service ? root.service.currentPhaseTag : "FOCUS"
                color: root.service && root.service.currentPhase === Model.PHASE_FOCUS
                  ? root.urgentColor
                  : root.accentColor
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall * 0.9
                font.bold: true
                font.letterSpacing: 1.2
              }

              Text {
                text: root.service ? root.service.currentSubtitle : "Make this block count"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                font.bold: true
              }
            }

            Button {
              id: settingsBtn
              anchors.verticalCenter: parent.verticalCenter
              iconText: "\uf013" // Gear icon
              text: iconText === "" ? "⚙" : ""
              fontSize: Style.font.icon
              tooltipText: "Settings (G)"
              horizontalPadding: Style.space(6)
              verticalPadding: Style.space(6)
              onClicked: root.openSettings()
            }
          }

          // ---- 2. "WORKING ON" Task Field ---------------------------------
          Column {
            width: parent.width
            spacing: Style.space(5)

            Text {
              text: "WORKING ON"
              color: root.mutedColor
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall * 0.85
              font.bold: true
              font.letterSpacing: 1.1
            }

            TextField {
              id: taskInput
              width: parent.width
              placeholderText: "What are you focusing on?"
              text: root.service ? root.service.currentTask : ""
              onTextEdited: if (root.service) root.service.setTask(text)
              onAccepted: focus = false
            }
          }

          // ---- 3. Circular Countdown Progress Dial ------------------------
          Item {
            width: parent.width
            height: Style.space(185)

            Item {
              id: dialBox
              width: Style.space(175)
              height: Style.space(175)
              anchors.centerIn: parent

              Canvas {
                id: dialCanvas
                anchors.fill: parent
                antialiasing: true

                readonly property real prog: root.service ? root.service.progress : 0.0
                readonly property int phase: root.service ? root.service.currentPhase : 0
                readonly property color primaryCol: phase === Model.PHASE_FOCUS ? root.urgentColor : root.accentColor
                readonly property color trackCol: Qt.rgba(root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.12)

                onProgChanged: requestPaint()
                onPhaseChanged: requestPaint()
                onPrimaryColChanged: requestPaint()
                onTrackColChanged: requestPaint()

                onPaint: {
                  var ctx = getContext("2d");
                  ctx.reset();
                  var w = width;
                  var h = height;
                  var cx = w / 2;
                  var cy = h / 2;
                  var lineWidth = Style.space(9);
                  var radius = (Math.min(w, h) - lineWidth) / 2;

                  // Background track ring
                  ctx.beginPath();
                  ctx.arc(cx, cy, radius, 0, Math.PI * 2, false);
                  ctx.strokeStyle = trackCol;
                  ctx.lineWidth = lineWidth;
                  ctx.lineCap = "round";
                  ctx.stroke();

                  // Active progress arc
                  if (prog > 0.001) {
                    ctx.beginPath();
                    var startAngle = -Math.PI / 2;
                    var sweep = Math.min(1.0, prog) * Math.PI * 2;
                    ctx.arc(cx, cy, radius, startAngle, startAngle + sweep, false);
                    ctx.strokeStyle = primaryCol;
                    ctx.lineWidth = lineWidth;
                    ctx.lineCap = "round";
                    ctx.stroke();
                  }
                }
              }

              // Center Digits + Status
              Column {
                anchors.centerIn: parent
                spacing: Style.space(2)

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: root.service ? root.service.displayTime : "25:00"
                  color: root.contentForeground
                  font.family: Style.font.family
                  font.pixelSize: Style.space(34)
                  font.bold: true
                }

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: root.service ? root.service.currentStatusText : "READY"
                  color: root.service && root.service.timerState === "RUNNING"
                    ? (root.service.currentPhase === Model.PHASE_FOCUS ? root.urgentColor : root.accentColor)
                    : root.mutedColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall * 0.9
                  font.bold: true
                  font.letterSpacing: 1.5
                }
              }
            }
          }

          // ---- 4. Focus Cycle Indicator Dots ------------------------------
          Column {
            width: parent.width
            spacing: Style.space(6)

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "FOCUS CYCLE"
              color: root.mutedColor
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall * 0.85
              font.bold: true
              font.letterSpacing: 1.1
            }

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: Style.space(10)

              Repeater {
                model: root.service ? Math.max(1, root.service.longBreakInterval) : 4

                Rectangle {
                  required property int index
                  readonly property int cycleIndex: index + 1
                  readonly property int activeCycle: root.service ? root.service.currentCycle : 1

                  width: Style.space(12)
                  height: Style.space(12)
                  radius: width / 2

                  color: cycleIndex < activeCycle
                    ? (root.service && root.service.currentPhase === Model.PHASE_FOCUS ? root.urgentColor : root.accentColor)
                    : "transparent"

                  border.width: cycleIndex === activeCycle ? 2 : 1.5
                  border.color: cycleIndex <= activeCycle
                    ? (root.service && root.service.currentPhase === Model.PHASE_FOCUS ? root.urgentColor : root.accentColor)
                    : Qt.rgba(root.mutedColor.r, root.mutedColor.g, root.mutedColor.b, 0.4)
                }
              }
            }
          }

          // ---- 5. Phase Switcher Buttons ----------------------------------
          Row {
            width: parent.width
            spacing: Style.space(6)

            Button {
              width: (parent.width - Style.space(12)) / 3
              text: "Focus"
              selected: root.service && root.service.currentPhase === Model.PHASE_FOCUS
              bordered: true
              onClicked: if (root.service) root.service.setPhase(Model.PHASE_FOCUS)
            }

            Button {
              width: (parent.width - Style.space(12)) / 3
              text: "Short break"
              selected: root.service && root.service.currentPhase === Model.PHASE_SHORT_BREAK
              bordered: true
              onClicked: if (root.service) root.service.setPhase(Model.PHASE_SHORT_BREAK)
            }

            Button {
              width: (parent.width - Style.space(12)) / 3
              text: "Long break"
              selected: root.service && root.service.currentPhase === Model.PHASE_LONG_BREAK
              bordered: true
              onClicked: if (root.service) root.service.setPhase(Model.PHASE_LONG_BREAK)
            }
          }

          // ---- 6. Controls Row: Reset | Play/Pause | Skip ------------------
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(16)

            Button {
              anchors.verticalCenter: parent.verticalCenter
              iconText: "\uf0e2"
              text: iconText === "" ? "↺" : ""
              fontSize: Style.font.icon
              tooltipText: "Reset (R)"
              horizontalPadding: Style.space(12)
              verticalPadding: Style.space(8)
              onClicked: if (root.service) root.service.reset()
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(115)
              bordered: true
              selected: root.service && root.service.timerState === "RUNNING"
              iconText: root.service && root.service.timerState === "RUNNING" ? "\uf04c" : "\uf04b"
              text: (iconText === "" ? (root.service && root.service.timerState === "RUNNING" ? "⏸ " : "▶ ") : "") +
                (root.service && root.service.timerState === "RUNNING" ? "Pause" : (root.service && root.service.timerState === "PAUSED" ? "Resume" : "Start"))
              fontSize: Style.font.body
              horizontalPadding: Style.space(14)
              verticalPadding: Style.space(8)
              onClicked: if (root.service) root.service.toggle()
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              iconText: "\uf051"
              text: iconText === "" ? "⏭" : ""
              fontSize: Style.font.icon
              tooltipText: "Skip (S)"
              horizontalPadding: Style.space(12)
              verticalPadding: Style.space(8)
              onClicked: if (root.service) root.service.skip()
            }
          }

          // ---- 7. Daily Statistics Box ------------------------------------
          BorderSurface {
            width: parent.width
            implicitHeight: statsRow.implicitHeight + Style.space(16)
            color: Style.normalFillFor(root.contentForeground, root.accentColor)
            borderSpec: Border.controlSpec("normal", root.contentForeground, root.accentColor)
            radius: Style.cornerRadius

            Row {
              id: statsRow
              anchors.centerIn: parent
              spacing: Style.space(12)

              Text {
                text: (root.service ? root.service.sessionsToday : 0) + " sessions today"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              Text {
                text: "|"
                color: root.mutedColor
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                text: (root.service ? root.service.focusedMinutesToday : 0) + " focused minutes"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
            }
          }

          // ---- 8. Hotkeys Legend ------------------------------------------
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "SPACE play/pause  ·  R reset  ·  S skip  ·  1/2/3 phase  ·  G settings"
            color: root.mutedColor
            font.family: Style.font.family
            font.pixelSize: Style.space(10)
          }
        }

        // ====================================================================
        // SETTINGS VIEW
        // ====================================================================
        Column {
          id: settingsColumn
          width: parent.width
          visible: root.settingsOpen
          spacing: Style.space(14)

          // Header
          Row {
            width: parent.width
            height: settingsTitle.implicitHeight

            Text {
              id: settingsTitle
              anchors.verticalCenter: parent.verticalCenter
              text: "POMODORO SETTINGS"
              color: root.contentForeground
              font.family: Style.font.family
              font.pixelSize: Style.font.title
              font.bold: true
            }
          }

          // Form Rows
          Column {
            width: parent.width
            spacing: Style.space(10)

            // Focus Duration
            Row {
              width: parent.width
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - focusSpin.width - Style.space(10)
                text: "Focus duration (min)"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              NumberField {
                id: focusSpin
                from: 1
                to: 120
                value: root.editFocusDuration
                fieldWidth: Style.space(70)
                onModified: function(v) { root.editFocusDuration = v }
              }
            }

            // Short Break Duration
            Row {
              width: parent.width
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - shortBreakSpin.width - Style.space(10)
                text: "Short break (min)"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              NumberField {
                id: shortBreakSpin
                from: 1
                to: 60
                value: root.editShortBreakDuration
                fieldWidth: Style.space(70)
                onModified: function(v) { root.editShortBreakDuration = v }
              }
            }

            // Long Break Duration
            Row {
              width: parent.width
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - longBreakSpin.width - Style.space(10)
                text: "Long break (min)"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              NumberField {
                id: longBreakSpin
                from: 1
                to: 60
                value: root.editLongBreakDuration
                fieldWidth: Style.space(70)
                onModified: function(v) { root.editLongBreakDuration = v }
              }
            }

            // Long Break Interval
            Row {
              width: parent.width
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - cycleSpin.width - Style.space(10)
                text: "Long break interval"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              NumberField {
                id: cycleSpin
                from: 1
                to: 12
                value: root.editLongBreakInterval
                fieldWidth: Style.space(70)
                onModified: function(v) { root.editLongBreakInterval = v }
              }
            }

            // Sound Chime Toggle
            Row {
              width: parent.width
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - soundToggle.width - Style.space(10)
                text: "Play audio chime"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              ToggleSwitch {
                id: soundToggle
                anchors.verticalCenter: parent.verticalCenter
                checked: root.editSoundEnabled
                onToggled: root.editSoundEnabled = !root.editSoundEnabled
              }
            }

            // Auto-start Breaks Toggle
            Row {
              width: parent.width
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - autoStartToggle.width - Style.space(10)
                text: "Auto-start breaks"
                color: root.contentForeground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              ToggleSwitch {
                id: autoStartToggle
                anchors.verticalCenter: parent.verticalCenter
                checked: root.editAutoStartBreaks
                onToggled: root.editAutoStartBreaks = !root.editAutoStartBreaks
              }
            }
          }

          // Settings Action Buttons
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(12)

            Button {
              text: "Cancel"
              horizontalPadding: Style.space(16)
              onClicked: root.settingsOpen = false
            }

            Button {
              text: "Save"
              selected: true
              bordered: true
              horizontalPadding: Style.space(20)
              onClicked: root.saveAndCloseSettings()
            }
          }
        }
      }
    }
  }
}
