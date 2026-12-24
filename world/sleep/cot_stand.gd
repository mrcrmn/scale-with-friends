class_name CotStand
extends Node3D
## Die Feldbetten der Garage: lehnen zusammengeklappt in der Ecke neben dem Tor und stehen aufgeklappt
## da, solange jemand darin liegt. Alles folgt aus der Liste der belegten Betten (SleepSync), deshalb
## gibt es nichts zu speichern und nichts eigens zu übertragen.

const FILE := "sleep.glb"
const NOTE := "NIGHT SHIFT\nsnorers sleep\nby the gate"

var world: Node
var _folded: Array[Node3D] = []
var _open := {}                ## Schlüssel → aufgeklapptes Bett


func _init(w: Node) -> void:
	world = w
	name = "Feldbetten"


func _ready() -> void:
	for i in CotPlan.LEANS.size():
		var n := _model(&"feldbett_zu", CotPlan.COLORS[i])
		if n:
			n.transform = CotPlan.leaning(i)
			add_child(n)
			ShadeNet.fuse(n)
			_folded.append(n)
	var sign_at := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, 0.05), Vector3(-3.492, 1.32, 3.24))
	var card := _model(&"pappschild", Color.WHITE)
	if card:
		card.transform = sign_at
		add_child(card)
		var text := Shapes.label(NOTE, 40, Color("4a4a5c"))
		text.font = UiKit.font(&"title")
		text.pixel_size = 0.0011
		text.outline_size = 0
		text.line_spacing = -6.0
		text.double_sided = false
		text.visibility_range_end = 9.0
		text.position = Vector3(0, -0.008, 0.0085)
		card.add_child(text)
	add_child(BedArea.new(world, SleepSpots.COT, CotPlan.CORNER))


static func _model(part: StringName, tint: Color) -> MeshInstance3D:
	var n := ModelShelf.take(FILE, part)
	if n:
		ModelLib.paint(n, {"tint": Palette.mat(tint)})
	return n


## Nur der Host: freier Stellplatz als Liegefläche in Weltkoordinaten; leer, wenn alles voll steht.
## who wird übersehen, er legt sich ja gleich hinein.
func free_place(taken: Array, who: Blob) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if taken.size() >= CotPlan.LEANS.size():
		return out
	for i in CotPlan.PLACES.size():
		var place := global_transform * CotPlan.bed(i)
		if not taken.has(SleepSpots.key_for(place, SleepSpots.COT)) and _is_clear(place, who):
			out.append(place)
			break
	return out


func _is_clear(place: Transform3D, who: Blob) -> bool:
	var shape := BoxShape3D.new()
	shape.size = CotPlan.SIZE - Vector3(0.04, 0.12, 0.04)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(place.basis, place.origin + Vector3.UP * (0.10 + shape.size.y * 0.5 - CotPlan.TOP))
	q.collision_mask = Blob.MASK
	if who:
		q.exclude = [who.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Aufgeklappte Betten an die belegten anpassen; in der Ecke fehlt dann ebenso viele Bündel.
func show_beds(beds: Dictionary) -> void:
	var want := {}
	for b: Array in beds.values():
		if b[SleepSync.KIND] == SleepSpots.COT:
			want[b[SleepSync.KEY]] = b[SleepSync.PLACE]
	for key: StringName in _open.keys():
		if not want.has(key):
			(_open[key] as Node3D).queue_free()
			_open.erase(key)
	for key: StringName in want:
		if not _open.has(key):
			_open[key] = _unfold(want[key])
	for i in _folded.size():
		_folded[i].visible = i < _folded.size() - _open.size()


func _unfold(place: Transform3D) -> Node3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(CotPlan.SIZE.x - 0.06, CotPlan.TOP, CotPlan.SIZE.z - 0.06)
	col.shape = shape
	col.position.y = CotPlan.TOP * 0.5
	body.add_child(col)
	var n := _model(&"feldbett", CotPlan.COLORS[(CotPlan.LEANS.size() - 1 - _open.size()) % CotPlan.COLORS.size()])
	if n:
		body.add_child(n)
	add_child(body)
	body.global_transform = Transform3D(place.basis, place.origin - place.basis.y * CotPlan.TOP)
	Sfx.play("clack", place.origin, -4.0, 0.8)
	return body
