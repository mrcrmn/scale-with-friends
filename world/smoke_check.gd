class_name SmokeCheck
extends Node
## --smoke: prüft, dass sich Host und Gast sehen, und beendet das Spiel mit Exit-Code 0/1.
## Gast: Snapshot da, eigener Blob und Host-Blob mit Netzposition, Gegenstände vorhanden → ok, Ende.
## Host: Gast-Blob hat Positionen geschickt und der Gast ist danach gegangen → ok, Ende.

const TIMEOUT := 20.0

var world: Node
var _t := 0.0
var _saw_guest := false
var _done := false


func _init(w: Node) -> void:
	world = w
	name = "SmokeCheck"


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if _t > TIMEOUT:
		_finish(false, "Zeitüberschreitung (Blobs %d, Gegenstände %d, Spieler %d)" % [world.blobs.size(), world.props.size(), Net.players.size()])
		return
	if Net.is_host():
		if not _saw_guest and _remote_blob_seen():
			_saw_guest = true
			print("SMOKE Host sieht Gast-Blob")
		if _saw_guest and Net.players.size() == 1:
			_finish(true, "Host: Gast war da und ist sauber gegangen")
	elif world.sync.has_snapshot and world.local_blob and _remote_blob_seen() and not world.props.is_empty():
		_finish(true, "Gast: sieht Host-Blob, %d Gegenstände, Rack %d HE belegt" % [world.props.size(), world.garage.rack.model.used_units()])


func _remote_blob_seen() -> bool:
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if not b.local and not b.has_meta("dummy") and b.visible:
			return true
	return false


func _finish(ok: bool, text: String) -> void:
	_done = true
	print("SMOKE %s: %s" % ["ok" if ok else "FEHLER", text])
	# Gast kurz warten lassen, damit das letzte Paket noch rausgeht
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
