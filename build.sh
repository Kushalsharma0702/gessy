#!/bin/zsh
# Builds Gessy.app (menu-bar agent) next to this script.
set -e
cd "$(dirname "$0")"
APP=Gessy.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
swiftc -Osize -wmo -swift-version 5 Sources/*.swift -o "$APP/Contents/MacOS/Gessy"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Gessy</string>
<key>CFBundleIdentifier</key><string>local.gessy</string>
<key>CFBundleExecutable</key><string>Gessy</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSUIElement</key><true/>
</dict></plist>
PL
strip -x "$APP/Contents/MacOS/Gessy"
# Sign with a stable local identity so the Accessibility permission survives rebuilds/restarts.
if ./sign-identity.sh && codesign --force --sign "Gessy Local Signing" "$APP" 2>/dev/null; then
  echo "Signed with stable identity 'Gessy Local Signing'"
else
  echo "WARNING: could not use a stable signing identity; falling back to ad-hoc (macOS will re-ask for permission after each rebuild)"
  codesign --force --sign - "$APP"
fi
echo "Built $APP — run: open $APP"
