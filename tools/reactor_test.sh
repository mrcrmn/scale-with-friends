#!/usr/bin/env bash
# Netzwerktest zum Hochfahren des Kernkraftwerks: Host und Gast als Bots, vierfache Geschwindigkeit
# (Beitritt mitten im Versuch, gemeinsamer Start, Gast geht, Spielstand, Notabschaltung). Dauert gut eine Minute.
# Aufruf: tools/reactor_test.sh [port]
set -u
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.."
PORT="${1:-$((27000 + RANDOM % 2000))}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
"$GODOT" --headless --path . -- --host --port "$PORT" --reactor-test >"$TMP/host.log" 2>&1 &
HP=$!
sleep 1.5
"$GODOT" --headless --path . -- --join 127.0.0.1 --port "$PORT" --reactor-test >"$TMP/client.log" 2>&1
CRC=$?
wait $HP
HRC=$?
grep -h REACTORTEST "$TMP/host.log" "$TMP/client.log"
E="$(grep -hE "ERROR|Parse Error|Invalid call|Invalid access" "$TMP/host.log" "$TMP/client.log")"
if [ -n "$E" ]; then echo "$E"; grep -hE -A3 "ERROR" "$TMP/host.log" "$TMP/client.log" | head -40; fi
if [ $HRC -ne 0 ] || [ $CRC -ne 0 ] || [ -n "$E" ]; then echo "FEHLER (host=$HRC client=$CRC)"; exit 1; fi
echo "ok"
