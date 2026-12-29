#!/usr/bin/env bash
# Double-click on a Mac: puts "Video Studio" in Applications, so it opens without Terminal.
# This folder stays where it is and holds the videos, channels and settings. Move it first if you want it elsewhere; after a later move, double-click this again.
PORT="${VS_PORT:-8765}"
APPS="${VS_APPS:-/Applications}"
stop() { stty sane 2>/dev/null; echo; read -r -p "$1 Press Return to close." _; exit 1; }
holders() { lsof -ti "tcp:$PORT" -sTCP:LISTEN; }
main() {
  cd "$(dirname "$0")" && here="$(pwd -P)" || exit 1
  [ -f app.py ] && [ -d studio ] || stop "This file must stay in the Video Studio folder."
  case "$here" in *[\"\$\`\\]*) stop "The folder's path has a character the app cannot use (a quote, \$, \` or \\). Rename it and try again." ;; esac
  [ -x .venv/bin/python ] && [ -x start.sh ] || stop "Open the app once with start.command first, so it installs its parts."
  for pid in $(holders); do
    case "$(ps -o command= -p "$pid")" in *app.py*) ;; *) stop "Another program uses port $PORT, so nothing was changed." ;; esac
  done
  for sig in TERM KILL; do
    [ -z "$(holders)" ] && break
    echo "Closing Video Studio..."; kill -$sig $(holders)
    for _ in 1 2 3 4 5 6 7 8; do [ -z "$(holders)" ] && break; sleep 0.5; done
  done
  [ -z "$(holders)" ] || stop "Video Studio did not close, and nothing was changed. Quit it with Cmd+Q and try again."

  [ -w "$APPS" ] || { APPS="$HOME/Applications"; mkdir -p "$APPS"; }
  app="$APPS/Video Studio.app"
  [ -e "$app" ] && ! /usr/bin/grep -q "app.py" "$app/Contents/MacOS/VideoStudio" 2>/dev/null && stop "Another app called Video Studio is already in $APPS, so it was left alone."
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" logs || stop "The app could not be saved in $APPS."
  cp ui/icon.icns "$app/Contents/Resources/icon.icns"
  cat > "$app/Contents/Info.plist" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Video Studio</string>
  <key>CFBundleDisplayName</key><string>Video Studio</string>
  <key>CFBundleIdentifier</key><string>local.videostudio.app</string>
  <key>CFBundleExecutable</key><string>VideoStudio</string>
  <key>CFBundleIconFile</key><string>icon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSDownloadsFolderUsageDescription</key><string>Your Video Studio folder, with your videos, is in Downloads.</string>
  <key>NSDocumentsFolderUsageDescription</key><string>Video Studio reads and saves your videos here.</string>
  <key>NSDesktopFolderUsageDescription</key><string>Video Studio reads and saves your videos here.</string>
  <key>LSArchitecturePriority</key><array><string>arm64</string><string>x86_64</string></array>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/><key>NSAllowsArbitraryLoads</key><true/></dict>
</dict></plist>
PL
  cat > "$app/Contents/MacOS/VideoStudio" <<SH
#!/bin/bash
export PATH="/opt/homebrew/bin:/usr/local/bin:\$HOME/.local/bin:\$PATH" LANG="\${LANG:-en_US.UTF-8}"
cd "$here" 2>/dev/null || { osascript -e 'display alert "Video Studio" message "Its folder was moved, or this app may not read it. If you moved it, open that folder and double-click make-mac-app.command."'; exit 1; }
exec .venv/bin/python app.py < /dev/null >> logs/mac-app.log 2>&1
SH
  chmod +x "$app/Contents/MacOS/VideoStudio"
  codesign --force --sign - "$app" 2>/dev/null
  echo; echo "Done. Video Studio is in $APPS. Opening it now; you can close this window."
  open "$app"
}
main "$@"; exit
