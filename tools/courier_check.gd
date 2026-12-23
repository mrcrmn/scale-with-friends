extends SceneTree
## Eine Lieferung mit Bote und Postvan von Anfang bis Ende ansehen und messen (Ablauf: courier_watch.gd).
## Startet das Spiel wie gewohnt und nimmt dieselben Startargumente, dazu:
##   --pieces <n>    so viele Stücke bestellen (Standard 8)
##   --shots <ordner> je Abschnitt ein Bild aus einer Kamera, die dem Boten folgt (nur mit Fenster)
##   --measure       Bildzeit vor, während und nach der Lieferung im selben Lauf; der Bote ist dabei jede zweite
##                   Sekunde unsichtbar (A/B unter gleicher Last), dazu die Rechenzeit der Zustellung je Schritt
##   --block         sobald der Bote an der Tür ist, die Schiebetür des Postvans mit Kisten zustellen
##   --trap <s>      ihn an der Tür mit Kisten einkreisen und ihm s Sekunden zusehen, dann wegschauen
##   --van-gone      den Postvan verschwinden lassen, während der Bote an der Tür steht
##   --crowd <n>     n Kisten stehen schon am Abstellpunkt, und der eigene Blob stellt sich bei jedem Gang einmal
##                   auf den Platz, zu dem der Bote gerade will
## Aufruf: $GODOT --path . -s tools/courier_check.gd -- --offline --starter --no-intro --measure
## Mit Gast ohne Fenster: --host --port 24600 und in einem zweiten Lauf --join 127.0.0.1 --port 24600.
## Am Ende steht, wie lange er höchstens gewartet hat und ob Ware ineinander, in der Tür oder in der Gasse vor dem Tor steht.
## Exit-Code 1, wenn etwas fehlt, falsch steht oder der Bote nicht wieder einsteigt.


func _init() -> void:
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))
	_watch.call_deferred()


func _watch() -> void:
	root.add_child((load("res://tools/courier_watch.gd") as GDScript).new())
