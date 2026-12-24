<p align="center"><img src="docs/banner.png" alt="Gessy — trackpad edge and corner gestures" width="900"></p>

<p align="center"><b>Turn the edges and corners of your laptop trackpad into controls.</b><br>
Swipe up the left edge for volume. Double-tap a corner to open an app. Tiny, private, no cloud.</p>

<p align="center"><img src="docs/settings-macos.png" alt="Gessy settings window: a trackpad diagram on the left, the actions for the selected corner on the right" width="860"></p>

Your trackpad is a big flat surface and most of it does nothing useful. Gessy gives the **edges** and **corners** jobs:
slide a finger along an edge to change volume or brightness, tap a corner to launch something, hold the middle of an edge to
run a command. Everything is configured in a small settings window, and it stays out of your way: about **45 MB of RAM and 0% CPU** when idle.

| | macOS | Windows 10 / 11 |
|---|---|---|
| Status | Tested on macOS 26 (Apple silicon) | Tested on one ASUS Vivobook, Windows 11 |
| Needs | macOS 12+, Xcode Command Line Tools | A **Precision Touchpad** (most laptops since ~2016), .NET 8 (installed for you) |
| Settings | Menu-bar icon → **Settings…** | Tray icon → **Settings…** (or double-click it) |

## Screenshots

Pick a node on the trackpad drawing, then choose what each tap count does. Changes save instantly.

| A corner (1×, 2×, 3× tap and hold) | An edge middle | Finger taps |
|---|---|---|
| <img src="docs/settings-corner-macos.png" alt="Bottom-left corner with a double-tap Terminal action and a triple-tap shell command"> | <img src="docs/settings-edge-macos.png" alt="Left edge selected with a Music action"> | <img src="docs/settings-fingers-macos.png" alt="3-finger tap opening Mail"> |

<sub>Screenshots are from macOS. The Windows build uses the same layout.</sub>

## What it does

### Edge swipes
Put **one finger** on the edge of the trackpad and slide along it. The cursor freezes while you do, and a small bar shows the level.

| Edge | Direction | macOS | Windows |
|---|---|---|---|
| Left | up / down | Volume | Volume |
| Right | up / down | Display brightness | Display brightness (laptop screen) |
| Top | left / right | Keyboard backlight | Keyboard backlight on **ASUS**, otherwise previous / next track |
| Bottom | left / right | Previous / next Space | Previous / next virtual desktop |

### Taps and holds: run anything
Every **corner** (4), every **edge middle** (4) and **3-finger / 4-finger taps** can run an action on:
**1 tap · 2 taps · 3 taps · press & hold**. An action is one of:

- **App** — pick from a list of installed apps
- **URL** — any link, or a protocol such as `ms-settings:`
- **Shell** — any terminal command

A spot that has no actions set is ignored, so normal clicking still works everywhere else.

### Built to avoid false triggers
- **Typing guard** — nothing starts within 1 s of a key press, so a resting palm never changes your brightness while you type.
- **Palm size check** (macOS) — oversized contacts are ignored.
- **Click suppression** — the tap-to-click your corner tap would normally cause is swallowed.
- Two-finger gestures (scroll, zoom) are never touched.

## Install

### macOS
```bash
git clone https://github.com/Kushalsharma0702/gessy.git
cd gessy
./install.sh
```
This builds the app, installs it to `~/Applications/Gessy.app`, starts it at login, and opens the Accessibility page.
**Switch Gessy on there once** — that is the only manual step. Remove it later with `./uninstall.sh`.

<details><summary>Why does the installer create a certificate?</summary>

macOS ties the Accessibility permission to an app's code signature. A throw-away signature changes on every build, so macOS
would forget the permission each time. The first install creates a local self-signed certificate called
**"Gessy Local Signing"** in your login keychain and signs the app with it, which keeps the app's identity stable across
updates and restarts. The certificate never leaves your machine and is not used for anything else.
</details>

### Windows
```powershell
git clone https://github.com/Kushalsharma0702/gessy.git
cd gessy
powershell -ExecutionPolicy Bypass -File windows\install.ps1
```
This installs the .NET 8 SDK through `winget` if you don't have it, builds Gessy, installs it to `%LOCALAPPDATA%\Gessy`, and
starts it at login. It lives in the system tray (click the **^** near the clock). Remove it with `windows\uninstall.ps1`.
Because you build it yourself, there is no SmartScreen "unknown publisher" warning.

## Configure

Open **Settings…** from the menu-bar / tray icon. Click a node on the trackpad drawing — the four large spheres are the corners,
the four small ones the edge middles, and the two buttons below are the finger taps — then choose what each tap count does.
Changes save instantly.

Everything is also in a JSON file you can edit by hand (menu → *Open Config…*, then *Reload Config*):

| | Location |
|---|---|
| macOS | `~/.config/gessy/config.json` |
| Windows | `%APPDATA%\Gessy\config.json` |

