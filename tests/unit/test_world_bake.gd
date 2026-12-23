extends GutTest
## Vorberechnetes für die Welt: ablegen, wieder herausholen, vergleichen. Ob der Inhalt der Datei noch stimmt,
## rechnet tools/check.sh mit tools/build_world.gd nach.

const Baker := preload("res://tools/world_baker.gd")

var town := TownPlan.new(ValleyLayout.new())


## Ein Plan wie die echten: füllt seine Felder und belegt Plätze.
class Probe:
	var items: Array[Dictionary] = []
	var sum := 0.0
	var runs := 0

	func _init(spots: DecorSpots = null) -> void:
		WorldBake.plan("probe", self, [&"items", &"sum"], _work.bind(spots), spots)

	func _work(spots: DecorSpots) -> void:
		runs += 1
		sum = 1.0 / 3.0
		var form := Variants.family(&"bench").forms[1]
		items.append({&"piece": &"bench", "xf": Transform3D(Basis(Vector3.UP, 0.3), Vector3(1000.1, 2, 3)), "form": form,
			"parts": [{"form": form, "path": PackedVector3Array([Vector3.ONE])}] as Array[Dictionary]})
		if spots:
			spots.claim(Vector2(40, 40), 2.0)
			spots.claim(Vector2(41, 40), 1.0)
			spots.cover(Vector2(60, 60), Vector2(3, 1))
			spots.mark_low(Transform3D(Basis(), Vector3(80, 0, 80)), Rect2(-0.5, -0.5, 1, 1))


func after_each() -> void:
	WorldBake.stop_recording()


func _recorded(work: Callable) -> Dictionary:
	WorldBake.record()
	work.call()
	return WorldBake.stop_recording()


func test_outside_the_world_everything_is_calculated() -> void:
	assert_eq(WorldBake.mode, WorldBake.Mode.OFF)
	assert_eq(Probe.new().runs, 1)


func test_a_stored_plan_comes_back_without_calculating() -> void:
	var first: Array[Probe] = []
	var parts := _recorded(func() -> void: first.append(Probe.new()))
	WorldBake.use(parts)
	var again := Probe.new()
	WorldBake.close()
	assert_eq(again.runs, 0)
	assert_eq(again.sum, first[0].sum)
	assert_eq(again.items, first[0].items)
	assert_same(again.items[0].form, first[0].items[0].form, "dieselbe Ausführung, keine Kopie")
	assert_same(again.items[0].parts[0].form, first[0].items[0].form)
	assert_eq(typeof(again.items[0].piece), TYPE_STRING_NAME)
	assert_eq(WorldBake.mode, WorldBake.Mode.OFF)


func test_places_are_taken_again() -> void:
	var blank := func() -> DecorSpots: return DecorSpots.new(town, NaturePlan.new(town.layout, town))
	var used: DecorSpots = blank.call()
	used.claim(Vector2(42, 40), 0.5)                     # stand schon vorher da
	var fresh: DecorSpots = blank.call()
	fresh.claim(Vector2(42, 40), 0.5)
	var parts := _recorded(func() -> void: Probe.new(used))
	WorldBake.use(parts)
	Probe.new(fresh)
	assert_eq(fresh._taken, used._taken)
	assert_eq(fresh._low, used._low)
	assert_eq(fresh.nature._covers, used.nature._covers)
	assert_true(fresh.nature.is_covered(Vector2(62, 60)))


func test_ground_meshes_come_back() -> void:
	var build := func() -> Array[GroundMesh]:
		var g := GroundMesh.new()
		g.paint(&"concrete", 0.5, GroundMesh.Rim.HARD)
		for z in 3:
			g.row(PackedVector3Array([Vector3(0, 0, z), Vector3(1, 0, z)]), PackedVector3Array([Vector3.UP, Vector3.UP]),
				PackedVector2Array([Vector2(0, z), Vector2(1, z)]), PackedVector2Array([Vector2.ZERO, Vector2.ONE]), Vector2.RIGHT)
		return [g, GroundMesh.new()]
	var parts := _recorded(func() -> void: WorldBake.nets("netz", build))
	WorldBake.use(parts)
	var back := WorldBake.nets("netz", func() -> Array[GroundMesh]: return [])
	assert_eq(back.size(), 2)
	assert_eq(back[0].fields(), (build.call() as Array[GroundMesh])[0].fields())
	assert_true(back[1].is_empty())


func test_animal_tracks_come_back() -> void:
	var track := CountryPlan.Track.new(null, PackedVector2Array())
	track.points = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT])
	track.reach = PackedFloat32Array([0.0, 1.0])
	track.legs = 2
	track.length = 2.0
	var back := CountryPlan.Track.of(track.fields())
	assert_eq(back.at(0.02), track.at(0.02))


func test_every_source_exists() -> void:
	for source in WorldBake.SOURCES:
		assert_true(DirAccess.dir_exists_absolute(source) if source.ends_with("/") else FileAccess.file_exists(source), source)
		assert_gt(WorldBake._files(source).size(), 0, source)


func test_the_world_ships_with_its_data() -> void:
	var parts := (load(WorldBake.FILE) as BakedWorld).parts
	for key: String in ["street", "nature", "city", "gardens", "country", "yards", "water", "road/main"]:
		assert_true(parts.has(key), key)
	assert_eq(WorldBake.read_stamp().length(), 32)


## Auf einem anderen System rundet die letzte Stelle anders; das ist noch keine Änderung.
func test_comparison_ignores_rounding_only() -> void:
	var a := [{"p": Vector3(900.0, 1, 2), "n": &"bench", "c": Color.RED}, PackedVector3Array([Vector3.ONE, Vector3.UP]), INF]
	var b := [{"p": Vector3(900.0001, 1, 2), "n": &"bench", "c": Color(0.9999, 0, 0)}, PackedVector3Array([Vector3.ONE, Vector3(0, 1.0001, 0)]), INF]
	assert_true(Baker.alike(a, b))
	assert_false(Baker.alike(a, [a[0], PackedVector3Array([Vector3.ONE, Vector3(0, 1.1, 0)]), INF]))
	assert_false(Baker.alike(a, [a[0], PackedVector3Array([Vector3.ONE]), INF]))
	assert_false(Baker.alike(a[0], {"p": Vector3(900.0, 1, 2), "n": &"tree", "c": Color.RED}))
	assert_false(Baker.alike([1.0], [1]))
