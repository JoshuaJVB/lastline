#!/bin/sh
# Recompiles shaders/tide.glsl. Needed after every edit to it: a plain run silently uses the old compiled version.
cd "$(dirname "$0")/.." && "$HOME/Coding/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import 2>&1 | grep -iE "error|reimport.*glsl"
