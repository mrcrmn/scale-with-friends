extends GutTest
## Servergehäuse: jedes hat Modell, Kiste, Leuchten und Angebot, passt durch Einbau, Ausbau und
## Spielstand, und die Abstufung ist eine echte Wahl. Dazu Netzwerktechnik auf dem Rack und Hallenstrom.

const FILE := "servers.glb"
const R2 := &"server_racklord_2u"
const BUDGET := {
	&"server_margherita_1u": 6000, &"server_deskjockey_4u": 6000, &"server_octet_4u": 8000, &"server_monolith_8u": 8000,
	&"kiste_margherita": 1500, &"kiste_deskjockey": 1600, &"kiste_octet": 2400, &"kiste_monolith": 2400,
	&"HomeRouter": 2500, &"RackCrown": 2500, &"RackSwitch": 900, &"PatchPanel": 800, &"PatchCords": 2500, &"BlankPanel": 800,
	&"BlankPanelNote": 800, &"CrownLoom": 2500, &"CrownLoomHall": 2500, &"UpsCabinet": 4000, &"BatteryRack": 2500,
	&"BatteryRow": 1000, &"MainBoard": 6000, &"TransferSwitch": 2500, &"CableLadder": 500, &"LadderBracket": 200, &"CableDrop": 1200,
	&"Pipe": 100, &"PipeBend": 500, &"PipeClamp": 300, &"Generator": 8000, &"GeneratorPad": 300, &"GeneratorFeed": 1000,
	&"WallBox": 1200, &"Bollard": 900, &"JerryCan": 1200,
}


func _servers() -> Array:
	return ItemDB.all().filter(func(d: ItemData) -> bool: return d is HardwareData and (d as HardwareData).hardware_kind == &"server")


func _hw(id: StringName) -> HardwareData:
	return ItemDB.get_item(id) as HardwareData


func _sim() -> GameSim:
	return GameSim.new(SimConfig.from_site(SimConfig.load_site()))


func test_modelle_sind_da_und_im_budget() -> void:
	for id: StringName in BUDGET:
		var model: Node3D = autofree(ModelShelf.take(FILE, id))
		assert_not_null(model, "Modell %s" % id)
		if model:
			assert_between(_triangles(model), 20, BUDGET[id], "Dreiecke %s" % id)


func test_jedes_gehaeuse_hat_eine_leuchte_je_platz() -> void:
	assert_gte(_servers().size(), 5)
	for hw: HardwareData in _servers():
		var v: Node3D = autofree(ItemVisual.build(hw))
		var spots := Rack.led_spots(v, hw.gpu_slots)
		assert_eq(spots.size(), hw.gpu_slots, "Leuchten %s" % hw.id)
		var box := AABB(hw.size * -0.5, hw.size).grow(0.004)
		var seen := {}
		for at in spots:
			assert_true(box.has_point(at), "%s: Leuchte sitzt am Gehäuse" % hw.id)
			assert_lt(at.z, hw.size.z * -0.4, "%s: Leuchte sitzt vorn" % hw.id)
			seen[at.snapped(Vector3.ONE * 0.002)] = true
		assert_eq(seen.size(), hw.gpu_slots, "%s: keine zwei an einer Stelle" % hw.id)
		if hw.id != R2:
			assert_eq(ItemVisual.leds(v).size(), hw.gpu_slots, "%s nennt seine Leuchten selbst" % hw.id)


func test_gehaeuse_passt_ins_rack_und_in_seine_kiste() -> void:
	for hw: HardwareData in _servers():
		assert_lte(hw.size.y, hw.height_units * RackModel.UNIT_HEIGHT, "%s: Höhe" % hw.id)
		assert_lte(hw.size.x, Rack.OPENING, "%s: Breite" % hw.id)
		assert_lte(hw.size.z, Rack.DEPTH - 0.1, "%s: Tiefe" % hw.id)
		var id := Deliveries.crate_for(hw.id)
		assert_ne(id, hw.id, "%s kommt in einer Kiste" % hw.id)
		var crate := ItemDB.get_item(id)
		for axis in 3:
			assert_gt(crate.size[axis], hw.size[axis], "%s: Kiste umschließt den Inhalt" % hw.id)
		assert_gt(crate.weight_kg, hw.weight_kg, "%s: Kiste wiegt mehr" % hw.id)


