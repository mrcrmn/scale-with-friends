#!/usr/bin/env bash
# Läuft beim Start jeder Claude-Sitzung (Hook in .claude/settings.json) und tut nur in der Cloud etwas:
# Godot nachinstallieren, falls die Umgebung kein Setup-Skript hat, GODOT setzen und das Projekt importieren.
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
cd "$(dirname "$0")/../.." || exit 0

if ! bash tools/cloud/setup.sh; then
	echo "Godot fehlt: tools/cloud/setup.sh ist gescheitert (Meldung oben), Prüfungen laufen so nicht."
	exit 0
fi
[ -n "${CLAUDE_ENV_FILE:-}" ] && echo 'export GODOT=/usr/local/bin/godot' >>"$CLAUDE_ENV_FILE"

# Ohne diese Einstellung meldet die Werkzeugleiste von Terrain3D in einem frischen Profil beim Import einen Fehler
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.8.tres"
if [ ! -f "$CONF" ]; then
	mkdir -p "$(dirname "$CONF")"
	printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\ninterface/editor/display_scale = 2\n' >"$CONF"
fi

if [ ! -d .godot/imported ] && ! godot --headless --path . --import >/tmp/godot-import.log 2>&1; then
	echo "Der Import des Projekts ist gescheitert, siehe /tmp/godot-import.log"
fi
echo "Cloud-Umgebung: Godot $(godot --version), GODOT ist gesetzt. Es gibt keine Grafikkarte, also mit --headless arbeiten."
