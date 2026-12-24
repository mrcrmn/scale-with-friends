class_name CurlingSpot
extends Area3D
## Bedienpunkte der Curlingbahn, am Besenständer und vorn an der Linie: E macht mit, startet und bringt
## zurück ins Spiel, F wechselt die Spielart, X steigt aus.

## [Mitte, Größe] in Bahnkoordinaten des Orts (CurlingPlace)
const SPOTS := [[Vector3(-3.05, 1.0, 0.75), Vector3(0.75, 1.8, 2.1)], [Vector3(0.0, 0.7, 0.1), Vector3(1.6, 1.3, 1.0)], [Vector3(4.6, 1.1, 5.0), Vector3(1.6, 2.2, 1.6)]]

var sync: CurlingSync


func _init(s: CurlingSync, at: Vector3, size: Vector3) -> void:
	sync = s
	position = at
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	add_child(col)


func interaction_prompt(blob: Node) -> String:
	var g := sync.game
	var me: int = blob.get("peer_id")
	var mode := CurlingPanel.mode_name(g.mode)
	var other := tr("F: %s") % CurlingPanel.mode_name(g.next_mode())
	if g.state.has(me):
		if g.playing():
			return tr("E: Back to the sheet · X: Leave the game")
		if g.over():
			return tr("E: Rematch (%s)") % mode + " · " + other + " · " + tr("X: Leave")
		var alone := g.humans().size() < 2 and g.mode == CurlMatch.VERSUS
		return (tr("E: Start against a regular") if alone else tr("E: Start (%s)") % mode) + " · " + other + " · " + tr("X: Leave")
	if g.playing() and g.mode == CurlMatch.VERSUS:
		return tr("Game in progress. Sweep up a seat.")
	if g.humans().size() >= g.state.max_players:
		return tr("All brooms are taken")
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	if g.playing():
		return tr("E: Join the release")
	return tr("E: Grab a broom (%s)") % mode + (" · " + other if sync.may_choose(me) else "")


func interact(blob: Node) -> void:
	if blob.get("carried") != null or blob.get("plug") != null:
		return
	var g := sync.game
	if not g.state.has(blob.get("peer_id")):
		sync.join()
	elif g.playing():
		sync.player.enter(blob as Blob)
	else:
		sync.start()


## F: Spielart wechseln.
func swap(blob: Node) -> bool:
	if blob.get("carried") != null or not sync.may_choose(blob.get("peer_id")):
		return false
	sync.choose(sync.game.next_mode())
	return true


func inspect(_blob: Node) -> void:
	sync.leave()
