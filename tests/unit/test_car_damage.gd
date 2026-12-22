extends GutTest
## Trefferliste, lose Teile und Netzverfeinerung für Schäden an Autos (alles ohne Szene).

const SIDE := Vector3(-0.98, 0.9, 0.0)
const IN := Vector3(1, 0, 0)


func test_treffer_eintragen_und_zu_schwache_weglassen() -> void:
	var d := CarDamage.new()
	assert_true(d.is_empty())
	assert_false(d.add(SIDE, IN, 0.01), "sieht man nicht")
	assert_false(d.add(SIDE, Vector3.ZERO, 0.5), "ohne Richtung")
	assert_false(d.add(Vector3(NAN, 0, 0), IN, 0.5), "kaputte Zahlen aus dem Netz")
	assert_true(d.add(SIDE, IN, 0.5))
	assert_eq(d.power.size(), 1)
	assert_almost_eq(d.power[0], 0.5, 0.003)
	assert_almost_eq(d.at[0].distance_to(SIDE), 0.0, 0.05)


func test_nahe_treffer_werden_ein_staerkerer() -> void:
	var d := CarDamage.new()
	d.add(SIDE, IN, 0.4)
	d.add(SIDE + Vector3(0, 0, 0.2), IN, 0.3)
	assert_eq(d.power.size(), 1, "20 cm daneben: derselbe Schaden")
	assert_almost_eq(d.power[0], 0.5, 0.01, "Stärken addieren sich wie Energien")
	d.add(SIDE + Vector3(0, 0, 0.1), Vector3(0, 0, 1), 0.3)
	assert_eq(d.power.size(), 2, "gleiche Stelle, andere Richtung: eigene Delle")
	d.add(SIDE + Vector3(0, 0, 1.2), IN, 0.3)
	assert_eq(d.power.size(), 3, "weit weg: eigene Delle")
	for i in 30:
		d.add(SIDE, IN, 0.9)
	assert_eq(d.power.size(), 3)
	assert_lte(d.power[0], 1.0, "nie stärker als 1")


func test_die_liste_bleibt_kurz_und_behaelt_das_schlimmste() -> void:
	var d := CarDamage.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	d.add(Vector3(0, 0.7, -2.4), Vector3(0, 0, 1), 1.0)
	for i in 200:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		d.add(Vector3(side * 0.98, rng.randf_range(0.4, 2.0), rng.randf_range(-2.3, 2.3)), Vector3(-side, 0, 0), rng.randf_range(0.05, 0.4))
	assert_lte(d.power.size(), CarDamage.MAX)
	assert_eq(d.power[0], 1.0, "der schwere Frontschaden wird nicht verdrängt")
	assert_almost_eq(d.at[0].z, -2.4, 0.01)


func test_breiter_aufprall_sind_zwei_dellen_aber_ein_stoss() -> void:
	var d := CarDamage.new(LooseParts.new())
	assert_true(d.take(CarDamage.Kind.WIDE, Vector3(0, 0.7, -2.4), Vector3(0, 0, 1), 1.0))
	assert_eq(d.power.size(), 2)
	assert_almost_eq(d.at[0].x, -d.at[1].x, 0.01, "links und rechts der Mitte")
	assert_almost_eq(absf(d.at[0].x), CarDamage.SIDE_BY_SIDE, 0.03)
	assert_eq(d.parts.stage(&"BumperFront"), LooseParts.Stage.LOOSE, "ein Aufprall, also erst lose")
	d.take(CarDamage.Kind.WIDE, Vector3(0, 0.7, -2.4), Vector3(0, 0, 1), 1.0)
	assert_eq(d.parts.stage(&"BumperFront"), LooseParts.Stage.OFF)


func test_schrammen_werden_kein_krater() -> void:
	var d := CarDamage.new()
	for i in 100:
		d.scrape(SIDE + Vector3(0, 0, i * 0.01), IN, 0.11)
	assert_lte(d.power.size(), 4)
	for p in d.power:
		assert_lt(p, 0.2)


