extends GutTest
## Was der zweiten Kamera Arbeit erspart: Raumgrenze, Lampen-Zwillinge und Pausen.

## Glas in der Wand x = 3, Blick ins Zimmer nach -x
const SIZE := Vector2(0.6, 1.5)
var _plane := Transform3D(Basis(Vector3.UP.cross(Vector3.LEFT), Vector3.UP, Vector3.LEFT), Vector3(3, 1, 0))
var _box := AABB(Vector3(-3, 0, -4), Vector3(6, 3, 8))
var _eye := Vector3(1, 1.2, 0)


func test_view_ends_behind_the_far_wall() -> void:
	var room := MirrorRoom.new(_box)
	assert_almost_eq(room.sight(_plane, SIZE, _eye, 220.0), 6.0 + MirrorRoom.BEHIND, 0.001)
	assert_eq(room.sight(_plane, SIZE, _eye, 4.0), 4.0, "nie weiter als erlaubt")


func test_open_door_in_the_mirror_lets_the_view_out() -> void:
	var shut := [true]
	var room := MirrorRoom.new(_box).hole(AABB(Vector3(-3.2, 0, -0.5), Vector3(0.2, 2, 1)), func() -> bool: return shut[0])
	assert_lt(room.sight(_plane, SIZE, _eye, 220.0), 10.0, "zu")
	assert_true(room.closed())
	shut[0] = false
	assert_eq(room.sight(_plane, SIZE, _eye, 220.0), 220.0, "offen")
	assert_false(room.closed())
	assert_false(MirrorRoom.new(_box).hole(AABB(Vector3(0, 1, 4), Vector3.ONE)).closed(), "ein Fenster lässt immer Licht herein")


func test_only_what_the_glass_shows_counts() -> void:
	var window := AABB(Vector3(-2, 1, 4), Vector3(1, 1, 0.2))
	assert_false(MirrorRoom.shows(_plane, SIZE, _eye, window), "Fenster weit neben dem Spiegelbild")
	assert_true(MirrorRoom.shows(_plane, SIZE, Vector3(1.5, 1.2, -1.6), window), "von der Seite kommt es hinein")
	assert_false(MirrorRoom.shows(_plane, SIZE, _eye, AABB(Vector3(4, 0, -1), Vector3(1, 2, 2))), "hinter dem Glas")


## Trifft jeden Punkt, den der Spiegel wirklich zeigt: gegen MirrorView gerechnet.
func test_agrees_with_the_mirror_camera() -> void:
	seed(7)
	for i in 300:
		var eye := Vector3(randf_range(-2, 2.5), randf_range(0.3, 2.5), randf_range(-3, 3))
		var at := Vector3(randf_range(-3, 2), randf_range(0, 3), randf_range(-4, 4))
		var image := MirrorView.image(_plane, eye)
		var way := at - image
		var on := image + way * ((_plane.origin.x - image.x) / way.x)
		if absf(on.z) < SIZE.x * 0.5 and absf(on.y - 1.0) < SIZE.y * 0.5:
			assert_true(MirrorRoom.shows(_plane, SIZE, eye, AABB(at - Vector3.ONE * 0.05, Vector3.ONE * 0.1)), "%s von %s" % [at, eye])


func test_bathroom_of_the_house() -> void:
	var boxes := HousePlan.bath_view()
	assert_eq(boxes.size(), 2)
	assert_almost_eq(boxes[0].size.y, HousePlan.CEILING - HousePlan.FLOOR, 0.01)
	assert_true(boxes[0].grow(0.2).intersects(boxes[1]), "die Tür liegt am Rand des Zimmers")


func test_twin_shines_like_the_real_lamp() -> void:
	var real := OmniLight3D.new()
	real.omni_range = 6.5
	real.omni_attenuation = 1.4
	real.light_energy = 2.2
	real.light_color = Color(1.0, 0.8, 0.6)
	real.shadow_enabled = true
	real.shadow_bias = 0.07
	var l := MirrorLamps.twin(real) as OmniLight3D
	assert_eq([l.omni_range, l.omni_attenuation, l.light_energy, l.light_color, l.shadow_enabled, l.shadow_bias],
			[real.omni_range, real.omni_attenuation, real.light_energy, real.light_color, true, real.shadow_bias])
	assert_eq(l.layers, MirrorSun.LAYER, "nur für die Spiegelkamera")
	assert_eq(l.shadow_caster_mask, MirrorLamps.CASTER)
	real.shadow_caster_mask = 6
	var own := MirrorLamps.twin(real)
	assert_eq(own.shadow_caster_mask, 6 | MirrorLamps.CASTER, "eigene Auswahl bleibt")
	for n: Node in [real, l, own]:
		n.free()


func test_mirror_rests_only_when_nobody_looks_into_it() -> void:
	var pace := MirrorPace.new()
	var glass := Vector3(3, 1, 0)
	var skipped := func(blobs: PackedVector3Array, delta: float, walk := 0.0) -> int:
		var n := 0
		for i in 200:
			n += int(pace.skips(Vector3(-2 + walk * i, 1, 0), glass, blobs, delta))
		return n
	assert_between(skipped.call(PackedVector3Array([Vector3(-2, 0, 0)]), 0.01), 70, 100, "steht weit weg still: jedes zweite Bild")
	assert_eq(skipped.call(PackedVector3Array([Vector3(2, 0, 0)]), 0.01), 0, "steht davor")
	assert_eq(skipped.call(PackedVector3Array([Vector3(-2, 0, 0)]), 0.01, 0.01), 0, "geht umher")
	assert_eq(skipped.call(PackedVector3Array([Vector3(-2, 0, 0)]), 0.03), 0, "ruckelt es, fällt kein Bild aus")
	for i in 100:
		pace.skips(Vector3(-2, 1, 0), glass, PackedVector3Array(), 0.01)
	assert_false(pace.skips(Vector3(-2, 1, 0), Vector3(9, 1, 0), PackedVector3Array(), 0.01), "anderer Spiegel")
