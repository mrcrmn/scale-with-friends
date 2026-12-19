#!/usr/bin/env bash
# Prüft das Projekt headless: Import, Start ohne Fehler, Unit-Tests, Netzwerk.
# Aufruf: tools/check.sh [--quick]   (--quick überspringt Netzwerk und Ablauf-Test)
set -u
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FAIL=0

# Fehlerzeilen finden (GUT-Ausgaben und erwartete Warnungen ausgenommen)
errors_in() {
	grep -E "ERROR|SCRIPT ERROR|Parse Error|Failed to load|Invalid call|Invalid access" "$1" \
		| grep -v -E "^\s*\[(Passed|Failed)\]" || true
}

step() { printf "\n== %s\n" "$1"; }

step "Import"
"$GODOT" --headless --path . --import >"$TMP/import.log" 2>&1
E="$(errors_in "$TMP/import.log")"
if [ -n "$E" ]; then echo "$E"; FAIL=1; else echo "ok"; fi
# Skripte kompilieren nicht: Die Spiel-Tests würden nur bis zu ihrer Zeitsperre hängen
if grep -qE "Parse Error|Compile Error" "$TMP/import.log"; then
	echo; echo "FEHLER GEFUNDEN (Skripte kompilieren nicht, Rest übersprungen)"; exit 1
fi

step "Headless-Start (Menü und Welt)"
"$GODOT" --headless --path . --quit-after 240 >"$TMP/start.log" 2>&1
"$GODOT" --headless --path . --quit-after 360 -- --offline >>"$TMP/start.log" 2>&1
E="$(errors_in "$TMP/start.log")"
if [ -n "$E" ]; then echo "$E"; FAIL=1; else echo "ok"; fi

step "Unit-Tests (GUT)"
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit >"$TMP/gut.log" 2>&1
GUT_RC=$?
grep -E "^(Tests|Passing|Failing|Pending|Asserts|Time)|---- All tests passed|\[Failed\]|ERROR" "$TMP/gut.log" | grep -v "gut_" | head -40
if [ $GUT_RC -ne 0 ]; then echo "GUT Exit-Code $GUT_RC"; FAIL=1; fi
# GUT überspringt Testskripte, die nicht laden, und endet trotzdem mit 0
if grep -qE "Parse Error|Failed to load script" "$TMP/gut.log"; then echo "Testskript lädt nicht"; FAIL=1; fi

if [ "${1:-}" != "--quick" ]; then
	PORT=$((25000 + RANDOM % 2000))
	step "Netzwerk-Smoke-Test (Port $PORT)"
	"$GODOT" --headless --path . -- --host --port $PORT --smoke >"$TMP/host.log" 2>&1 &
	HP=$!
	sleep 1.5
	"$GODOT" --headless --path . -- --join 127.0.0.1 --port $PORT --smoke >"$TMP/client.log" 2>&1
	CRC=$?
	wait $HP
	HRC=$?
	grep -h "SMOKE" "$TMP/host.log" "$TMP/client.log"
	E="$(errors_in "$TMP/host.log")$(errors_in "$TMP/client.log")"
	if [ -n "$E" ]; then echo "$E"; FAIL=1; fi
	if [ $HRC -ne 0 ] || [ $CRC -ne 0 ]; then echo "Smoke fehlgeschlagen (host=$HRC client=$CRC)"; FAIL=1; fi

	PORT=$((PORT + 1))
	step "Ablauf-Test: Kiste, Tragen, Einbau, GPU, Seed-Runde (Port $PORT)"
	"$GODOT" --headless --path . -- --host --port $PORT --autotest --save _check >"$TMP/ahost.log" 2>&1 &
	HP=$!
	sleep 1.5
	"$GODOT" --headless --path . -- --join 127.0.0.1 --port $PORT --autotest >"$TMP/aclient.log" 2>&1
	CRC=$?
	wait $HP
	HRC=$?
	grep -h "AUTOTEST" "$TMP/ahost.log" "$TMP/aclient.log"
	E="$(errors_in "$TMP/ahost.log")$(errors_in "$TMP/aclient.log")"
	if [ -n "$E" ]; then echo "$E"; FAIL=1; fi
	if [ $HRC -ne 0 ] || [ $CRC -ne 0 ]; then echo "Ablauf-Test fehlgeschlagen (host=$HRC client=$CRC)"; FAIL=1; fi

	step "Spielstand: Endstand des Ablauf-Tests laden"
	grep -h "^SAVE" "$TMP/ahost.log"
	"$GODOT" --headless --path . --quit-after 300 -- --offline --load _check >"$TMP/load.log" 2>&1
	LINE="$(grep -h "SAVE geladen" "$TMP/load.log")"
	echo "${LINE:-kein Spielstand geladen}"
	E="$(errors_in "$TMP/load.log")"
	if [ -n "$E" ]; then echo "$E"; FAIL=1; fi
	# Der Ablauf-Test baut einen Server ein: Er muss nach dem Laden im Rack und im Pool stecken
	if ! echo "$LINE" | grep -qE "[1-9][0-9]* Geräte im Rack, [1-9][0-9]* Server im Pool"; then
		echo "Spielstand fehlerhaft geladen"; FAIL=1
	fi
fi

echo
if [ $FAIL -eq 0 ]; then echo "ALLES OK"; else echo "FEHLER GEFUNDEN"; fi
exit $FAIL
