class_name WardrobeMirror
extends Node3D
## Standspiegel an der Garagenwand mit Hutablage. E öffnet den Kleiderschrank
## (Blobfarbe und Hut, siehe WardrobeOverlay). Vorderseite zeigt nach −Z (im Raum drehen).

const FILE := "mirror.glb"      ## aus tools/blender/build_interior.py
const SIZE := Vector3(0.62, 1.36, 0.06)

var _open: WardrobeOverlay


func _ready() -> void:
	name = "WardrobeMirror"
	# Glas: hellblau mit etwas Eigenleuchten, damit es auch im Schatten nach Spiegel aussieht
	var m := Palette.mat(Color("d6ecf7")).duplicate() as StandardMaterial3D
	m.roughness = 0.08
	m.metallic = 0.35
	m.emission_enabled = true
	m.emission = Color("bfe1f2")
	m.emission_energy_multiplier = 0.25
	var model := ModelLib.scene(FILE)
	add_child(model)
	for mi in ModelLib.meshes(model):
		ModelLib.paint(mi, {"mirror": m})
	# Hutablage oben mit Mütze als Hinweis, was der Spiegel kann
	var shelf_top := SIZE.y * 0.5 + 0.04 + 0.0175
	var beanie := Wardrobe.find(&"beanie")
	if beanie:
		const S := 0.45
		var hat := HatBuilder.build(beanie)
		hat.scale = Vector3.ONE * S
		hat.position = Vector3(0.12, shelf_top - (HatBuilder.TOP - 0.15) * S, -0.08)
		hat.rotation.y = 0.5
		add_child(hat)
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE + Vector3(0.04, 0.04, 0.08)
	c.shape = box
	body.add_child(c)
	add_child(body)


func interaction_prompt(blob: Node) -> String:
	if _open or blob.get("carried"):
		return ""
	return tr("E: Wardrobe")


func interact(blob: Node) -> void:
	if not (blob is Blob) or not (blob as Blob).local or _open:
		return
	open_for(blob as Blob)


func open_for(blob: Blob) -> void:
	if _open:
		return
	_open = WardrobeOverlay.new(blob)
	_open.closed.connect(func() -> void: _open = null)
	add_child(_open)
	_open.open()
