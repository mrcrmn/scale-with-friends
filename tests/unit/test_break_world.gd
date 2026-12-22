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
	root.add_child(Scenery.new(town))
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


func test_der_van_trifft_jedes_stueck_das_am_boden_steht() -> void:
	# Ein Pfosten hat nur ganz unten und ganz oben Ecken: Die Höhe dazwischen muss trotzdem zählen
	var missed := {}
	for p in index.pieces:
		if p.host or p.box.end.y < 0.25 or p.box.position.y > 0.4:
			continue
		var at := p.frame * p.low_box().get_center()
		var van := Transform3D(Basis(), Vector3(at.x, p.foot().y, at.z + BreakSync.HALF.z + 0.05))
		if not BreakHit.touches(van, BreakSync.HALF, Vector3(0, 0, -10), 1.0 / 120.0, p):
			missed[p.id] = p.low_box()
	assert_eq(missed, {})


func test_vom_getroffenen_stueck_bleibt_kein_hindernis() -> void:
	await wait_physics_frames(3)
	var space := root.get_world_3d().direct_space_state
	var solids := BreakSolids.new()
	var left := {}
	var hits := 0
	for p in index.pieces:
		if p.host == null:
			hits += solids.take(p, space)
	assert_gt(hits, 500, "die meisten hatten eine Kollision")
	await wait_physics_frames(3)
	for p in index.pieces:
		var low := p.low_box()
		if p.host or low.end.y < 0.5:
			continue
		# Kern des Stücks über dem Boden
		var probe := BoxShape3D.new()
		var from := maxf(low.position.y, 0.35)
		probe.size = Vector3(maxf(low.size.x * 0.8, 0.05), maxf(low.end.y - from, 0.05), maxf(low.size.z * 0.8, 0.05))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = probe
		q.transform = p.frame * Transform3D(Basis(), Vector3(low.get_center().x, (from + low.end.y) * 0.5, low.get_center().z))
		q.collision_mask = 1
		for hit in space.intersect_shape(q, 4):
			var col: Node = hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape))
			left["%s %s" % [p.id, p.foot().snappedf(0.1)]] = "%s %s %s" % [root.get_path_to(hit.collider), (col as CollisionShape3D).shape.get("size"), (col as CollisionShape3D).global_position.snappedf(0.1)]
	assert_eq(left, {})


func test_ampel_nimmt_lampen_mit() -> void:
	var masts := index.pieces.filter(func(p: BreakPiece) -> bool: return p.id == &"mast")
	assert_gt(masts.size(), 0)
	for p: BreakPiece in masts:
		assert_gt(p.bits.filter(func(b: BreakPiece.Bit) -> bool: return b.mat == null).size(), 5, "Linsen und Schein")