## Host, Gast und Spielstand müssen dieselben Zahlen haben, sonst sehen alle etwas anderes.
func test_packen_verliert_nichts() -> void:
	var d := CarDamage.new(LooseParts.new())
	for h: Array in [[Vector3(0.333, 0.717, -2.41), Vector3(0.1, 0.2, 0.9), 0.77], [Vector3(-0.98, 1.234, 1.9), Vector3(1, -0.2, -0.3), 0.31],
			[Vector3(0.4, 0.8, 2.36), Vector3(0.1, 0.05, -1), 0.9], [Vector3(0.2, 2.1, 0.3), Vector3(0, -1, 0), 0.5]]:
		d.add(h[0], h[1], h[2])
	var bytes := d.pack()
	assert_lte(bytes.size(), 2 + CarDamage.MAX * CarDamage.BYTES + LooseParts.NAMES.size(), "höchstens 68 Byte")
	var e := CarDamage.new(LooseParts.new())
	e.unpack(bytes)
	assert_eq(e.at, d.at)
	assert_eq(e.dir, d.dir)
	assert_eq(e.power, d.power)
	assert_eq(e.parts.strain, d.parts.strain)
	assert_eq(e.pack(), bytes)
	for i in d.dir.size():
		assert_almost_eq(d.dir[i].length(), 1.0, 0.001)
	# Danach geht es auf beiden Seiten gleich weiter
	d.add(Vector3(0.5, 0.7, -2.4), Vector3(0, 0, 1), 0.4)
	e.add(Vector3(0.5, 0.7, -2.4), Vector3(0, 0, 1), 0.4)
	assert_eq(e.pack(), d.pack())


func test_kaputte_daten_ergeben_ein_heiles_auto() -> void:
	var d := CarDamage.new(LooseParts.new())
	for bytes: PackedByteArray in [PackedByteArray(), PackedByteArray([1]), PackedByteArray([9, 2, 3]), PackedByteArray([1, 200, 1, 2, 3])]:
		d.unpack(bytes)
		assert_true(d.is_empty(), str(bytes))


func test_aufprall_und_staerke() -> void:
	assert_eq(CarDamage.strength(1.0), 0.0, "Parkrempler im Schritttempo")
	assert_between(CarDamage.strength(20.0 / 3.6), 0.25, 0.45, "20 km/h: Delle")
	assert_gt(CarDamage.strength(50.0 / 3.6), 0.9, "50 km/h: Totalschaden, rein optisch")


func test_form_der_delle() -> void:
	var d := CarDamage.new()
	d.add(SIDE, IN, 1.0)
	var mid := d.push(d.at[0])
	assert_almost_eq(mid.x, CarDamage.DEPTH.y, 0.003, "in der Mitte am tiefsten, nach innen")
	assert_lt(d.push(SIDE + Vector3(0, 0, 0.5)).x, mid.x * 0.6)
	assert_eq(d.push(SIDE + Vector3(0, 0, 1.3)), Vector3.ZERO, "weiter weg bleibt das Blech gerade")
	assert_eq(d.push(Vector3(0.98, 0.9, 0.0)), Vector3.ZERO, "die andere Seite auch")


## Schilder verschwinden nicht im Blech, sondern liegen auf ihm auf.
func test_schild_liegt_auf_dem_blech() -> void:
	var d := CarDamage.new()
	var flat := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.972, 1.5, 0.9))
	assert_eq(d.lay(flat, Vector2(0.3, 0.27)), flat, "heil: genau da, wo es war")
	d.add(Vector3(-0.98, 1.3, 1.3), IN, 0.9)
	var laid := d.lay(flat, Vector2(0.3, 0.27))
	assert_gt(laid.origin.x, flat.origin.x + 0.01, "folgt dem Blech nach innen")
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var p := Vector3(c.x * 0.3, c.y * 0.27, 0.0)
		var skin := flat * p + d.push(flat * p)
		assert_lt((laid * p).x, skin.x + 0.02, "Ecke %s steckt nicht im Blech" % c)