```jsonc
{
  "edgeWidth": 0.10,          // how thick the edge zones are (fraction of the trackpad)
  "cornerSize": 0.18,         // how big the corner zones are
  "doubleTapInterval": 0.45,  // seconds allowed between taps
  "holdTime": 0.6,            // seconds for press & hold
  "volumeGain": 1.4,          // swipe sensitivity (full swipe = gain x 100%)
  "brightnessGain": 1.4,
  "typingGuard": 1.0,         // ignore touches this long after a key press
  "bottomSwipe": "spaces",    // macOS: "spaces" | "none"   Windows: "desktops" | "none"
  "corners": {
    "topRight": {
      "single": { "type": "app",   "value": "Calendar" },
      "double": { "type": "url",   "value": "https://example.com" },
      "triple": { "type": "shell", "value": "say hello" },
      "hold":   { "type": "app",   "value": "Terminal" }
    }
  }
}
```
Spot names: `topLeft` `topRight` `bottomLeft` `bottomRight` · `edgeTop` `edgeBottom` `edgeLeft` `edgeRight` · `threeFinger` `fourFinger`.
Extra Windows-only options: `topSwipe` (`auto` / `keyboard` / `media` / `none`), `palmByConfidence`, `debug`.

## Troubleshooting

**macOS — nothing happens / menu-bar icon shows `!`** — Gessy needs Accessibility access. Menu → *Grant Accessibility Access…*,
switch it on. If Gessy is already in the list but not working, remove it with **−** and add `~/Applications/Gessy.app` again.

**macOS — it asks for permission after every restart** — you are on an old build. Run `git pull && ./install.sh`; builds are now
signed with a stable identity, so the permission sticks after one more grant.

**Windows — swipes do nothing** — run `%LOCALAPPDATA%\Gessy\Gessy.exe --check`. It reports whether a Precision Touchpad was found.
Older Synaptics/Elan drivers that aren't "Precision" don't expose touch positions. For a detailed trace set `"debug": true` in
the config, repeat the gesture, and read `%APPDATA%\Gessy\gessy.log`.

**Windows — keyboard backlight swipe does nothing** — it needs an ASUS laptop with the *ASUS System Control Interface* driver
(installed by MyASUS). `--check` shows whether it was found. On other brands the top swipe changes media tracks instead.

**Brightness swipe does nothing** — it controls the built-in display only. External monitors are not supported.

**macOS — a gesture is too sensitive or too fiddly** — tune `edgeWidth`, `cornerSize` and the `*Gain` values in the config.

## Known limitations
- macOS reads touches and sets display / keyboard brightness through **undocumented system interfaces**. An OS update can break
  them; the app degrades quietly rather than crashing.
- The Windows build has been tested on **one** laptop. Reports from other models are very welcome — please include the
  output of `Gessy.exe --check` and, if relevant, the debug log.
- Keyboard backlight on Windows works on ASUS only (levels 0–3). Other brands expose no standard control.
- A real, deliberate click in a corner can occasionally be swallowed by the corner-tap click filter. Turn it off with
  `"suppressCornerClicks": false`.

## Privacy and security
Gessy has **no network code, no telemetry and no accounts**. It reads touch positions to recognise gestures, keeps nothing,
and never records what you type — it only notes *when* a key was pressed (to ignore palms). The macOS Accessibility permission is
used to post the keystroke that switches Spaces and to filter the corner tap-click. Actions you configure run with your
own user rights, so only add shell commands you trust. The code is small — read it.

## How it works
- **macOS** — Swift, one process. The private *MultitouchSupport* framework delivers raw finger positions; CoreAudio sets the volume;
  *DisplayServices* and *CoreBrightness* set screen and keyboard brightness; a LaunchAgent starts it at login. The settings UI is plain AppKit,
  built on demand and freed when you close it.
- **Windows** — C# / WinForms. The touchpad is read with Raw Input and the HID report parser; volume uses Core Audio, brightness uses WMI,
  ASUS keyboard backlight uses the ASUS ACPI driver. A hidden message-only window receives the events, so it sleeps when idle.

```
Sources/        macOS app (main.swift = engine, Settings.swift = UI)
windows/        Windows app (Engine.cs, Touchpad.cs, Controls.cs, SettingsForm.cs …)
install.sh      macOS one-command installer      uninstall.sh  /  windows\uninstall.ps1
sign-identity.sh  creates the stable local signing identity
assets/         logo + app icons (AppIcon.icns, Gessy.ico)      tools/make-logo.swift  regenerates them
```

## Roadmap
Per-app gesture profiles · pause in full-screen apps · drawing letters · a Linux port.
Ideas and pull requests are welcome.

## More from Aurocode
Gessy is built by [Aurocode](https://aurocode.in). Also from us:

- **[SyncUp](https://syncup.aurocode.in/)** — a proposal manager for freelancers and agencies: share proposals with clients, track tasks and progress, and chat in one client portal.

## License
[MIT](LICENSE) © Kushal Sharma
