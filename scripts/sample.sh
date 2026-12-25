#!/bin/bash
# Runs a copy of the island with a made-up song, for checking the look without touching real music.
#   sample.sh start   build, pause the installed app, run the copy
#   sample.sh stop    close the copy, restore the settings and the installed app
set -euo pipefail
cd "$(dirname "$0")/.."

id="dev.faw7an.island"
installed="/Applications/Island.app"
folder="$PWD/build/sample"
app="$folder/Island.app"
saved="$folder/settings.plist" # both copies share one set of settings

quit() { pkill -f "^$1/Contents/MacOS/Island" || true; }

case "${1:-}" in
start)
    ./scripts/bundle.sh
    quit "$app"
    mkdir -p "$folder"
    [ -f "$saved" ] || defaults export "$id" "$saved"
    rm -rf "$app"
    ditto build/Island.app "$app"
    cat > "$app/Contents/Resources/nowplaying.js" <<'JS'
ObjC.import('Foundation')
function run() {
  const song = { title: 'Sean Paul - Give It Up To Me', artist: 'x', bundleID: 'org.mozilla.firefox', rate: 1, elapsed: 61, duration: 239 }
  $.NSFileHandle.fileHandleWithStandardOutput.writeData($(JSON.stringify(song) + '\n').dataUsingEncoding($.NSUTF8StringEncoding))
  while (Number($.NSFileHandle.fileHandleWithStandardInput.availableData.length) > 0) {} // buttons do nothing
}
JS
    identity="$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')"
    codesign --force --options runtime --sign "${identity:--}" "$app"
    quit "$installed"
    sleep 1
    open -g "$app"
    echo "Sample running. Finish with: ./scripts/sample.sh stop"
    ;;
stop)
    quit "$app"
    sleep 1
    if [ -f "$saved" ]; then
        defaults delete "$id" 2>/dev/null || true
        defaults import "$id" "$saved"
    fi
    rm -rf "$folder"
    if [ -d "$installed" ]; then open -g "$installed"; fi
    echo "Sample closed, settings restored."
    ;;
*)
    echo "usage: sample.sh start|stop" >&2
    exit 1
    ;;
esac
