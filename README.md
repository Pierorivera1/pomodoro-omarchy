# ⏱️ Pomodoro Omarchy

A native, theme-adaptive Pomodoro timer widget and background service built specifically for the **[Omarchy](https://omarchy.org/)** Linux desktop shell (Quickshell).

---

## 📸 Screenshots

<p align="center">
  <img src="assets/desktop-overview.png" alt="Desktop Overview" width="850">
</p>

<p align="center">
  <img src="assets/pomodoro-panel.png" alt="Pomodoro Panel" width="400">
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="assets/pomodoro-settings.png" alt="Settings Dialog" width="400">
</p>

---

## ✨ Features

- **🎯 Interactive Circular Dial**: Smooth circular canvas progress ring with dynamic phase coloring.
- **🔄 Complete Pomodoro Cycles**: Seamless transitions between **Focus Session**, **Short Break**, and **Long Break** with configurable intervals.
- **📊 Daily Productivity Stats**: Automatically tracks and persists your completed sessions and total focused minutes today.
- **🎨 Theme-Adaptive Design**: Adapts dynamically to your active Omarchy theme colors, fonts, and typography.
- **🔔 Desktop Alerts & Chimes**: Built-in desktop notifications and audio alerts on phase completion.
- **📍 Omarchy Status Bar Widget**:
  - Discreet peek/hover reveal in the center section of the bar.
  - Left click to toggle the popup control panel.
  - Right click to quickly play/pause the timer directly from the bar.
- **⚙️ Configurable**: Easily configure focus and break durations directly via the settings dialog or Omarchy config.
- **⌨️ Keyboard Shortcuts**: Built-in shortcuts when panel is focused (`Space` to toggle, `R` to reset, `S` to skip, `1/2/3` for phases, `G` for settings).

The widget polls the timer service every second while a running countdown is
visible, every five seconds while it is hidden, and every 30 seconds while
stopped or paused. Revealing the countdown, opening the panel, or finishing a
control command requests fresh status immediately. The background service keeps
counting and sends completion notifications independently of these UI polls.

---

## 🚀 Installation on Omarchy

To install this plugin on any machine running Omarchy:

```bash
omarchy plugin add https://github.com/Pierorivera1/pomodoro-omarchy.git --enable
```

> The `--enable` flag automatically registers the widget and places it in your Omarchy status bar.

---

## 🔄 Updating

To update to the latest version on any installed machine:

```bash
omarchy plugin update pierooo.pomodoro
```

---

## 🛠️ Configuration

You can customize timings and settings through the widget settings. They are stored in `~/.config/omarchy/pomodoro/config.json`:

| Setting | Default | Description |
| :--- | :---: | :--- |
| `focusDuration` | `25` | Focus session length in minutes |
| `shortBreakDuration` | `5` | Short break length in minutes |
| `longBreakDuration` | `15` | Long break length in minutes |
| `longBreakInterval` | `4` | Number of focus cycles before a long break |
| `soundEnabled` | `true` | Play audio chime on session completion |
| `autoStartBreaks` | `false` | Automatically begin break timers |

---

## 📂 Project Structure

```
├── assets/            # Screenshots and reference images
├── manifest.json      # Omarchy plugin metadata & schema configuration
├── BarWidget.qml      # Status bar widget UI and hover behavior
├── Panel.qml          # Full popout panel with circular dial & controls
├── Service.qml        # Headless background timer service & stats persistence
├── ServiceBridge.qml  # Widget connection to the service over IPC
├── Model.js           # Shared state helpers, phase definitions, and formats
└── README.md          # Documentation and installation instructions
```

---

## 📜 License

MIT License. Designed with ❤️ for Omarchy Linux.
