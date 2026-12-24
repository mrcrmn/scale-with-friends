#!/usr/bin/env bash
# Baut das Spiel auf einem Linux-Rechner ohne Grafikkarte für Windows. Läuft in .github/workflows/windows-build.yml:
#   tools/cloud/setup.sh && tools/cloud/windows_build.sh [zieldatei]
# Übersetzte Shader liegen diesem Build nicht bei, dafür braucht es einen Windows-Rechner mit Grafikkarte
# (tools/export_windows.sh). Der erste Start übersetzt sie selbst und dauert deshalb länger.
# Neue Godot-Version: nach VERSION in setup.sh auch SHA512 hier ändern (Summe aus SHA512-SUMS.txt neben dem Download).
set -euo pipefail
cd "$(dirname "$0")/../.."

SHA512="1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307"
TEMPLATE="windows_release_x86_64.exe"
GODOT="${GODOT:-godot}"
OUT="${1:-build/windows/ScaleWithFriends.exe}"
NAME="$("$GODOT" --version | grep -oE '^[0-9.]+\.[a-z]+[0-9]*')"     # z. B. 4.8.stable
DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$NAME"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-$(echo "$NAME" | cut -d. -f1,2).tres"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Godot meldet Fehler im Export nicht immer über den Exit-Code, deshalb zählt auch jede Zeile mit ERROR
run() {
	local log="$TMP/$1.log" start=$SECONDS
	shift
	if ! "$GODOT" --headless --path . "$@" >"$log" 2>&1 || grep -q "ERROR" "$log"; then
		grep -A 3 "ERROR" "$log" || tail -n 40 "$log"
		echo "FEHL: godot $*" >&2
		exit 1
	fi
	echo "ok nach $((SECONDS - start)) s: godot $*"
}

# Das Paket mit den Vorlagen aller Plattformen ist 1,3 GB groß, gebraucht wird eine Datei daraus
if [ ! -f "$DIR/$TEMPLATE" ]; then
	VERSION="${NAME%.*}-${NAME##*.}"
	curl -fsSL --retry 3 -o "$TMP/templates.tpz" \
		"https://github.com/godotengine/godot/releases/download/$VERSION/Godot_v${VERSION}_export_templates.tpz"
	echo "$SHA512  $TMP/templates.tpz" | sha512sum -c --quiet
	mkdir -p "$DIR"
	unzip -q -j -o "$TMP/templates.tpz" "templates/$TEMPLATE" templates/version.txt -d "$DIR"
	rm "$TMP/templates.tpz"
	echo "Exportvorlage für $NAME geladen"
fi

# Ohne diese Einstellung meldet die Werkzeugleiste von Terrain3D in einem frischen Profil beim Import einen Fehler
if [ ! -f "$CONF" ]; then
	mkdir -p "$(dirname "$CONF")"
	printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\ninterface/editor/display_scale = 2\n' >"$CONF"
fi

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT" "${OUT%.exe}.pck"
run import --import
run export --export-release "Windows" "$OUT"

# Das Spiel, seine Daten und die Bibliotheken von Steam und Terrain3D
for file in "$OUT" "${OUT%.exe}.pck" "$(dirname "$OUT")"/{steam_api64,libgodotsteam.windows.template_release.x86_64,libterrain.windows.release.x86_64}.dll; do
	[ -s "$file" ] || { echo "FEHL: $file fehlt im Build" >&2; exit 1; }
done
ls -l "$(dirname "$OUT")"
