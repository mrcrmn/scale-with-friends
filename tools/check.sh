#!/usr/bin/env bash
# Prüft das Projekt headless: Import, Start ohne Fehler, Unit-Tests, Netzwerk.
# Aufruf: tools/check.sh [--quick] [--parallel]
#   --quick     überspringt Netzwerk und Ablauf-Test
#   --parallel  dieselben Prüfungen gleichzeitig statt nacheinander
# CHECK_LOCK=<ordner> wartet, bis kein anderer Lauf mit demselben Ordner mehr läuft (höchstens 5 min).
# CHECK_PORT=<n> legt den ersten Port fest, der letzte ist n + 14 (mehrere Läufe zugleich), sonst zufällig.
# CHECK_SHARDS=<n> teilt große Testordner bei --parallel auf so viele Prozesse auf (Standard 5).
# CHECK_GB=<n> so viel Speicher dürfen die Prüfungen bei --parallel zusammen belegen. Standard: alles bis auf
#   7 GB für System und andere Programme. Mehr lagert Speicher aus, und dann reißen zufällige Tests ihre
#   Zeitgrenze. Dazu läuft höchstens ein Godot-Prozess je Kern.
# CHECK_SAVE=<name> gibt dem Ablauf-Test einen eigenen Spielstand (mehrere Läufe zugleich).
set -u
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
SAVE="${CHECK_SAVE:-_check}"
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
LOCKED=0
trap 'rm -rf "$TMP"; [ $LOCKED -eq 1 ] && rmdir "$CHECK_LOCK"' EXIT
if [ -n "${CHECK_LOCK:-}" ]; then
	for _ in $(seq 150); do
		if mkdir "$CHECK_LOCK" 2>/dev/null; then LOCKED=1; break; fi
		sleep 2
	done
fi
FAIL=0
QUICK=0
PARALLEL=0
for a in "$@"; do
	case "$a" in
		--quick) QUICK=1 ;;
		--parallel) PARALLEL=1 ;;
	esac
done
PORT="${CHECK_PORT:-$((25000 + RANDOM % 2000))}"
SHARDS="${CHECK_SHARDS:-5}"

CORES="$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 8)"
room() { # Speicher für die Prüfungen in 100 MB, mindestens Platz für ein Paar aus Host und Gast
	local gb
	gb="$(($(sysctl -n hw.memsize 2>/dev/null || awk '/MemTotal/ { printf "%.0f", $2 * 1024 }' /proc/meminfo 2>/dev/null || echo 17179869184) / 1073741824 - 7))"
	gb="${CHECK_GB:-$gb}"
	[ "$gb" -lt 4 ] && gb=4
	echo $((gb * 10))
}
ROOM="$(room)"

# Fehlerzeilen finden (GUT-Ausgaben und erwartete Warnungen ausgenommen)
errors_in() {
	grep -E "ERROR|SCRIPT ERROR|Parse Error|Failed to load|Invalid call|Invalid access" "$1" \
		| grep -v -E "^\s*\[(Passed|Failed)\]" || true
}

step() { printf "\n== %s\n" "$1"; }

# Jede Prüfung ist eine Funktion mit Exit-Code: nacheinander oder gleichzeitig aufrufbar.

check_start() {
	step "Headless-Start (Menü und Welt)"
	"$GODOT" --headless --path . --quit-after 240 >"$TMP/start.log" 2>&1
	"$GODOT" --headless --path . --quit-after 360 -- --offline >>"$TMP/start.log" 2>&1
	local e; e="$(errors_in "$TMP/start.log")"
	if [ -n "$e" ]; then echo "$e"; return 1; fi
	echo "ok"
}

# Passt world/bake/world.res noch zu Karte und Plänen? Ein fertiges Spiel verlässt sich darauf
check_bake() {
	step "Vorberechnete Welt nachrechnen"
	"$GODOT" --headless --path . -s tools/build_world.gd -- --check >"$TMP/bake.log" 2>&1
	local rc=$? e
	grep "^WELT" "$TMP/bake.log"
	e="$(errors_in "$TMP/bake.log")"
	if [ -n "$e" ]; then echo "$e"; return 1; fi
	return $rc
}

