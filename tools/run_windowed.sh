#!/bin/sh
# Windowed automated run that never takes focus and is muted (pattern from lanemech/godot):
#   sh tools/run_windowed.sh <log> [godot args...] -- [user args]
# Writes override.cfg (no_focus at window creation) for the run only, then removes it.
# Kills the run at once on a GDScript parse error (Godot hangs instead of exiting).
cd "$(dirname "$0")/.."
G="$HOME/Coding/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
LOG=$1; shift
mkdir -p "$(dirname "$LOG")"
printf '[display]\n\nwindow/size/no_focus=true\n' > override.cfg
trap 'rm -f override.cfg' EXIT
timeout ${TIMEOUT:-120} "$G" --path . --audio-driver Dummy --resolution 1280x720 --position 40,40 "$@" > "$LOG" 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null; do
  if grep -q "Parse Error\|Compile Error" "$LOG"; then echo "parse error, killing"; kill $PID; break; fi
  sleep 1
done
wait $PID
echo "exit=$?"
grep -E "SCRIPT ERROR|^ERROR|Parse Error|WARNING" "$LOG" | grep -v "Unreferenced static string" | head -20 || true