# --- Shader ------------------------------------------------------------------------------------

func test_shader_kennt_dieselben_masse() -> void:
	var code := FileAccess.get_file_as_string("res://vehicles/damage/dents.gdshaderinc")
	assert_string_contains(code, "const int MAX_HITS = %d;" % CarDamage.MAX)
	assert_string_contains(code, "return mix(%s, %s, power);" % [String.num(CarDamage.RADIUS.x, 3), String.num(CarDamage.RADIUS.y, 3)])
	assert_string_contains(code, "return mix(%s, %s, power);" % [String.num(CarDamage.DEPTH.x, 3), String.num(CarDamage.DEPTH.y, 3)])


# --- Lose Teile --------------------------------------------------------------------------------

func test_erst_lose_dann_ab() -> void:
	var p := LooseParts.new()
	var front := Vector3(0.2, 0.6, -2.4)
	p.strike(front, 0.2)
	assert_eq(p.stage(&"BumperFront"), LooseParts.Stage.FIXED, "leichter Rempler")
	p.strike(front, 1.0)
	assert_eq(p.stage(&"BumperFront"), LooseParts.Stage.LOOSE, "auch der härteste Aufprall reißt sie nicht sofort ab")
	assert_eq(p.stage(&"BumperRear"), LooseParts.Stage.FIXED)
	assert_eq(p.stage(&"MirrorL"), LooseParts.Stage.FIXED)
	p.strike(front, 0.6)
	assert_eq(p.stage(&"BumperFront"), LooseParts.Stage.OFF)
	assert_eq(p.stage(&"PlateFront"), LooseParts.Stage.OFF, "das Kennzeichen hängt an der Stoßstange")
	assert_eq(p.missing(), 2.0)
	p.clear()
	assert_true(p.is_empty())


func test_spiegel_reisst_beim_entlangschrammen() -> void:
	var p := LooseParts.new()
	for i in 12:
		p.strike(Vector3(-0.98, 1.1, -1.0), 0.11)
	assert_eq(p.stage(&"MirrorL"), LooseParts.Stage.OFF)
	assert_eq(p.stage(&"MirrorR"), LooseParts.Stage.FIXED)


# --- Netze -------------------------------------------------------------------------------------

static func _plate(size: float) -> Array[Dictionary]:
	var m := BoxMesh.new()
	m.size = Vector3(size, size, 0.1)
	return MeshShaping.read(m)


static func _area(parts: Array[Dictionary]) -> float:
	var sum := 0.0
	for p in parts:
		for i in range(0, p.index.size(), 3):
			var a: Vector3 = p.at[p.index[i]]
			sum += (p.at[p.index[i + 1]] - a).cross(p.at[p.index[i + 2]] - a).length() * 0.5
	return sum


## Kanten, die nur an einem Dreieck hängen: Ein geschlossener Körper hat keine.
static func _open_edges(parts: Array[Dictionary]) -> int:
	var count := {}
	for p in parts:
		for i in range(0, p.index.size(), 3):
			for e in 3:
				var a: Vector3 = (p.at[p.index[i + e]] * 5000.0).round()
				var b: Vector3 = (p.at[p.index[i + (e + 1) % 3]] * 5000.0).round()
				var key := [a, b] if a < b else [b, a]
				count[key] = int(count.get(key, 0)) + 1
	return count.values().filter(func(n: int) -> bool: return n % 2 == 1).size()


