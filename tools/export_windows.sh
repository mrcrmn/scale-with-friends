#!/usr/bin/env bash
# Windows-Testbuild mit übersetzten Shadern, damit schon der erste Start schnell ist. Nur unter Windows (Git Bash):
#   GODOT=/c/…/Godot_v4.8-stable_win64_console.exe tools/export_windows.sh [zieldatei]
# Baut das Spiel, startet es an ein paar Orten in einem eigenen Nutzerordner, sammelt die Shader ein, die Godot dabei
# für D3D12 übersetzt (build/shader_cache/, nicht im Repo), und baut es damit noch einmal (addons/shader_ship/).
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build/windows/ScaleWithFriends.exe}"
CACHE=build/shader_cache HOME_DIR=build/shader_run
mkdir -p "$(dirname "$OUT")"

pack() { "$GODOT" --headless --path . --export-release "Windows" "$OUT" 2>&1 | grep -E "ERROR|SHADER" || true; [ -f "$OUT" ]; }

# Orte und Zustände mit möglichst verschiedenen Shadern: Garage, Bar, Stadt bei Nacht im Sturm, Rechenzentrum, Kraftwerk, Wasser
TOUR=(
	"--time 12"
	"--bar --time 20"
	"--spawn 14,21.2,207,180 --time 22 --weather storm"
	"--datacenter 1 --spawn -430,12.2,-478,15 --time 12"
	"--power-station running --spawn -378,12.2,-580,90 --time 21"
	"--renewables run --spawn 575,32.2,-508,-90 --time 17"
)

rm -rf "$CACHE" "$HOME_DIR"
pack
mkdir -p "$HOME_DIR"
RUN_HOME="$(cygpath -w "$PWD/$HOME_DIR")"
for stop in "${TOUR[@]}"; do
	# shellcheck disable=SC2086
	APPDATA="$RUN_HOME" timeout 90 "$OUT" -- --no-steam --no-intro --offline --size 1280,720 --pos 40,40 --perf 3 $stop > "$HOME_DIR/lauf.log" 2>&1 \
		|| { echo "FEHL: Probelauf „$stop“, siehe $HOME_DIR/lauf.log"; exit 1; }
	echo "Probelauf „$stop“: $(find "$HOME_DIR" -name '*.d3d12.cache' | wc -l) Shader"
done
cp -r "$(find "$HOME_DIR" -type d -name shader_cache | head -1)" "$CACHE"
pack
rm -rf "$HOME_DIR"
echo "Fertig: $OUT"