func test_einbauen_bestuecken_speichern_ausbauen() -> void:
	for hw: HardwareData in _servers():
		var rack := RackModel.new()
		var sim := _sim()
		var unit := rack.first_free(hw.height_units, 20)
		assert_true(rack.place(1, hw.id, unit, hw.height_units, 0.9, hw.gpu_slots), "%s einbauen" % hw.id)
		assert_true(sim.add_server(1, hw.id, 0).ok, "%s in der Simulation" % hw.id)
		for i in hw.gpu_slots:
			assert_true(rack.install_gpu(1, 10 + i, 0.9), "%s: Platz %d" % [hw.id, i + 1])
			assert_true(sim.add_gpu(10 + i, 1, &"gpu_verdia", 0.9).ok, "%s: Platz %d in der Simulation" % [hw.id, i + 1])
		assert_false(rack.install_gpu(1, 99, 0.9), "%s: voll ist voll" % hw.id)
		assert_false(sim.add_gpu(99, 1, &"gpu_verdia", 0.9).ok, "%s: auch in der Simulation" % hw.id)
		# Über JSON wie im Spielstand
		var loaded := RackModel.new()
		loaded.from_dict(JSON.parse_string(JSON.stringify(rack.to_dict())))
		assert_eq(loaded.used_units(), hw.height_units, "%s: Höhe nach dem Laden" % hw.id)
		assert_eq(loaded.free_gpu_slots(1), 0, "%s: GPUs nach dem Laden" % hw.id)
		var again := _sim()
		again.load_dict(sim.to_dict())
		assert_almost_eq(float(again.pool.servers[1].wear), hw.base_failure_rate / R2_RATE, 0.001, "%s: Verschleiß nach dem Laden" % hw.id)
		assert_true(loaded.remove(1), "%s ausbauen" % hw.id)
		assert_true(loaded.can_place(unit, hw.height_units), "%s hinterlässt Platz" % hw.id)


const R2_RATE := ComputePool.SOLID_SERVER_RATE


## Kleiner = teurer je Platz, größer = günstiger, schwerer und schonender; Gebasteltes ist billig und frisst GPUs.
func test_abstufung_ist_eine_echte_wahl() -> void:
	var slim := _hw(&"server_margherita_1u")
	var r2 := _hw(R2)
	var octet := _hw(&"server_octet_4u")
	var mono := _hw(&"server_monolith_8u")
	var tower := _hw(&"server_deskjockey_4u")
	var ladder: Array[HardwareData] = [slim, r2, octet, mono]
	for i in ladder.size() - 1:
		var a := ladder[i]
		var b := ladder[i + 1]
		assert_gt(_per_slot(a), _per_slot(b), "%s kostet je Platz mehr als %s" % [a.id, b.id])
		assert_lt(a.price, b.price)
		assert_lt(a.weight_kg, b.weight_kg)
		assert_gte(a.base_failure_rate, b.base_failure_rate)
	assert_gt(r2.idle_kw / r2.gpu_slots, octet.idle_kw / octet.gpu_slots, "große Gehäuse sparen Leerlauf je Platz")
	assert_gt(octet.idle_kw / octet.gpu_slots, mono.idle_kw / mono.gpu_slots)
	for hw in ladder:
		assert_lt(_per_slot(tower), _per_slot(hw), "Bastelserver ist am billigsten")
		assert_gt(tower.base_failure_rate, hw.base_failure_rate * 3.0, "und am unzuverlässigsten")
	assert_lt(float(tower.gpu_slots) / tower.height_units, 1.0, "und braucht viel Platz im Rack")
	# Tragen: alles bis zum Octet geht allein, das große System nur zu zweit
	assert_true(_lifts(octet, 1) and _lifts(slim, 1) and _lifts(tower, 1))
	assert_false(_lifts(mono, 1), "allein nicht zu heben")
	assert_true(_lifts(mono, 2), "zu zweit geht es")
	assert_true(_lifts(ItemDB.get_item(&"kiste_monolith"), 2), "auch in der Kiste")


func test_solide_server_aendern_die_ausfallrate_nicht() -> void:
	var spec := SimConfig.hardware_spec(_hw(R2))
	assert_almost_eq(ComputePool.wear_of(spec), 1.0, 0.0001)
	assert_almost_eq(ComputePool.wear_of({}), 1.0, 0.0001, "ohne Angabe wie bisher")


