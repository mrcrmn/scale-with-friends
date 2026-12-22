extends GutTest
## Einrichtung der Garage: Modelle vollständig und im Budget, Wege und Geräte bleiben frei, und die
## Andenken kommen mit den Meilensteinen dazu.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const FILE := "garage_decor.glb"
const MAX_TRIANGLES := 60000
const BLOB := 0.55                      ## Radius eines Blobs plus etwas Luft

## Muss frei bleiben (x, z von … bis …): dort wird gearbeitet, abgestellt oder gelaufen.
const KEEP_FREE := {
	"Rack und Platz davor": Rect2(1.4, -4.0, 1.2, 2.0),
	"Werkbank und Platz davor": Rect2(-3.5, -2.5, 1.6, 2.6),
	"Regal und Platz davor": Rect2(-2.45, -4.0, 1.6, 1.1),
	"Leiste 1": Rect2(2.75, -3.5, 0.6, 0.4),
	"Leiste 2": Rect2(-2.8, 0.25, 0.4, 0.7),
	"Leiste 3": Rect2(2.95, 2.25, 0.5, 0.7),
	"Platz am Sicherungskasten": Rect2(2.4, 2.15, 1.0, 0.95),
	"Platz am Whiteboard": Rect2(1.9, -0.4, 1.1, 1.6),
	"Platz am Spiegel": Rect2(2.2, -1.95, 1.3, 1.0),
	"Torschalter": Rect2(1.75, 2.9, 0.65, 1.1),
	"Toröffnung": Rect2(-1.7, 3.2, 3.4, 1.4),
	"Mitte zum Abstellen": Rect2(-1.3, -2.8, 3.5, 6.0),
}

## Wege des Ablauf-Tests (world/auto_test.gd) innerhalb der Garage.
const WALKS := [
	[Vector2(0.6, 3.4), Vector2(0.0, 5.2)],
	[Vector2(0.0, 5.4), Vector2(0.0, 2.6), Vector2(1.6, -1.4)],
	[Vector2(0.0, 2.6), Vector2(-1.4, 0.6)],
	[Vector2(-0.6, 3.4), Vector2(-0.4, 5.4)],
	[Vector2(-0.4, 5.0), Vector2(-0.6, 2.4), Vector2(-2.2, -1.0), Vector2(-1.8, -0.6)],
]


func test_alle_modelle_sind_da_und_werden_benutzt() -> void:
	var used := {}
	for piece in GaragePlan.PIECES:
		used[piece.model] = true
		assert_true(ModelShelf.has(FILE, piece.model), "fehlt: %s" % piece.model)
	for model: StringName in ModelShelf.names(FILE):
		assert_true(used.has(model), "steht nirgends: %s" % model)
	for line in GaragePlan.TEXTS:
		assert_true(used.has(line.model), "Text ohne Modell: %s" % line.text)


func test_dreiecke_im_budget() -> void:
	var total := 0
	for piece in GaragePlan.PIECES:
		total += _triangles(piece.model)
	assert_lt(total, MAX_TRIANGLES, "alles zusammen, auch was sich ablöst")


func test_alles_steht_im_raum() -> void:
	var room := AABB(Vector3(-3.505, -0.01, -4.005), Vector3(7.01, 2.82, 8.01))
	for piece in GaragePlan.PIECES:
		var box := _bounds(piece)
		assert_true(room.encloses(box), "%s ragt hinaus: %s" % [piece.model, box])
		if piece.has("box"):
			assert_almost_eq(box.position.y, 0.0, 0.03, "%s steht auf dem Boden" % piece.model)


func test_wege_und_geraete_bleiben_frei() -> void:
	for piece in GaragePlan.PIECES:
		var area := GaragePlan.footprint(piece)
		if not area.has_area():
			continue
		for spot: String in KEEP_FREE:
			assert_false(area.intersects(KEEP_FREE[spot]), "%s steht im Weg: %s" % [piece.model, spot])
		for walk: Array in WALKS:
			for i in walk.size() - 1:
				assert_gt(_distance(area, walk[i], walk[i + 1]), BLOB, "%s am Weg %s" % [piece.model, walk[i]])


func test_nichts_steht_ineinander() -> void:
	for a in GaragePlan.PIECES.size():
		for b in range(a + 1, GaragePlan.PIECES.size()):
			var one := GaragePlan.PIECES[a]
			var two := GaragePlan.PIECES[b]
			if _never_together(one, two):
				continue
			var x := GaragePlan.footprint(one)
			var y := GaragePlan.footprint(two)
			assert_false(x.has_area() and y.has_area() and x.intersects(y), "%s in %s" % [one.model, two.model])


