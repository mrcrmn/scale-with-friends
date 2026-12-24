#!/bin/zsh
# Baut das Trigger-Modul für macOS (arm64 und x86_64). Braucht nur Xcodes Werkzeuge; den Header gibt Godot selbst aus.
set -e
here=${0:a:h}
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
(cd "$tmp" && "$GODOT" --headless --dump-gdextension-interface > /dev/null)
xcrun clang -dynamiclib -fobjc-arc -fvisibility=hidden -O2 -Wall -Wno-unused-parameter \
	-arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -I"$tmp" \
	-framework Foundation -framework GameController \
	-install_name @rpath/libdualsense_triggers.macos.universal.dylib \
	"$here/src/dualsense_triggers.m" -o "$here/bin/libdualsense_triggers.macos.universal.dylib"
codesign --force --sign - "$here/bin/libdualsense_triggers.macos.universal.dylib"
lipo -info "$here/bin/libdualsense_triggers.macos.universal.dylib"
