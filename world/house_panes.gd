class_name HousePanes
extends Node3D
## Fenster der WG aus der Ferne: flache Zimmer hinter den Scheiben wie bei allen Häusern der Stadt.
## Kommt man näher, zeichnet House42 die echten Zimmer und diese hier verschwinden. Das Licht folgt
## den Schaltern in der WG: Jedes Fenster steht zweimal in der Tabelle, einmal dunkel, einmal hell.

const POLL := 0.25
const DEEP := 0.128                      ## hinter den Fensterflügeln (Tiefe ab Fassade)
const LOOK := {
	&"living": [Stories.Room.LIVING, Stories.Drape.CURTAINS, Color("6f8a5c"), Stories.Sill.PLANT],
	&"kitchen": [Stories.Room.KITCHEN, Stories.Drape.CAFE, Color("b8564a"), Stories.Sill.TULIPS],
	&"guest": [Stories.Room.BEDROOM, Stories.Drape.CURTAINS, Color("e2d6bd"), Stories.Sill.NONE],
	&"kids": [Stories.Room.KIDS, Stories.Drape.CURTAINS, Color("d7a03c"), Stories.Sill.NONE],
}

var _sets: Array[Dictionary] = []        ## {"mm", "entries": [[Zimmer, dunkel, hell]]}
var _state := -1
var _poll := 0.0


func _init(windows: WindowTable) -> void:
	name = "WgFenster"
	transform = HousePlan.world_transform()
	var by_size := {}
	for i in HousePlan.WINDOWS.size():
		var e: Array = HousePlan.WINDOWS[i]
		var look: Array = LOOK[e[6]]
		var w := {
			"room": look[0], "drape": look[1], "cloth": look[2], "sill": look[3], "sill_x": -0.2, "mirror": i % 2 == 0, "seed": 0.13 + 0.14 * i,
			"pane": Vector4(-float(e[4]) * 0.5 + 0.05, 1.0, float(e[4]) * 0.5 - 0.05, 0.9 + float(e[5])),
		}
		var dark := windows.add(w)
		w.lamp = Vector4(0.0, 24.0, 0.0, 0.0)
		var lit := windows.add(w)
		var basis := Basis(Vector3.UP, e[0])
		var key := Vector2(e[4], e[5])
		if not by_size.has(key):
			by_size[key] = []
		by_size[key].append([Transform3D(basis, basis * Vector3(e[2], float(e[3]) - 0.95, float(e[1]) - DEEP)), dark, lit, e[6]])
	for key: Vector2 in by_size:
		var mmi := TownLife._panes(TownLife.pane_mesh(Rect2(-key.x * 0.5 + 0.04, 0.99, key.x - 0.08, key.y - 0.08)), by_size[key])
		add_child(mmi)
		_sets.append({"mm": mmi.multimesh, "entries": by_size[key].map(func(e: Array) -> Array: return [e[3], e[1], e[2]])})


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL
	var house := get_tree().get_first_node_in_group("house42") as House42
	if house == null:
		return
	for c in get_children():
		(c as Node3D).visible = not house.seen
	if house.seen or house.state == _state:
		return
	_state = house.state
	for s in _sets:
		for i in s.entries.size():
			var e: Array = s.entries[i]
			(s.mm as MultiMesh).set_instance_custom_data(i, Color(e[2] if house.is_on(House42.light_bit(e[0])) else e[1], 0, 0, 0))
