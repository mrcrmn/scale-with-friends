#!/usr/bin/env bash
# Richtet eine Cloud-Umgebung für das Spiel ein (Ubuntu 24.04, x86_64): Godot, Xvfb und Software-Vulkan.
# Den ganzen Text auf claude.ai/code in der Umgebung unter „Setup script“ eintragen; er braucht das Repository nicht.
# tools/cloud/session_start.sh ruft das Skript bei jedem Start auf. Ist alles da, endet es sofort.
# Neue Godot-Version: VERSION und SHA512 ändern (Summe aus SHA512-SUMS.txt neben dem Download), dazu SHA512 in
# windows_build.sh für die Exportvorlagen.
set -euo pipefail

VERSION="4.8-stable"
SHA512="3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b"
NAME="Godot_v${VERSION}_linux.x86_64"
DIR="/opt/godot"

if [ -x "$DIR/$NAME" ] && [ "$(readlink /usr/local/bin/godot)" = "$DIR/$NAME" ] && command -v Xvfb >/dev/null; then
	exit 0
fi
if [ "$(uname -s)-$(uname -m)" != "Linux-x86_64" ]; then
	echo "Nur für Linux x86_64: Terrain3D und GodotSteam liegen für andere Linux-Rechner nicht bei" >&2
	exit 1
fi

as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

packages() {
	export DEBIAN_FRONTEND=noninteractive
	as_root apt-get update -qq || true          # eine gestörte fremde Quelle soll nicht alles aufhalten
	as_root apt-get install -y -qq --no-install-recommends ca-certificates curl unzip xvfb xauth \
		libfontconfig1 libvulkan1 mesa-vulkan-drivers libgl1 libegl1 libx11-6 libxcursor1 libxinerama1 \
		libxi6 libxrandr2 libxext6 libxkbcommon0 libdbus-1-3 libasound2t64 libpulse0 libudev1 >/dev/null
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
packages
curl -fsSL --retry 3 -o "$TMP/godot.zip" \
	"https://github.com/godotengine/godot/releases/download/${VERSION}/${NAME}.zip"
echo "$SHA512  $TMP/godot.zip" | sha512sum -c --quiet
unzip -q "$TMP/godot.zip" -d "$TMP"
as_root install -D -m 755 "$TMP/$NAME" "$DIR/$NAME"
as_root ln -sf "$DIR/$NAME" /usr/local/bin/godot
echo "Godot $(godot --version) eingerichtet"