func test_verfeinern_rund_um_den_treffer_ohne_risse() -> void:
	var plain := _plate(2.0)
	var ball := Vector4(0.3, 0.2, 0.05, 0.4)
	var fine := MeshShaping.refine(plain, PackedVector4Array([ball]))
	assert_almost_eq(_area(fine), _area(plain), 0.001, "die Fläche bleibt gleich")
	assert_eq(_open_edges(plain), 0)
	assert_eq(_open_edges(fine), 0, "keine Risse")
	var center := Vector3(ball.x, ball.y, ball.z)
	var inside := 0
	for i in range(0, fine[0].index.size(), 3):
		for e in 3:
			var a: Vector3 = fine[0].at[fine[0].index[i + e]]
			var b: Vector3 = fine[0].at[fine[0].index[i + (e + 1) % 3]]
			if a.distance_to(center) < ball.w and b.distance_to(center) < ball.w:
				inside += 1
				assert_lte(a.distance_to(b), MeshShaping.EDGE + 0.001)
	assert_gt(inside, 60, "in der Delle sitzen jetzt Punkte")
	assert_lt(fine[0].index.size() / 3, 1300, "weit weg bleibt das Netz grob")
	for n: Vector3 in fine[0].normal:
		assert_almost_eq(n.length(), 1.0, 0.01)


func test_kleine_delle_mitten_in_einem_grossen_dreieck() -> void:
	var fine := MeshShaping.refine(_plate(3.0), PackedVector4Array([Vector4(0.8, -0.7, 0.05, 0.2)]))
	var near := 0
	for p: Vector3 in fine[0].at:
		near += int(p.distance_to(Vector3(0.8, -0.7, 0.05)) < 0.2)
	assert_gt(near, 6, "auch ohne eine Kante in der Nähe wird geteilt")


func test_ohne_treffer_bleibt_das_netz_gleich() -> void:
	var plain := _plate(1.0)
	assert_eq(MeshShaping.refine(plain, PackedVector4Array())[0].index.size(), plain[0].index.size())


## Die Netze aus Blender haben auf den Türen Dreiecke von über einem Meter: Erst verfeinert gibt das Blech nach.
func test_jedes_auto_hat_nach_dem_unfall_genug_punkte() -> void:
	for id in CarLooks.cars().size():
		var data := CarLooks.car(id)
		var d := DamageSync.demo_car(data, 0.8, id)
		var fine := MeshShaping.refine(MeshShaping.read(TrafficVisual.mesh(data, "Near")), DentSkin.reach(d))
		for i in d.power.size():
			var r := lerpf(CarDamage.RADIUS.x, CarDamage.RADIUS.y, d.power[i])
			var points := 0
			for p in fine:
				for v: Vector3 in p.at:
					points += int(v.distance_to(d.at[i]) < r)
			assert_gt(points, 60, "%s: Treffer %d bei %s" % [data.id, i, d.at[i]])


func test_spiegel_und_kennzeichen_lassen_sich_herausloesen() -> void:
	var root := ModelLib.scene(VanModel.FILE)
	for e: Array in [["DoorL", 1.0], ["DoorR", 1.0], ["BumperFront", 0.0], ["Tailgate", 0.0]]:
		var mi := root.find_child(e[0], true, false) as MeshInstance3D
		var parts := MeshShaping.read(mi.mesh)
		var cut := MeshShaping.split(parts, func(c: Vector3, slot: String) -> bool:
			return absf(c.x + mi.position.x) > 1.03 and c.y + mi.position.y > 1.1 if e[1] > 0.0 else slot == "swf_plate")
		assert_false((cut[1] as Array).is_empty(), "%s: Teil gefunden" % e[0])
		var rest: Array[Dictionary] = []
		rest.assign(cut[0])
		var taken: Array[Dictionary] = []
		taken.assign(cut[1])
		assert_almost_eq(_area(rest) + _area(taken), _area(parts), 0.001, "%s: nichts geht verloren" % e[0])
		assert_between(_area(taken), 0.05, 0.45, "%s: nur das kleine Teil" % e[0])
	root.free()