# $1 Name, dann die GUT-Optionen
check_gut() {
	local name="$1" log rc bad=0; shift
	log="$TMP/gut_${name// /_}.log"
	step "Unit-Tests (GUT, $name)"
	"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd "$@" -gexit >"$log" 2>&1
	rc=$?
	grep -E "^(Tests|Passing|Failing|Pending|Asserts|Time)|---- All tests passed|\[Failed\]|ERROR" "$log" | grep -v "gut_" | head -40
	if [ $rc -ne 0 ]; then echo "GUT Exit-Code $rc"; bad=1; fi
	# GUT überspringt Testskripte, die nicht laden, und endet trotzdem mit 0
	if grep -qE "Parse Error|Failed to load script" "$log"; then echo "Testskript lädt nicht"; bad=1; fi
	return $bad
}

# Host und Gast starten. $1 Name der Logs, $2 Port, $3 Stichwort, $4 Zusatz für den Host,
# $5 Worte im Log des Hosts, auf die der Gast mit dem Beitritt wartet
run_pair() {
	local name="$1" port="$2" mark="$3" extra="$4" hp hrc crc e bad=0
	"$GODOT" --headless --path . -- --host --port "$port" "--$(echo "$mark" | tr "A-Z" "a-z")" $extra >"$TMP/$name-host.log" 2>&1 &
	hp=$!
	sleep 1.5
	if [ -n "${5:-}" ]; then
		for _ in $(seq 1 120); do grep -q "$5" "$TMP/$name-host.log" && break; sleep 0.5; done
	fi
	"$GODOT" --headless --path . -- --join 127.0.0.1 --port "$port" "--$(echo "$mark" | tr "A-Z" "a-z")" >"$TMP/$name-client.log" 2>&1
	crc=$?
	wait $hp
	hrc=$?
	grep -h "$mark" "$TMP/$name-host.log" "$TMP/$name-client.log"
	e="$(errors_in "$TMP/$name-host.log")$(errors_in "$TMP/$name-client.log")"
	if [ -n "$e" ]; then echo "$e"; bad=1; fi
	if [ $hrc -ne 0 ] || [ $crc -ne 0 ]; then echo "$name fehlgeschlagen (host=$hrc client=$crc)"; bad=1; fi
	return $bad
}

check_smoke() {
	step "Netzwerk-Smoke-Test (Port $PORT)"
	run_pair Smoke "$PORT" SMOKE ""
}

check_board() {
	local e a b bad=0
	step "Whiteboard-Test: gleichzeitig malen und wischen, Beitritt, Spielstand (Port $((PORT + 2)))"
	run_pair Whiteboard "$((PORT + 2))" BOARDTEST "--save ${SAVE}_board" || bad=1
	"$GODOT" --headless --path . -- --offline --boardtest --load "${SAVE}_board" >"$TMP/board-load.log" 2>&1 || bad=1
	e="$(errors_in "$TMP/board-load.log")"
	if [ -n "$e" ]; then echo "$e"; bad=1; fi
	a="$(grep -h "BOARDTEST Summe" "$TMP/Whiteboard-host.log")"
	b="$(grep -h "BOARDTEST Summe" "$TMP/board-load.log")"
	if [ -n "$a" ] && [ "$a" = "$b" ]; then echo "Bild nach dem Neuladen gleich"; else echo "Bild nach dem Neuladen anders: '$a' / '$b'"; bad=1; fi
	return $bad
}

check_pitch() {
	step "Pitch & Guess: Beitritt mitten im Zug, Begriff bleibt geheim, altes Bild kommt zurück (Port $((PORT + 4)))"
	run_pair Pitch "$((PORT + 4))" PITCHTEST "" "warte auf den Gast"
}

check_fun() {
	local e a b bad=0
	step "Bar-Test: Tresen, Dart zu zweit, Beitritt, Spielstand (Port $((PORT + 3)))"
	run_pair Bar "$((PORT + 3))" BARTEST "--save ${SAVE}_bar" || bad=1
	"$GODOT" --headless --path . -- --offline --bartest --load "${SAVE}_bar" >"$TMP/bar-load.log" 2>&1 || bad=1
	e="$(errors_in "$TMP/bar-load.log")"
	if [ -n "$e" ]; then echo "$e"; bad=1; fi
	a="$(grep -h "BARTEST Bestmarken" "$TMP/Bar-host.log")"
	b="$(grep -h "BARTEST Bestmarken" "$TMP/bar-load.log")"
	if [ -n "$a" ] && [ "$a" = "$b" ]; then echo "Bestmarken nach dem Neuladen gleich"; else echo "Bestmarken nach dem Neuladen anders: '$a' / '$b'"; bad=1; fi
	return $bad
}

