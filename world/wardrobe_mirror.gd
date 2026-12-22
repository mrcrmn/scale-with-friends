class_name WardrobeMirror
extends Node3D
## Standspiegel an der Garagenwand mit Hutablage. E öffnet den Kleiderschrank
## (Blobfarbe und Hut, siehe WardrobeOverlay). Vorderseite zeigt nach −Z (im Raum drehen).
## Das Glas spiegelt wirklich: MirrorSurface meldet es bei Reflections an.

const FILE := "mirror.glb"      ## aus tools/blender/build_interior.py
const SIZE := Vector3(0.62, 1.36, 0.06)
const GLASS := Vector3(0.508, 1.248, 0.0235)      ## Maße des Glases und sein Abstand vor der Mitte

var surface: MirrorSurface
var _open: WardrobeOverlay


func _ready() -> void:
	name = "WardrobeMirror"
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://world/reflect/mirror_glass.gdshader")
	glass.set_shader_parameter(&"glass", Vector4(0.0, 0.0, GLASS.x, GLASS.y))
	var model := ModelLib.scene(FILE)
	add_child(model)
	# Der gemalte Glanzstreifen verblasst, sobald das Glas wirklich spiegelt
	var stripe := glass.duplicate() as ShaderMaterial
	stripe.set_shader_parameter(&"stripe", 1.0)
	stripe.set_shader_parameter(&"calm", Palette.natural(Palette.WHITE))
	for mi in ModelLib.meshes(model):
		ModelLib.paint(mi, {"mirror": glass, "white": stripe})
	surface = MirrorSurface.new(Vector2(GLASS.x, GLASS.y), glass)
	surface.also = [stripe]
	surface.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -GLASS.z))
	add_child(surface)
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