func test_stufen_kommen_und_gehen() -> void:
	assert_true(GaragePlan.is_stage_shown(GaragePlan.ALWAYS, GaragePlan.ALWAYS, {}))
	assert_false(GaragePlan.is_stage_shown(&"seed", GaragePlan.ALWAYS, {}))
	assert_true(GaragePlan.is_stage_shown(&"seed", GaragePlan.ALWAYS, {&"seed": true}))
	assert_true(GaragePlan.is_stage_shown(GaragePlan.ALWAYS, &"team", {&"team": false}))
	assert_false(GaragePlan.is_stage_shown(GaragePlan.ALWAYS, &"team", {&"team": true}), "die traurige Pflanze geht")


func test_jede_stufe_bringt_etwas() -> void:
	var known := GaragePlan.flags(GameSim.new(Fixture.config()))
	for stage in GaragePlan.STAGES:
		if stage != GaragePlan.ALWAYS:
			assert_true(known.has(stage), "%s gibt es in der Simulation" % stage)
		assert_true(GaragePlan.PIECES.any(func(p: Dictionary) -> bool: return p.get("from", GaragePlan.ALWAYS) == stage), "%s bringt Deko" % stage)
	for piece in GaragePlan.PIECES:
		assert_has(GaragePlan.STAGES, piece.get("from", GaragePlan.ALWAYS))
		assert_has(GaragePlan.STAGES, piece.get("until", GaragePlan.ALWAYS))


func test_neues_spiel_zeigt_nur_die_grundausstattung() -> void:
	var sim := GameSim.new(Fixture.config())
	var reached := GaragePlan.flags(sim)
	for piece in GaragePlan.PIECES:
		assert_eq(GaragePlan.is_shown(piece, reached), not piece.has("from"), String(piece.model))
	sim.funding.seed_done = true
	var neon := GaragePlan.PIECES.filter(func(p: Dictionary) -> bool: return p.model == &"neon")
	assert_true(GaragePlan.is_shown(neon[0], GaragePlan.flags(sim)))
	assert_eq(GaragePlan.flags(null), {}, "ohne Spiel nur die Grundausstattung")


func test_garage_folgt_dem_spielstand() -> void:
	var before := Game.sim
	Game.sim = GameSim.new(Fixture.config())
	var decor := GarageDecor.new()
	add_child_autofree(decor)
	var neon := _stage_node(decor, &"seed")
	assert_false(neon.visible)
	assert_true(_colliders(decor, &"team").all(func(c: CollisionShape3D) -> bool: return not c.get_parent().get_parent().visible))
	Game.sim.funding.seed_done = true
	Game.sim.brand.company = "Test & Söhne"
	decor._refresh(true)
	assert_true(neon.visible)
	var texts := neon.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text)
	assert_has(texts, "Test & Söhne", "der Scheck ist auf die Firma ausgestellt")
	Game.sim.clock.hours = 15.5
	decor._refresh(true)
	assert_almost_eq(decor._hour.rotation.z, -TAU * 3.5 / 12.0, 0.001, "halb vier")
	assert_almost_eq(absf(decor._minute.rotation.z), PI, 0.001)
	Game.sim = before


func test_schatten_kosten_einen_zeichenaufruf_je_stufe() -> void:
	var decor := GarageDecor.new()
	add_child_autofree(decor)
	for stage in decor._stages:
		var casting := 0
		for mi: MeshInstance3D in (stage.node as Node3D).find_children("*", "MeshInstance3D", true, false):
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casting += mi.mesh.get_surface_count()
		assert_lt(casting, 2, "Stufe ab „%s“ bis „%s“" % [stage.from, stage.until])


func _stage_node(decor: GarageDecor, from: StringName) -> Node3D:
	return decor._stages.filter(func(s: Dictionary) -> bool: return s.from == from)[0].node


func _colliders(decor: GarageDecor, from: StringName) -> Array:
	return _stage_node(decor, from).find_children("*", "CollisionShape3D", true, false)


## Beide lösen sich ab: das eine verschwindet mit dem Meilenstein, der das andere bringt.
func _never_together(a: Dictionary, b: Dictionary) -> bool:
	for pair: Array in [[a, b], [b, a]]:
		if pair[0].has("until") and pair[0].until == pair[1].get("from", GaragePlan.ALWAYS):
			return true
	return false


func _triangles(model: StringName) -> int:
	var n := 0
	for part: Dictionary in DecorSet._model_parts(FILE, model):
		for i in (part.mesh as Mesh).get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(i)
			var index = arrays[Mesh.ARRAY_INDEX]
			n += (index.size() if index else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return n


func _bounds(piece: Dictionary) -> AABB:
	var out := AABB()
	for part: Dictionary in DecorSet._model_parts(FILE, piece.model):
		for i in (part.mesh as Mesh).get_surface_count():
			for v: Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = GaragePlan.pose(piece) * (part.xf * v)
				out = AABB(p, Vector3.ZERO) if out == AABB() else out.expand(p)
	return out


func _distance(area: Rect2, a: Vector2, b: Vector2) -> float:
	var best := INF
	for i in 41:
		var p := a.lerp(b, i / 40.0)
		best = minf(best, p.distance_to(p.clamp(area.position, area.end)))
	return best
