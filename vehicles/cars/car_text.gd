class_name CarText
extends Node3D
## Schriftzüge eines Autos: Firmenname am Koffer, Anzeigen vorn und hinten, Dachschild, Aufkleber.
## Die Netze teilen sich alle Autos mit demselben Text.

const SIZE := 64
const VISIBLE_TO := 70.0
const STICKER_TO := 24.0       ## Aufkleber liest man nur aus der Nähe
const STICKER := Vector2(0.56, 0.13)
const STICKER_COLORS: Array[Color] = [Color("f4f1e8"), Color("e9c23c"), Color("2f3d57"), Color("a8382f")]

static var _cache := {}


func _init(car: CarData, look: CarLook) -> void:
	name = "Text"
	if look.side_text != "" and car.side_text != Vector4.ZERO and (car.side_text_part == &"" or look.wears(car, car.side_text_part)):
		var w := car.side_text
		for side in [-1.0, 1.0]:
			_put(look.side_text, w.w, 0.62, Palette.mat(look.text_color), Vector3(side * w.x, w.y, w.z), Vector3(0, side * PI * 0.5, 0))
	var glow := Palette.mat(Color("ffd98a"), 1.6)
	if look.front_text != "" and car.front_text != Vector4.ZERO:
		var w := car.front_text
		_put(look.front_text, w.z, 0.17, glow, Vector3(0, w.x, w.y), Vector3(-deg_to_rad(w.w), PI, 0))
	if look.rear_text != "" and car.rear_text != Vector4.ZERO:
		var w := car.rear_text
		_put(look.rear_text, w.z, 0.17, glow, Vector3(0, w.x, w.y), Vector3(-deg_to_rad(w.w), 0, 0))
	if car.rear_note != "" and look.wears(car, car.rear_note_part):
		var w := car.rear_text
		_put(car.rear_note, w.z, 0.17, Palette.mat(Palette.INK), Vector3(0, w.x, w.y), Vector3(-deg_to_rad(w.w), 0, 0))
	if look.roof_text != "" and car.roof_text != Vector4.ZERO:
		var w := car.roof_text
		for side in [0.0, PI]:
			_put(look.roof_text, w.z, 0.12, Palette.mat(Palette.INK), Vector3(0, w.x, w.y + (w.w if side == 0.0 else -w.w)), Vector3(0, side, 0))
	if look.sticker != "" and car.sticker != Vector4.ZERO:
		_stick(look.sticker, car.sticker, int(look.scatter * 997.0))


## Aufkleber am Heck: farbiges Schild mit Text, leicht schief geklebt.
func _stick(text: String, at: Vector4, pick: int) -> void:
	var back := STICKER_COLORS[pick % STICKER_COLORS.size()]
	var card := MeshInstance3D.new()
	if not _cache.has(STICKER):
		var quad := QuadMesh.new()
		quad.size = STICKER
		_cache[STICKER] = quad
	card.mesh = _cache[STICKER]
	card.material_override = Palette.mat(back)
	card.position = Vector3(at.x, at.y, at.z)
	card.rotation = Vector3(deg_to_rad(-at.w), 0.0, (pick % 7 - 3) * 0.018)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.visibility_range_end = STICKER_TO
	add_child(card)
	var ink := Palette.WHITE if back.get_luminance() < 0.35 else Palette.INK
	var mi := _put(text, STICKER.x * 0.90, STICKER.y * 0.62, Palette.mat(ink), Vector3.ZERO, Vector3.ZERO)
	mi.visibility_range_end = STICKER_TO
	mi.transform = card.transform * Transform3D(Basis.from_scale(mi.scale), Vector3(0, 0, 0.004))


## Text höchstens width breit und height hoch.
func _put(text: String, width: float, height: float, mat: Material, at: Vector3, rot: Vector3) -> MeshInstance3D:
	if not _cache.has(text):
		var m := TextMesh.new()
		m.text = text
		m.font_size = SIZE
		m.pixel_size = 0.01
		m.depth = 0.0
		m.curve_step = 2.0
		_cache[text] = m
	var mesh: TextMesh = _cache[text]
	var box := mesh.get_aabb().size
	var k := minf(width / maxf(box.x, 0.01), height / maxf(box.y, 0.01))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.scale = Vector3(k, k, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = VISIBLE_TO
	add_child(mi)
	return mi
