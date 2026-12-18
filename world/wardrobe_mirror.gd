class_name WardrobeMirror
extends Node3D
## Standspiegel an der Garagenwand mit Hutablage. E öffnet den Kleiderschrank
## (Blobfarbe und Hut, siehe WardrobeOverlay). Vorderseite zeigt nach −Z (im Raum drehen).

const SIZE := Vector3(0.62, 1.36, 0.06)

var _open: WardrobeOverlay


func _ready() -> void:
	name = "WardrobeMirror"
	var frame := Palette.WOOD.darkened(0.05)
	add_child(Shapes.box(SIZE, frame, 0.05))
	# Glas: hellblau mit etwas Eigenleuchten, damit es auch im Schatten nach Spiegel aussieht
	var glass := Shapes.box(Vector3(SIZE.x - 0.1, SIZE.y - 0.1, 0.01), Color("d6ecf7"), 0.03)
	var m := Palette.mat(Color("d6ecf7")).duplicate() as StandardMaterial3D
	m.roughness = 0.08
	m.metallic = 0.35
	m.emission_enabled = true
	m.emission = Color("bfe1f2")
	m.emission_energy_multiplier = 0.25
	glass.material_override = m
	glass.position = Vector3(0, 0, -SIZE.z * 0.5 - 0.004)
	add_child(glass)
	# Zwei schräge Glanzstreifen
	for i in 2:
		var s := Shapes.box(Vector3(0.05 - i * 0.02, 0.5 - i * 0.18, 0.004), Palette.WHITE, 0.01)
		s.position = Vector3(-0.12 + i * 0.09, 0.3 + i * 0.05, -SIZE.z * 0.5 - 0.011)
		s.rotation.z = -0.5
		add_child(s)
	# Hutablage oben mit Mütze als Hinweis, was der Spiegel kann
	var shelf_top := SIZE.y * 0.5 + 0.04 + 0.0175
	add_child(Shapes.at(Shapes.box(Vector3(SIZE.x + 0.08, 0.035, 0.2), frame, 0.012), Vector3(0, SIZE.y * 0.5 + 0.04, -0.07)))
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