func test_bastelserver_verliert_mehr_gpus() -> void:
	var failed := {}
	for id: StringName in [&"server_deskjockey_4u", R2, &"server_monolith_8u"]:
		var sim := _sim()
		for s in 200:
			sim.add_server(1000 + s, id)
			sim.add_gpu(5000 + s, 1000 + s, &"gpu_verdia", 0.9)
		for s in sim.pool.servers.values():
			s.powered = true
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		failed[id] = sim.pool.roll_failures(24.0 * 10.0, 1.0, rng).size()
	assert_gt(failed[&"server_deskjockey_4u"], failed[R2] * 2)
	assert_lt(failed[&"server_monolith_8u"], failed[R2])


func test_angebote_kommen_mit_dem_fortschritt() -> void:
	var sim := _sim()
	assert_false(sim.find_offer(&"server_deskjockey_4u").is_empty(), "gebraucht gibt es ab Start")
	for id: StringName in [&"server_margherita_1u", &"server_octet_4u", &"server_monolith_8u"]:
		assert_true(sim.find_offer(id).is_empty(), "%s noch nicht am Anfang" % id)
	assert_eq(int(sim.find_offer(R2).price), 4200, "der bekannte Server bleibt, wie er war")


func test_schrauben_liegen_auf_der_blende() -> void:
	for hw: HardwareData in _servers():
		var height := hw.size.y * MinigameOverlay.FACE_SCALE
		var seen := {}
		for i in hw.screw_count:
			var at := MinigameOverlay.screw_place(i, hw.screw_count, height)
			assert_lte(absf(at.y), height * 0.5, "%s: Schraube %d" % [hw.id, i])
			seen[at] = true
		assert_eq(seen.size(), hw.screw_count, "%s: jede an eigener Stelle" % hw.id)


# --- Oben auf dem Rack ------------------------------------------------------------------------

func test_aufsatz_waechst_mit_der_belegung() -> void:
	assert_eq(RackTop.stage_of(0, 0, true), 0, "leeres Rack bleibt leer")
	assert_eq(RackTop.stage_of(1, 1, false), 1, "am Anfang reicht ein Heimrouter")
	var last := 0
	for n in range(1, 9):
		var now := RackTop.stage_of(n, n * 2, false)
		assert_gte(now, last, "wird nie weniger")
		last = now
	assert_eq(last, 4)
	assert_eq(RackTop.stage_of(1, 1, true), 2, "in der Halle gleich mit Switch")
	for stage in range(2, 5):
		assert_eq(RackTop.panels(stage).size(), RackTop.UNITS)


func test_aufsatz_sitzt_ueber_dem_rack_und_unter_der_trasse() -> void:
	var rack: Rack = Rack.new()
	rack.site = Hall.SITE
	add_child_autofree(rack)
	var top := rack.get_node("Frame/Aufsatz") as RackTop
	assert_eq(top.get_child_count(), 0)
	for i in 6:
		rack.model.place(i + 1, R2, 1 + i * 2, 2, 0.9, 4)
	assert_eq(top.stage, 4)
	assert_eq(rack.model.first_free(30, 13), 13, "kein Einbauplatz geht verloren")
	assert_true(top.find_children("*", "CollisionObject3D", true, false).is_empty(), "nur Optik")
	for part: MeshInstance3D in top.get_children():
		var box := part.transform * part.get_aabb()
		if part.name.begins_with("CrownLoom"):
			continue   # die Kabel verschwinden im Durchlass und in der Trasse
		assert_gte(box.position.y, -0.001, "%s steht auf dem Dach" % part.name)
		assert_lt(Rack.HEIGHT + box.end.y, 2.42, "%s bleibt unter der Kabeltrasse" % part.name)
		assert_lte(absf(box.get_center().x) + box.size.x * 0.5, Rack.WIDTH * 0.5 + 0.001, "%s ragt nicht zur Seite" % part.name)


# --- Strom in der Halle -------------------------------------------------------------------------

