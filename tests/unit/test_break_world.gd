extends GutTest
## Umfahren in der echten Karte: Was steht wo im Netz, und passt es zu dem, was gezeichnet wird?

## Modelle in Häusern: kein Van, keine Klasse
const INDOORS := ["garage_decor.glb", "hall_decor.glb", "interior.glb", "items.glb", "tools.glb", "servers.glb", "gpus.glb", "rack.glb", "power.glb", "ai_racks.glb", "drinks.glb"]

var index := BreakIndex.new()
var valley := ValleyLayout.new()
var root := Node3D.new()


func before_all() -> void:
	BreakMark.index = index
	add_child(root)
	var town := TownPlan.new(valley)
	var ground := GroundPlan.new(town)
	var places := Places.new(valley, town)
	var signs := SignPlan.new(town, places.signed(), ground.ways)
	var plan := StreetPlan.new(town, ground, StreetPlan.SEED, signs)
	root.add_child(Street.new(plan))
	root.add_child(RoadSigns.new(valley, town, signs))
	root.add_child(Signals.new(valley, town))
	var nature := NaturePlan.new(valley, town)
	var garage := Node3D.new()
	var hall := Node3D.new()
	root.add_child(garage)
	root.add_child(hall)
	root.add_child(Decor.new(DecorSpots.new(town, nature, plan), garage, hall))
	BreakMark.index = null
	index.settle(valley.height)


func after_all() -> void:
	root.free()


func test_alles_aufgestellte_hat_eine_klasse() -> void:
	var missing := index.unknown.keys().filter(func(k: String) -> bool: return not k.get_slice("/", 0) in INDOORS)
	assert_eq(missing, [], "gehört in data/breakage/")
	assert_gt(index.pieces.size(), 1000)


func test_ecken_im_netz_gehoeren_zum_stueck() -> void:
	var seen := {}
	for p in index.pieces:
		for b in p.bits:
			var key := [p.id, b.multi != null]
			if seen.has(key):
				continue
			seen[key] = true
			if b.multi:
				assert_between(b.index, 0, b.multi.instance_count - 1, p.id)      # ohne Grafikkarte merkt sich eine MultiMesh keine Lagen
				continue
			var drawn: PackedVector3Array = b.mesh.surface_get_arrays(b.surface)[Mesh.ARRAY_VERTEX]
			var own: PackedVector3Array = b.xf * (b.source[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			assert_eq(own.size(), b.count)
			for i in [0, b.count / 2, b.count - 1]:
				assert_almost_eq(drawn[b.first + i], own[i], Vector3.ONE * 0.01, "%s Ecke %d" % [p.id, i])
	assert_gt(seen.size(), 60, "viele verschiedene Modelle")


func test_positionen_liegen_vorn_im_eckpuffer() -> void:
	# BreakPiece schreibt 12 Byte je Ecke ab first: Das stimmt nur ohne gepackte Eckpunkte
	for p in index.pieces.slice(0, 400):
		for b in p.bits:
			if b.mesh:
				assert_eq(b.mesh.surface_get_format(b.surface) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES, 0, p.id)


func test_stuecke_sind_eindeutig_zu_finden() -> void:
	var lost := []
	for p in index.pieces:
		if p.host == null and index.find(p.id, p.foot()) != p:
			lost.append([p.id, p.foot()])
	assert_lt(lost.size(), 8, "gleiche Modelle fast am selben Fleck: %s" % [lost])


func test_schilder_haengen_an_ihrem_pfosten() -> void:
	var boards := index.pieces.filter(func(p: BreakPiece) -> bool: return p.id == &"post")
	assert_gt(boards.size(), 20)
	for p: BreakPiece in boards:
		assert_gt(p.box.end.y, 1.5, "Schild gehört dazu")
		assert_lt(p.low_box().size.x, 0.4, "unten nur der Pfosten")


func test_ampel_nimmt_lampen_mit() -> void:
	var masts := index.pieces.filter(func(p: BreakPiece) -> bool: return p.id == &"mast")
	assert_gt(masts.size(), 0)
	for p: BreakPiece in masts:
		assert_gt(p.bits.filter(func(b: BreakPiece.Bit) -> bool: return b.mat == null).size(), 5, "Linsen und Schein")
