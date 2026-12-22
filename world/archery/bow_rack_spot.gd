class_name BowRackSpot
extends Area3D
## Bogenständer: E nimmt einen Bogen und macht damit mit, mit Bogen in der Hand startet E die Partie,
## F gibt ihn zurück (ArcherHand).

var world: Node


func _init(w: Node, at: Transform3D) -> void:
	world = w
	name = "BowRackSpot"
	transform = at
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.75, 0.5)
	col.shape = shape
	col.position = Vector3(0, 1.05, 0.05)
	add_child(col)


func interaction_prompt(blob: Node) -> String:
	var sync: ArcherySync = world.archery
	if sync == null:
		return ""
	var s := sync.play.state
	var me: int = blob.get("peer_id")
	if s.has(me):
		match s.phase:
			MatchState.Phase.LOBBY:
				return tr("E: Start the match · F: Return the bow")
			MatchState.Phase.OVER:
				return tr("E: Rematch · F: Return the bow")
		return tr("F: Return the bow and forfeit")
	if s.phase == MatchState.Phase.PLAY:
		return tr("Match in progress. Next one is yours.")
	if s.players.size() >= s.max_players:
		return tr("All bows are taken")
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	return tr("E: Take a bow")


func interact(blob: Node) -> void:
	var sync: ArcherySync = world.archery
	if sync == null or blob.get("carried") != null or blob.get("plug") != null:
		return
	if sync.play.state.has(blob.get("peer_id")):
		sync.ask_start()
	else:
		sync.ask_join()