func test_schraenke_lassen_racks_leisten_und_wege_frei() -> void:
	var hall := Rect2(-Hall.INNER.x * 0.5, -Hall.INNER.z * 0.5, Hall.INNER.x, Hall.INNER.z)
	var keep: Array[Rect2] = []
	for x: float in Hall.RACK_X:
		# Rack mit Platz davor, Leiste rechts daneben
		keep.append(Rect2(x - Rack.WIDTH * 0.5 - 0.3, hall.position.y, Rack.WIDTH + 0.6, 3.2))
		keep.append(Rect2(x + 0.75 - 0.3, hall.position.y, 0.6, 1.2))
	for s: float in [-1.0, 1.0]:
		keep.append(Rect2(s * (Hall.INNER.x * 0.5 - 0.5) - 0.5, 0.9, 1.0, 1.2))
	var feet := TechDecor.footprints()
	for i in feet.size():
		assert_true(hall.encloses(feet[i]), "Schrank %d steht in der Halle" % i)
		assert_lt(feet[i].end.y, hall.position.y + 1.0, "Schrank %d bleibt an der Rückwand" % i)
		for k in keep:
			assert_false(feet[i].intersects(k), "Schrank %d hält Racks und Leisten frei" % i)
		for j in range(i + 1, feet.size()):
			assert_false(feet[i].intersects(feet[j]), "Schränke %d und %d" % [i, j])


func test_batterien_werden_mehr() -> void:
	assert_eq(TechDecor.battery_rows(false, 0), 0, "vor dem Mieten leer")
	assert_eq(TechDecor.battery_rows(true, 0), 2)
	assert_gt(TechDecor.battery_rows(true, 24), TechDecor.battery_rows(true, 4))
	assert_eq(TechDecor.battery_rows(true, 500), TechDecor.SHELVES * TechDecor.BATTERIES_AT.size())


func test_aggregat_steht_auf_dem_hallengrundstueck() -> void:
	var at := TechDecor.GENERATOR_AT
	var pad := Rect2(at.x - TechDecor.PAD.z * 0.5, at.y - TechDecor.PAD.x * 0.5, TechDecor.PAD.z, TechDecor.PAD.x)
	assert_gt(pad.position.x, Hall.INNER.x * 0.5 + Hall.WALL, "neben der Halle")
	assert_lt(pad.end.y, Hall.INNER.z * 0.5, "Hof und Zufahrt bleiben frei")
	var yard := pad.grow(0.4)
	yard.position += Vector2(Hall.ORIGIN.x, Hall.ORIGIN.z)
	assert_true(TownPlan.RESERVED.any(func(r: Rect2) -> bool: return r.encloses(yard)), "andere Deko kommt dort nicht hin")


func test_technik_drinnen_nur_wenn_man_sie_sieht() -> void:
	assert_true(TechDecor.sees_inside(Vector3(3, 1.6, 2), false), "in der Halle")
	assert_false(TechDecor.sees_inside(Vector3(0, 1.6, 12), false), "vor dem geschlossenen Tor")
	assert_true(TechDecor.sees_inside(Vector3(0, 1.6, 12), true), "durchs offene Tor")
	assert_false(TechDecor.sees_inside(Vector3(0, 1.6, -20), true), "von hinten")
	assert_false(TechDecor.sees_inside(Vector3(0, 1.6, 80), true), "von weit weg")


func test_hallenstrom_baut_sich_auf_und_laeuft_an() -> void:
	var decor := TechDecor.new(DecorSpots.new(TownPlan.new(ValleyLayout.new())))
	add_child_autofree(decor)
	assert_not_null(decor._flap)
	assert_not_null(decor._lever)
	assert_eq(decor._batteries.size(), ModelLib.meshes(autofree(ModelShelf.take(FILE, &"BatteryRow"))).size())
	assert_eq(decor.running, 0.0)
	decor._refresh()
	assert_gt(decor._lever.rotation.z, 0.0, "Hebel steht auf GRID")
	decor.running = TechDecor.RUN_TIME   # start() ohne die Geräusche
	decor._refresh()
	assert_lt(decor._lever.rotation.z, 0.0, "Hebel steht auf GENSET")


func _per_slot(hw: HardwareData) -> float:
	return float(hw.price) / hw.gpu_slots


func _lifts(d: ItemData, carriers: int) -> bool:
	return d.weight_kg <= CarryModel.SOLO_CAPACITY_KG * CarryModel.LIFT_RESERVE * carriers


func _triangles(root: Node) -> int:
	var sum := 0
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		@warning_ignore("integer_division")
		sum += mi.mesh.get_faces().size() / 3
	return sum
