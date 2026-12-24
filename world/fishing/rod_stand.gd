class_name RodStand
extends Node3D
## Rutenständer an einer Anlegestelle: E nimmt eine Rute, mit der Rute in der Hand stellt man sie zurück.
## Vorderseite zeigt nach −Z.

const LEAN := 0.05               ## unten in der Kerbe, oben an der Leiste

var sync: FishingSync
var index := 0
var _model: Node3D
var _rods: Array[Node3D] = []


func _init(s: FishingSync, i: int) -> void:
	sync = s
	index = i
	name = "Rutenstaender%d" % i


func _ready() -> void:
	_model = ModelShelf.take("fishing.glb", &"rod_stand")
	add_child(_model)
	FindSpot.print_on(_model, "head", tr("GONE PHISHING"), Color("b03a2e"))
	FindSpot.print_on(_model, "line", tr("borrow a rod · we only take the bait"), Palette.INK)
	var places: Array = (_model.get_meta("extras", {}) as Dictionary).get("rods", [])
	for i in places.size():
		var r := ModelShelf.take("fishing.glb", FishingSync.ROD)
		add_child(r)
		var p: Array = places[i]
		r.transform = Transform3D(Basis.from_euler(Vector3(LEAN, 0.25 * sin(i * 2.1), 0.02 * cos(i * 1.7))), Vector3(p[0], p[1], p[2]))
		_rods.append(r)
	for m in ModelLib.meshes(self):
		m.visibility_range_end = 160.0
	var body := FindSpot._body()
	FindSpot._box(body, Vector3(1.16, 1.75, 0.34), Transform3D(Basis(), Vector3(0.06, 0.875, 0)))
	add_child(body)
	show_count(sync.stock[index] if index < sync.stock.size() else FishingSync.RODS)


func show_count(n: int) -> void:
	for i in _rods.size():
		_rods[i].visible = i < n


func interaction_prompt(blob: Node) -> String:
	if blob.get("carried"):
		return ""
	var inv: Inventory = blob.inventory
	if RodHold.holds(inv.selected_item()):
		return tr("E: Put the rod back")
	if sync.stock[index] <= 0:
		return tr("All rods are out on the water.")
	if inv.has_tool(&"rod"):
		return tr("One rod per blob, please.")
	return tr("E: Borrow a fishing rod") if inv.can_add(ItemDB.get_item(FishingSync.ROD)) else tr("Hotbar full")


func interact(blob: Node) -> void:
	if not (blob is Blob) or not (blob as Blob).local:
		return
	var inv := (blob as Blob).inventory
	if RodHold.holds(inv.selected_item()):
		sync.put_back(blob, index)
	elif sync.stock[index] > 0 and not inv.has_tool(&"rod") and inv.can_add(ItemDB.get_item(FishingSync.ROD)):
		sync.ask_rod(index)
