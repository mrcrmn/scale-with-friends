#!/usr/bin/env bash
# Netzwerktest zum Hochfahren des Kernkraftwerks: Host und Gast als Bots, vierfache Geschwindigkeit
# (Beitritt mitten im Versuch, gemeinsamer Start, Gast geht, Spielstand, Notabschaltung). Dauert gut eine Minute.
# Aufruf: tools/reactor_test.sh [port]
set -u
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.."
PORT="${1:-$((27000 + RANDOM % 2000))}"
TMP="$(mktemp -d)"
"$GODOT" --headless --path . -- --host --port "$PORT" --reactor-test >"$TMP/host.log" 2>&1 &
HP=$!
CP=""
trap 'kill $HP $CP 2>/dev/null; rm -rf "$TMP"' EXIT
# Erst beitreten, wenn der Host den Port offen hat
for _ in $(seq 1 120); do
	grep -q "NET Host auf Port" "$TMP/host.log" && break
	kill -0 $HP 2>/dev/null || break
	sleep 0.5
done
join() {
	"$GODOT" --headless --path . -- --join 127.0.0.1 --port "$PORT" --reactor-test >"$TMP/client.log" 2>&1 &
	CP=$!
}
join
# Auf einem ausgelasteten Rechner antwortet der Host anfangs zu langsam: dann noch einmal anklopfen
for _ in $(seq 1 5); do
	for _ in $(seq 1 60); do
		grep -q "Could not connect\|WORLD bereit" "$TMP/client.log" && break
		kill -0 $CP 2>/dev/null || break
		sleep 0.5
	done
	grep -q "Could not connect" "$TMP/client.log" || break
	kill $CP 2>/dev/null
	join
done
wait $HP
HRC=$?
# Ohne Host hört auch der Gast auf; hängt er im Menü fest, wird er beendet
CRC=1
for _ in $(seq 1 40); do
	if ! kill -0 $CP 2>/dev/null; then
		wait $CP
		CRC=$?
		break
	fi
	sleep 0.5
done
grep -h REACTORTEST "$TMP/host.log" "$TMP/client.log"
E="$(grep -hE "ERROR|Parse Error|Invalid call|Invalid access" "$TMP/host.log" "$TMP/client.log")"
if [ -n "$E" ]; then grep -hE -A6 "ERROR" "$TMP/host.log" "$TMP/client.log" | head -60; fi
if [ $HRC -ne 0 ] || [ $CRC -ne 0 ] || [ -n "$E" ]; then
	echo "FEHLER (host=$HRC client=$CRC)"
	echo "-- Host"; tail -n 12 "$TMP/host.log"
	echo "-- Gast"; tail -n 12 "$TMP/client.log"
	exit 1
fi
echo "ok"
