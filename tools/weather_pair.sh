#!/usr/bin/env bash
# Prüft das Wetter mit zwei Spielern: gleiches Wetter, spätes Beitreten, Speichern und Laden.
# Aufruf: tools/weather_pair.sh [port] [lage]   (ohne Lage: Wetter aus dem Startwert)
set -u
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.."
PORT="${1:-25500}"
HOLD="${2:-}"
SAVE="_wetterpaar"
TMP="$(mktemp -d)"
STOP="$(cygpath -m "$TMP/stop" 2>/dev/null || echo "$TMP/stop")"   # Godot unter Windows braucht den Laufwerkspfad
trap 'rm -rf "$TMP"' EXIT
run() { local log="$1"; shift; "$GODOT" --headless --path . -s tools/weather_pair.gd -- --no-steam --no-traffic "$@" >"$TMP/$log.log" 2>&1; }

run host --host --port "$PORT" --time 15 --save "$SAVE" ${HOLD:+--weather "$HOLD"} --until "$STOP" &
H=$!
sleep 2
run early --join 127.0.0.1 --port "$PORT" --for 15
run late --join 127.0.0.1 --port "$PORT" --for 15
touch "$TMP/stop"
wait $H
run load --offline --load "$SAVE" --for 4

# Zeilen mit fast gleicher Spielstunde vergleichen
compare() {
	awk -v name="$1" '
		function part(s, k,   a) { match(s, k "=[^ ]*"); return substr(s, RSTART + length(k) + 1, RLENGTH - length(k) - 1) }
		/^PAAR/ { if (FNR == NR) { t[++n] = part($0, "t"); line[n] = $0; next }
			m = part($0, "t"); best = 1
			for (i = 2; i <= n; i++) if ((t[i]-m)^2 < (t[best]-m)^2) best = i
			gap = t[best] - m; if (gap < 0) gap = -gap
			if (gap > 0.06) next
			seen++
			for (k = split("seed plan", exact, " "); k > 0; k--) if (part(line[best], exact[k]) != part($0, exact[k])) bad++
			for (k = split("regen wolken nass pfuetzen", near, " "); k > 0; k--) { d = part(line[best], near[k]) - part($0, near[k]); if (d < 0) d = -d; if (d > worst) worst = d; if (d > 0.12) bad++ }
		}
		END { printf "%-8s %d Vergleiche, größte Abweichung %.3f, %s\n", name, seen, worst, (seen > 0 && !bad) ? "gleich" : "ANDERS"; exit !(seen > 0 && !bad) }' "$TMP/host.log" "$TMP/$2.log"
}
FAIL=0
compare "Gast" early || FAIL=1
compare "Später" late || FAIL=1
a="$(grep -h '^PAAR' "$TMP/host.log" | tail -1)"; b="$(grep -h '^PAAR' "$TMP/load.log" | head -1)"
echo "Ende     $a"; echo "Geladen  $b"
if [ -z "$HOLD" ] && [ "$(echo "$a" | grep -o 'seed=.*plan=[0-9]*')" != "$(echo "$b" | grep -o 'seed=.*plan=[0-9]*')" ]; then echo "Spielstand: ANDERS"; FAIL=1; fi
if grep -hE "SCRIPT ERROR|ERROR:" "$TMP"/*.log | sort | uniq -c | head -5 | grep .; then FAIL=1; fi
[ $FAIL -eq 0 ] && echo "WETTERPAAR OK" || echo "WETTERPAAR FEHLER"
exit $FAIL
