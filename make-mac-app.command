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
    case "$(ps -o command= -p "$pid")" in *app.py*|*"Video Studio.app/Contents/MacOS/"*) ;; *) stop "Another program uses port $PORT, so nothing was changed." ;; esac
  done
  for sig in TERM KILL; do
    [ -z "$(holders)" ] && break
    echo "Closing Video Studio..."; kill -$sig $(holders)
    for _ in 1 2 3 4 5 6 7 8; do [ -z "$(holders)" ] && break; sleep 0.5; done
  done
  [ -z "$(holders)" ] || stop "Video Studio did not close, and nothing was changed. Quit it with Cmd+Q and try again."

  [ -w "$APPS" ] || { APPS="$HOME/Applications"; mkdir -p "$APPS"; }
  app="$APPS/Video Studio.app"; run="$app/Contents/MacOS/VideoStudio"; mkdir -p logs
  if [ -e "$app" ] && ! /usr/bin/grep -q "local.videostudio.app" "$app/Contents/Info.plist" 2>/dev/null; then
    stop "Another app called Video Studio is already in $APPS, so it was left alone."
  fi
  for how in one-program helper terminal; do  # the best way first; each next one only if macOS refuses the one before
    build "$how" || continue
    opens && { echo; echo "Done. Video Studio is open, and it is in $APPS. You can close this window."; exit 0; }
    [ $? = 2 ] && stop "Video Studio has not opened yet. If macOS is asking for access, click Allow. If nothing shows, send the last lines above."
    echo "That way did not work here. Trying another..."
  done
  tail -n 15 logs/mac-app.log
  stop "Video Studio did not open. Nothing in your videos changed. Send a picture of this window."
}

build() {  # one-program: Python inside the icon's own program. helper: a small script that stays open beside Python. terminal: start.command
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" || stop "The app could not be saved in $APPS."
  cp ui/icon.icns "$app/Contents/Resources/icon.icns"
  printf '%s\n' "$here" > "$app/Contents/Resources/folder.txt"
  hidden=false; [ "$1" = one-program ] || hidden=true  # a script has no window of its own: without this its icon bounces for ever
  plist "$hidden" > "$app/Contents/Info.plist"
  case "$1" in
    one-program)
      [ "$(uname)" = Darwin ] && ! xcode-select -p >/dev/null 2>&1 && return 1  # no compiler here (Homebrew normally brings it)
      .venv/bin/python -c 'import os, sysconfig as s
g = lambda n: s.get_config_var(n) or ""
found = [p for d in (g("PYTHONFRAMEWORKPREFIX"), g("LIBDIR")) if d for p in [os.path.join(d, g("LDLIBRARY"))] if os.path.isfile(p)]
print(found[0]) if found else exit(1)' > "$app/Contents/Resources/python.txt" || return 1
      cc -O1 -o "$run" tools/mac_app.c 2>> logs/mac-app.log || return 1 ;;
    helper)
      { echo '#!/bin/bash'; echo 'export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH" LANG="${LANG:-en_US.UTF-8}"'
        echo "cd \"$here\" || exit 1"; echo '.venv/bin/python app.py < /dev/null >> logs/mac-app.log 2>&1 &'; echo 'wait'; } > "$run" ;;
    terminal)
      { echo '#!/bin/bash'; echo "exec open -a Terminal \"$here/start.command\""; } > "$run" ;;
  esac
  chmod +x "$run"
  codesign --force --sign - "$app" 2>/dev/null
  for what in SystemPolicyDownloadsFolder SystemPolicyDocumentsFolder SystemPolicyDesktopFolder; do
    tccutil reset "$what" local.videostudio.app >/dev/null 2>&1  # this app's own old answer only: macOS asks again for the new build
  done
  return 0
}

opens() {  # 0: it answers. 1: it closed. 2: still waiting, probably for the user's Allow
  echo "Opening Video Studio. If macOS asks for access to a folder, click Allow."
  open "$app"; gone=0
  for _ in $(seq "${VS_WAIT:-120}"); do
    sleep 1
    curl -s -m 2 --noproxy 127.0.0.1 "http://127.0.0.1:$PORT/api/state" 2>/dev/null | /usr/bin/grep -q '"version"' && return 0
    if pgrep -f "$run" >/dev/null || [ "$how" = terminal ]; then gone=0; else gone=$((gone + 1)); fi
    [ "$gone" -ge 5 ] && return 1
  done
  return 2
}

plist() {
  cat <<PL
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
  <key>LSUIElement</key><$1/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSDownloadsFolderUsageDescription</key><string>Your Video Studio folder, with your videos, is in Downloads.</string>
  <key>NSDocumentsFolderUsageDescription</key><string>Video Studio reads and saves your videos here.</string>
  <key>NSDesktopFolderUsageDescription</key><string>Video Studio reads and saves your videos here.</string>
  <key>LSArchitecturePriority</key><array><string>arm64</string><string>x86_64</string></array>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/><key>NSAllowsArbitraryLoads</key><true/></dict>
</dict></plist>
PL
}
main "$@"; exit
