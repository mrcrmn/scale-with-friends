class_name GroundMask
extends RefCounted
## Malt, was mit der Zeit auf der Wiese liegt oder fehlt, in ein Bild der ganzen Karte (1 m je Punkt):
## R Erde (ausgetreten, unter Bänken, an Hallen), G Laub und Nadeln unter Bäumen, B gepflegter Rasen
## in den Gärten. Je durchsichtiger das Bild, desto fester der Grund: betonierte Höfe. Der Shader franst die Kanten aus, deshalb reicht das grobe Raster.

const SIZE := 2048
const HALF := ValleyLayout.HALF
const EARTH := Color(1, 0, 0)
const LEAVES := Color(0, 1, 0)
const LAWN := Color(0, 0, 1)
const BARE_SPOTS := 900          ## kahle Stellen in den Wiesen

static var _brushes := {}


static func paint(ground: GroundPlan, nature: NaturePlan, street: StreetPlan) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	for r in ground.yards:
		img.fill_rect(Rect2i(_pixel(r.position), (_pixel(r.end) - _pixel(r.position)).maxi(1)), Color(0, 0, 0, 0))
	for lot in ground.town.of_kind(&"house"):
		var front := TownPlan.front(lot)
		var yard := TownPlan.footprint(lot).grow(3.0)
		yard = yard.expand(yard.get_center() + front * (yard.size.length() * 0.35 + 4.0)).expand(yard.get_center() - front * 13.0)
		_rect(img, yard, Color(LAWN, 0.85))
	_rect(img, Rect2(-14.0, -14.0, 24.0, 30.0), Color(LAWN, 0.85))
	# Kahle Stellen draußen, meist in Gruppen
	var rng := RandomNumberGenerator.new()
	rng.seed = GroundPlan.SEED
	for i in BARE_SPOTS / 3:
		var p := Vector2(rng.randf_range(-HALF, HALF), rng.randf_range(-HALF, HALF)) * 0.95
		for k in 3:
			_dab(img, p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 5.0), rng.randf_range(1.5, 4.5), Color(EARTH, rng.randf_range(0.25, 0.6)))
	for it in nature.items:
		BuildPulse.beat()
		if it.kind == &"tree_round" or it.kind == &"tree_pine":
			var s: float = it.scale
			_dab(img, Vector2(it.pos.x, it.pos.z), 3.4 * s, Color(LEAVES, 0.62))
			_dab(img, Vector2(it.pos.x, it.pos.z), 1.5 * s, Color(EARTH, 0.4))
	for it in street.items:
		var at: Vector3 = Instances.place(it).origin
		if String(it.piece).begins_with("tree"):
			_dab(img, Vector2(at.x, at.z), 2.2, Color(LEAVES, 0.5))
			_dab(img, Vector2(at.x, at.z), 1.3, Color(EARTH, 0.65))
		elif it.piece == &"bench":
			_dab(img, Vector2(at.x, at.z), 1.6, Color(EARTH, 0.75))
	# Um Hallen und Werke herum wächst wenig
	for lot in ground.town.lots:
		BuildPulse.beat()
		if lot.kind in [&"warehouse", &"factory", &"substation", &"containers", &"crane", &"smokestack"]:
			var box := TownPlan.footprint(lot).grow(1.0)
			for i in int((box.size.x + box.size.y) / 3.0):
				var side := rng.randf() * 4.0
				var t := side - floorf(side)
				var p := box.position + box.size * ([Vector2(t, 0), Vector2(1, t), Vector2(t, 1), Vector2(0, t)] as Array[Vector2])[int(side) % 4]
				_dab(img, p, rng.randf_range(1.5, 3.5), Color(EARTH, rng.randf_range(0.3, 0.7)))
	return img


static func _pixel(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2(HALF, HALF)) * (SIZE / (2.0 * HALF))).round())


## Weicher runder Tupfer.
static func _dab(img: Image, p: Vector2, radius: float, color: Color) -> void:
	var r := clampi(ceili(radius * SIZE / (2.0 * HALF)), 1, 12)
	var key := [r, color.to_rgba32() & 0xfffffff0]
	if not _brushes.has(key):
		var b := Image.create_empty(r * 2 + 1, r * 2 + 1, false, Image.FORMAT_RGBA8)
		for y in r * 2 + 1:
			for x in r * 2 + 1:
				var d := Vector2(x - r, y - r).length() / (r + 0.5)
				b.set_pixel(x, y, Color(color, color.a * (1.0 - smoothstep(0.35, 1.0, d))))
		_brushes[key] = b
	var brush: Image = _brushes[key]
	img.blend_rect(brush, Rect2i(Vector2i.ZERO, brush.get_size()), _pixel(p) - Vector2i(r, r))


static func _rect(img: Image, rect: Rect2, color: Color) -> void:
	var from := _pixel(rect.position)
	var size := (_pixel(rect.end) - from).maxi(1)
	var fill := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	fill.fill(color)
	img.blend_rect(fill, Rect2i(Vector2i.ZERO, size), from)
