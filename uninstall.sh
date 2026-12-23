#!/bin/bash
# Removes Gessy and its login item (keeps your config at ~/.config/gessy).
launchctl bootout "gui/$UID/local.gessy" 2>/dev/null || true
pkill -x Gessy 2>/dev/null || true
rm -rf "$HOME/Applications/Gessy.app" "$HOME/Library/LaunchAgents/local.gessy.plist"
echo "✓ Gessy removed. (Config kept: ~/.config/gessy — delete it too if you like.)"
