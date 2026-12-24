class_name StackSpot
extends Area3D
## Bedienpunkte am Pfannkuchenturm, am Pult und an der Tafel: E macht mit, startet und bringt zurück ins
## Spiel, F wechselt die Spielart, X steigt aus.

## [Mitte, Größe] in Koordinaten des Platzes (StackPlace)
const SPOTS := [[Vector3(1.32, 0.75, 1.05), Vector3(0.9, 1.3, 0.9)], [Vector3(-3.25, 1.4, -1.5), Vector3(2.0, 2.4, 1.0)], [Vector3(0, 0.75, 0), Vector3(1.0, 1.0, 1.0)]]

var sync: StackSync


func _init(s: StackSync, at: Vector3, size: Vector3) -> void:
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
	var mode := StackPanel.mode_name(g.mode)
	var other := tr("F: %s") % StackPanel.mode_name(g.next_mode())
	if g.state.has(me):
		if g.playing():
			return tr("E: Back to the lever · X: Leave the game")
		if g.over():
			return tr("E: Rematch (%s)") % mode + " · " + other + " · " + tr("X: Leave")
		var alone := g.humans().size() < 2 and g.mode == StackMatch.VERSUS
		return (tr("E: Start against a regular") if alone else tr("E: Start (%s)") % mode) + " · " + other + " · " + tr("X: Leave")
	if g.playing() and g.mode == StackMatch.VERSUS:
		return tr("Duel in progress. Bring a napkin.")
	if g.humans().size() >= g.state.max_players:
		return tr("Too many cooks")
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	if g.playing():
		return tr("E: Help with the tower")
	return tr("E: Stack pancakes (%s)") % mode + (" · " + other if sync.may_choose(me) else "")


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
