class_name BedArea
extends Area3D
## Etwas zum Hinlegen: Sofa, Bett oder die Ecke mit den Feldbetten. E fragt den Host nach dem Platz.
## Die Fläche hält niemanden auf.

var world: Node
var key := &""                 ## Schlafplatz in SleepSpots oder SleepSpots.COT für „irgendein Feldbett“


func _init(w: Node, bed_key: StringName, box: AABB, xf := Transform3D()) -> void:
	world = w
	key = bed_key
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = box.get_center()
	add_child(col)
	transform = xf


func interaction_prompt(blob: Node) -> String:
	var s: SleepSync = world.sleep
	if s.roster_has(key):
		return tr("Somebody is asleep here") if s.is_night() else ""
	if not s.is_night():
		return tr("Crew bed: sleep from %s") % Fmt.clock(SleepRoster.FROM)
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	if key == SleepSpots.COT:
		return tr("E: Unfold a camp bed and lie down")
	return tr("E: Lie down until %s") % Fmt.clock(SleepRoster.UNTIL)


func interact(blob: Node) -> void:
	if blob.get("carried") != null or blob.get("plug") != null:
		return
	world.sleep.request_bed(key)
