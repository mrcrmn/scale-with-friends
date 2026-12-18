#!/usr/bin/env bash
# Startet zwei lokale Instanzen: Host links, Gast rechts.
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.."
"$GODOT" --path . -- --host --name Hosti --pos 0,40 --size 960,600 "$@" &
sleep 1.5
"$GODOT" --path . -- --join 127.0.0.1 --name Gasti --pos 970,40 --size 960,600 "$@" &
wait
