#!/bin/bash
# Gessy installer for macOS — one command:  ./install.sh
# Builds the app, installs it to ~/Applications, starts it at login, and opens the permission pane.
set -e
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Apple's Command Line Tools are needed once (to compile Gessy). A dialog will open — install, then re-run ./install.sh"
  xcode-select --install || true
  exit 1
fi

echo "▸ Building…"
./build.sh >/dev/null

DEST="$HOME/Applications/Gessy.app"
LABEL="local.gessy"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

echo "▸ Installing to $DEST"
launchctl bootout "gui/$UID/$LABEL" 2>/dev/null || true
pkill -x Gessy 2>/dev/null || true
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
rm -rf "$DEST"
cp -R Gessy.app "$DEST"

if [ -z "$GESSY_NO_LOGIN" ]; then
  cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$LABEL</string>
<key>ProgramArguments</key><array><string>$DEST/Contents/MacOS/Gessy</string></array>
<key>RunAtLoad</key><true/>
<key>ProcessType</key><string>Interactive</string>
</dict></plist>
PL
  launchctl bootstrap "gui/$UID" "$PLIST"
  echo "▸ Will start automatically at login"
else
  open "$DEST"
fi

if "$DEST/Contents/MacOS/Gessy" --check 2>/dev/null | grep -q "accessibility trusted: true"; then
  echo "▸ Accessibility permission already granted — nothing to do."
else
  echo "▸ One-time step: switch Gessy ON in Privacy & Security → Accessibility (opening it now)."
  echo "  (If Gessy is already listed, remove it with “−” and add it again, then it will stay granted across restarts and updates.)"
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" || true
fi
echo "✓ Done. Look for the hand icon in the menu bar → Settings…"
