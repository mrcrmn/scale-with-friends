class_name MopRack
extends StaticBody3D
## Unterstand am Solarfeld: An den Haken hängen Fensterwischer. E nimmt einen mit, mit einem Wischer in der
## Hand hängt E ihn zurück.

const HOOKS: PackedFloat32Array = [-0.15, 0.4, 0.95, 1.4]      ## x der Haken im Modell rn_shed

var park: RenewablesWorld
var _mops: Array[Node3D] = []
var _borrowed := false


func _init(p: RenewablesWorld, at: Transform3D) -> void:
	park = p
	transform = at
	name = "Unterstand"
	collision_layer = SolidBuilder.LAYER
	collision_mask = 0
	var shed := ModelShelf.take(SolarFarm.FILE, &"rn_shed")
	add_child(shed)
	for x in HOOKS:
		var m := ModelShelf.take(SolarFarm.FILE, &"rn_wallmop")
		m.position = Vector3(x, 1.76, -0.93)
		m.rotation.z = 0.05 * signf(x - 0.6)
		add_child(m)
		_mops.append(m)
	# Rückwand, Seiten, Wassertank, Pfosten, Dach
	for b: Array in [[Vector3(0, 1.1, -1.1), Vector3(3.5, 2.2, 0.35)], [Vector3(-1.7, 1.1, -0.3), Vector3(0.1, 2.2, 1.5)], [Vector3(1.7, 1.1, -0.3), Vector3(0.1, 2.2, 1.5)],
			[Vector3(-1.02, 0.7, -0.3), Vector3(1.1, 1.3, 1.1)], [Vector3(-1.7, 1.25, 1.1), Vector3(0.15, 2.5, 0.15)], [Vector3(1.7, 1.25, 1.1), Vector3(0.15, 2.5, 0.15)],
			[Vector3(0, 2.4, 0.05), Vector3(3.9, 0.12, 2.8)], [Vector3(0, 0.05, 0), Vector3(3.7, 0.1, 2.5)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = b[1]
		c.shape = s
		c.position = b[0]
		add_child(c)


func _process(_delta: float) -> void:
	var out := MopHand.holds_mop(park.world.local_blob)
	if out != _borrowed:
		_borrowed = out
		_mops[1].visible = not out


func interaction_prompt(blob: Node) -> String:
	var b := blob as Blob
	if b == null or b.carried != null:
		return ""
	if SolarFarm.source() == null:
		return tr("Window wipers. Judging by the panels, nobody ever used them")
	return tr("E: Hang up the wiper") if MopHand.holds_mop(b) else tr("E: Take a window wiper")


func interact(blob: Node) -> void:
	var b := blob as Blob
	if b == null or b.carried != null or SolarFarm.source() == null:
		return
	if MopHand.holds_mop(b):
		b.inventory.remove_uid(b.inventory.selected_item().uid)
		b.viewmodel.poke(0.6)
		Sfx.play("clack", to_global(Vector3(0.4, 1.7, -0.9)), -8.0, 0.9)
	elif not park.hand.select_mop():             # steckt schon einer in der Tasche, kommt der in die Hand
		park.request_mop()