check_sleep() {
	step "Schlaf-Test: Sofa und Feldbett, Zeitraffer, Aufstehen, Stromausfall (Port $((PORT + 5)))"
	run_pair Schlaf-Test "$((PORT + 5))" SLEEPTEST ""
}

check_pool() {
	step "Billard-Test: Beitritt mitten im Stoß, gleiche Endpositionen, Revanche, Aussteigen (Port $((PORT + 6)))"
	run_pair Billard "$((PORT + 6))" POOLTEST ""
}

check_archery() {
	step "Bogenplatz-Test: Partie zu zweit, Beitritt, Rekorde, Aussteigen (Port $((PORT + 7)))"
	run_pair Bogenplatz "$((PORT + 7))" ARCHERYTEST ""
}

check_reactor() {
	step "Kraftwerk-Test: gemeinsam hochfahren, Beitritt mittendrin, Gast geht, Notabschaltung (Port $((PORT + 8)))"
	run_pair Kraftwerk "$((PORT + 8))" REACTORTEST "" "NET Host auf Port"
}

check_store() {
	step "Laden-Test: nehmen, Alarm an der Schranke, zurückstellen, zu zweit bezahlen (Port $((PORT + 9)))"
	run_pair Laden "$((PORT + 9))" STORETEST ""
}

check_curling() {
	step "Curling-Test: Koop und gegeneinander, Beitritt mitten im Rollen, gleiche Endpositionen (Port $((PORT + 10)))"
	run_pair Curling "$((PORT + 10))" CURLINGTEST ""
}

check_stack() {
	step "Turm-Test: gemeinsam und gegeneinander stapeln, Beitritt, Einsturz, Rekord (Port $((PORT + 11)))"
	run_pair Pfannkuchenturm "$((PORT + 11))" STACKTEST ""
}

check_pizza() {
	step "Pizza-Test: Tour holen, auf dem Schoß mitfahren, klingeln, abgeben, neu backen (Port $((PORT + 13)))"
	run_pair Pizza "$((PORT + 13))" PIZZATEST ""
}

check_fishing() {
	step "Angel-Test: Rute leihen, am Steg und im Boot fangen, Kescher halten, verkaufen (Port $((PORT + 14)))"
	run_pair Angeln "$((PORT + 14))" FISHINGTEST ""
}

check_taxi() {
	step "Robotaxi-Test: Pylon abziehen, Ring wegräumen, CAPTCHA zu zweit (Port $((PORT + 15)))"
	run_pair Robotaxi "$((PORT + 15))" TAXITEST ""
}

check_boats() {
	step "Boots-Test: zusammen fahren, Steuer übergeben, Ladung, Ruhen, Spielstand (Port $((PORT + 12)))"
	run_pair Boote "$((PORT + 12))" BOATTEST "" "festgezurrt"
}

check_flow() {
	local line e bad=0
	step "Ablauf-Test: Kiste, Tragen, Einbau, GPU, Seed-Runde (Port $((PORT + 1)))"
	run_pair Ablauf-Test "$((PORT + 1))" AUTOTEST "--save $SAVE" || bad=1

	step "Spielstand: Endstand des Ablauf-Tests laden"
	grep -h "^SAVE" "$TMP/Ablauf-Test-host.log"
	"$GODOT" --headless --path . --quit-after 300 -- --offline --load "$SAVE" >"$TMP/load.log" 2>&1
	line="$(grep -h "SAVE geladen" "$TMP/load.log")"
	echo "${line:-kein Spielstand geladen}"
	e="$(errors_in "$TMP/load.log")"
	if [ -n "$e" ]; then echo "$e"; bad=1; fi
	# Der Ablauf-Test baut einen Server ein: Er muss nach dem Laden im Rack und im Pool stecken
	if ! echo "$line" | grep -qE "[1-9][0-9]* Geräte im Rack, [1-9][0-9]* Server im Pool"; then
		echo "Spielstand fehlerhaft geladen"; bad=1
	fi
	return $bad
}

step "Import"
"$GODOT" --headless --path . --import >"$TMP/import.log" 2>&1
E="$(errors_in "$TMP/import.log")"
if [ -n "$E" ]; then echo "$E"; FAIL=1; else echo "ok"; fi
# Skripte kompilieren nicht: Die Spiel-Tests würden nur bis zu ihrer Zeitsperre hängen
if grep -qE "Parse Error|Compile Error" "$TMP/import.log"; then
	echo; echo "FEHLER GEFUNDEN (Skripte kompilieren nicht, Rest übersprungen)"; exit 1
