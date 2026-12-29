#!/usr/bin/env bash
# Double-click on a Mac: closes Video Studio, gets our newest version, and opens it again. Channels, videos and settings are not in the download, so they stay.
URL="${VS_UPDATE_URL:-https://codeload.github.com/kurtpopenai-tech/video-studio/tar.gz/refs/heads/kurt-improvements}"
PORT="${VS_PORT:-8765}"
stop() { stty sane 2>/dev/null; echo; read -r -p "$1 Press Return to close." _; exit 1; }
main() {  # a function: bash has read it all before the download replaces this file
  cd "$(dirname "$0")" || exit 1
  [ -f app.py ] && [ -d studio ] || stop "This file must stay in the Video Studio folder."
  tmp="$(mktemp -d)" || stop "Could not make a temporary folder."
  trap 'rm -rf "$tmp"' EXIT
  echo "Getting the newest version..."
  curl -fsSL "$URL" -o "$tmp/new.tgz" && tar tzf "$tmp/new.tgz" > /dev/null || stop "The download did not work, and nothing was changed. Check the internet and try again."
  holders() { lsof -ti "tcp:$PORT" -sTCP:LISTEN; }
  for pid in $(holders); do  # only Video Studio, never another program on the same port
    case "$(ps -o command= -p "$pid")" in *app.py*|*"Video Studio.app/Contents/MacOS/"*) ;; *) stop "Another program uses port $PORT, so nothing was changed." ;; esac
  done
  for sig in TERM KILL; do  # a frozen copy ignores the first
    [ -z "$(holders)" ] && break
    echo "Closing Video Studio..."; kill -$sig $(holders)
    for _ in 1 2 3 4 5 6 7 8; do [ -z "$(holders)" ] && break; sleep 0.5; done
  done
  [ -z "$(holders)" ] || stop "Video Studio did not close, and nothing was changed. Quit it with Cmd+Q and try again."
  tar xzf "$tmp/new.tgz" --strip-components=1 || stop "The update could not be saved: see above."
  rm -rf "$tmp"
  echo "Updated. Opening Video Studio..."
  for app in "/Applications/Video Studio.app" "$HOME/Applications/Video Studio.app"; do
    [ -d "$app" ] && [ "$(cat "$app/Contents/Resources/folder.txt" 2>/dev/null)" = "$(pwd -P)" ] && { open "$app"; echo "Done. You can close this window."; exit 0; }
  done
  exec ./start.command "$@"
}
main "$@"; exit