fi

if [ $PARALLEL -eq 1 ]; then
	PIDS=()
	OUTS=()
	PROCS=()
	NEEDS=()
	fits() { # passen $1 Prozesse mit zusammen $2 mal 100 MB noch dazu?
		local i procs="$1" need="$2" alive
		alive=" $(jobs -rp | tr '\n' ' ') "
		for i in "${!PIDS[@]}"; do
			case "$alive" in *" ${PIDS[$i]} "*) procs=$((procs + PROCS[i])); need=$((need + NEEDS[i])) ;; esac
		done
		[ "$procs" -le "$CORES" ] && [ "$need" -le "$ROOM" ]
	}
	spawn() { # $1 Prozesse, $2 Speicher in 100 MB (gemessen), $3 Ausgabedatei, dann die Prüfung; wartet, bis Platz ist
		local procs="$1" need="$2" out="$TMP/$3.out"; shift 3
		while ! fits "$procs" "$need"; do sleep 0.3; done
		"$@" >"$out" 2>&1 &
		PIDS+=($!)
		OUTS+=("$out")
		PROCS+=("$procs")
		NEEDS+=("$need")
	}
	# Die längsten zuerst, dann füllen die kurzen die Lücken
	if [ $QUICK -eq 0 ]; then
		spawn 2 34 reactor check_reactor
		spawn 2 34 flow check_flow
	fi
	spawn 1 6 gut_ui check_gut ui -gdir=res://tests/unit/ui
	spawn 1 17 start check_start
	spawn 1 17 bake check_bake
	# Unit-Tests je Ordner in einem eigenen Prozess (GUT liest ohne -ginclude_subdirs nur den Ordner selbst)
	while IFS= read -r d; do
		if ls "$d"/test_*.gd >/dev/null 2>&1; then
			name="$(basename "$d")"
			[ "$name" = ui ] && continue
			need=6
			[ "$name" = unit ] && need=12          # lädt Gelände und Modelle
			if [ "$(ls "$d"/test_*.gd | wc -l)" -le 40 ]; then
				spawn 1 "$need" "gut_$name" check_gut "$name" "-gdir=res://$d"
			else
				# Große Ordner reihum auf mehrere Prozesse verteilen
				for s in $(seq 1 "$SHARDS"); do
					list="$(ls "$d"/test_*.gd | awk -v n="$SHARDS" -v s="$s" 'NR % n == s % n { printf "%sres://%s", (c++ ? "," : ""), $0 }')"
					spawn 1 "$need" "gut_${name}_$s" check_gut "$name $s von $SHARDS" "-gtest=$list"
				done
			fi
		fi
	done < <(find tests/unit -type d | sort)
	if [ $QUICK -eq 0 ]; then
		spawn 2 34 smoke check_smoke
		spawn 2 34 board check_board
		spawn 2 34 pitch check_pitch
		spawn 2 34 fun check_fun
		spawn 2 34 sleep check_sleep
		spawn 2 34 pool check_pool
		spawn 2 34 archery check_archery
		spawn 2 34 store check_store
		spawn 2 34 curling check_curling
		spawn 2 34 stack check_stack
		spawn 2 34 boats check_boats
		spawn 2 34 pizza check_pizza
		spawn 2 34 fishing check_fishing
		spawn 2 34 taxi check_taxi
	fi
	for i in "${!PIDS[@]}"; do
		wait "${PIDS[$i]}" || FAIL=1
		cat "${OUTS[$i]}"
	done
else
	check_start || FAIL=1
	check_bake || FAIL=1
	check_gut "alle" -gdir=res://tests/unit -ginclude_subdirs || FAIL=1
	if [ $QUICK -eq 0 ]; then
		check_smoke || FAIL=1
		check_flow || FAIL=1
		check_board || FAIL=1
		check_pitch || FAIL=1
		check_fun || FAIL=1
		check_sleep || FAIL=1
		check_pool || FAIL=1
		check_archery || FAIL=1
		check_curling || FAIL=1
		check_stack || FAIL=1
		check_reactor || FAIL=1
		check_store || FAIL=1
		check_boats || FAIL=1
		check_pizza || FAIL=1
		check_fishing || FAIL=1
		check_taxi || FAIL=1
	fi
fi

echo
if [ $FAIL -eq 0 ]; then echo "ALLES OK"; else echo "FEHLER GEFUNDEN"; fi
exit $FAIL
