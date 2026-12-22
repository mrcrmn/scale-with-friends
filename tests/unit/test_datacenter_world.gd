extends GutTest
## Rechenzentrum in der Welt: Was bei welchem Baufortschritt steht, ob man überall durchkommt, und dass
## Laden oder spätes Beitreten denselben Stand zeigt wie zusehen.

const BODY := 0.45
const STEP := 0.25


func after_each() -> void:
	Game.stop()


func _boxes(progress: float) -> Array:
	var out := []
	for part in DatacenterPlan.all_parts():
		if DatacenterPlan.stands(part, progress):
			for b: Array in DatacenterPlan.solids(part):
				out.append([part, b[0], b[1]])
	return out


## Teil, an das ein Blob mit den Füßen auf p stößt; leer = frei. Auf flache Teile (Podest, Dielen) steigt er hinauf.
func _hit(boxes: Array, p: Vector3, radius := BODY) -> String:
	for b: Array in boxes:
		var half: Vector3 = (b[2] as Vector3) * 0.5
		var d := (p + Vector3.UP * 0.7 - (b[1] as Vector3)).abs()
		var top := (b[1] as Vector3).y + half.y
		if top > STEP and d.x < half.x + radius and d.z < half.z + radius and d.y < half.y + 0.6:
			return b[0]
	return ""


func _building() -> Datacenter:
	Game.start()
	var d := Datacenter.new()
	add_child_autofree(d)
	return d


func _put_progress(d: Datacenter, p: float) -> void:
	var s := Game.sim.sites.get_site(Datacenter.SITE)
	if p >= 1.0:
		Game.sim.sites.rent(Datacenter.SITE)
	else:
		s.ready_h = Game.sim.time_h + float(s.build_h) * (1.0 - p)
	d.refresh()


func test_jedes_teil_hat_seine_stufe_und_sein_modell() -> void:
	var model := ModelLib.scene(Datacenter.FILE)
	autofree(model)
	for part in DatacenterPlan.all_parts():
		assert_not_null(model.find_child(part, true, false), part)
		assert_between(DatacenterPlan.starts(part), 0.0, 1.0, part)
	for part: String in DatacenterPlan.SOLIDS:
		assert_has(DatacenterPlan.all_parts(), part)


func test_die_baustelle_waechst_und_raeumt_am_ende_auf() -> void:
	var last := -1
	for i in 101:
		var p := i / 100.0
		var house := DatacenterPlan.all_parts().filter(func(part: String) -> bool:
			return not DatacenterPlan.SITE_PARTS.has(part) and DatacenterPlan.stands(part, p)).size()
		assert_gte(house, last, "bei %.2f verschwindet nichts wieder" % p)
		last = house
	for part: String in DatacenterPlan.SITE_PARTS:
		assert_false(DatacenterPlan.stands(part, 1.0), "%s ist zur Eröffnung weg" % part)
	assert_true(DatacenterPlan.stands("SiteFence", 0.0), "der Bauzaun steht vom ersten Tag an")
	assert_false(DatacenterPlan.stands("Slab", 0.0))
	assert_gt(DatacenterPlan.starts("Wall0"), DatacenterPlan.starts("Steel3"), "erst Stahl, dann Wände")
	assert_gt(DatacenterPlan.starts("Roof"), DatacenterPlan.starts("Wall3"))


func test_durch_tor_und_gasse_kommt_man_in_jeder_bauphase() -> void:
	for p: float in [0.0, 0.05, 0.15, 0.25, 0.4, 0.5, 0.6, 0.75, 0.9, 0.99, 1.0]:
		var boxes := _boxes(p)
		for z in range(-11, 40):
			for x: float in [-1.6, 0.0, 1.6]:
				assert_eq(_hit(boxes, Vector3(x, 0.0, z)), "", "Fortschritt %.2f, Weg bei x %.1f z %d" % [p, x, z])


func test_in_den_leitstand_und_zu_den_reihen_ist_platz() -> void:
	var boxes := _boxes(1.0)
	for spot in 24:
		var at := DatacenterPlan.row_place(spot).origin
		assert_eq(_hit(boxes, at + Vector3(0, 0, 1.75)), "", "vor Reihe %d" % (spot + 1))
		for x: float in [-2.6, 0.0, 2.6]:
			assert_eq(_hit(boxes, at + Vector3(x, 0, 0), 0.6), "", "auf Platz %d steht nichts" % (spot + 1))
	assert_eq(_hit(boxes, Datacenter.BREAKER - Vector3(0, 1.5, 0.7)), "", "vor dem Sicherungskasten")
	assert_eq(_hit(boxes, DatacenterPlan.PARCEL_SPOT * Vector3(1, 0, 1), 0.9), "", "Pakete haben Platz")
	for at: Vector2 in [Vector2(-6.6, 12.0), Vector2(-8.0, 12.3), Vector2(-9.4, 12.6), Vector2(-12.6, 13.2), Vector2(-14.0, 13.2), Vector2(-15.6, 12.4)]:
		assert_eq(_hit(boxes, Vector3(at.x, 0.0, at.y)), "", "im Leitstand bei %s" % at)


func test_wer_im_weg_steht_landet_draussen() -> void:
	for part in DatacenterPlan.all_parts():
		for b: Array in DatacenterPlan.solids(part):
			var c: Vector3 = b[0]
			var foot := maxf(c.y - (b[1] as Vector3).y * 0.5, 0.0)
			if foot > 1.0:
				continue
			var q := DatacenterPlan.push_out(part, Vector3(c.x + 0.05, foot, c.z + 0.02), BODY)
			var own := DatacenterPlan.solids(part).map(func(e: Array) -> Array: return [part, e[0], e[1]])
			assert_eq(_hit(own, q * Vector3(1, 0, 1), BODY - 0.05), "", "%s bei %s" % [part, c])


func test_traeger_laeuft_nirgends_gegen() -> void:
	var last := DatacenterCrew.haul(0.0)
	for i in 1200:
		var pose := DatacenterCrew.haul(i * 0.1)
		assert_lt((pose.at as Vector3).distance_to(last.at), 0.3, "kein Sprung bei %.1f s" % (i * 0.1))
		last = pose
	for p: float in [0.1, 0.2, 0.4, 0.6, 0.8, 0.95]:
		var boxes := _boxes(p)
		for i in 120:
			assert_eq(_hit(boxes, DatacenterCrew.haul(i * 0.5).at, 0.3), "", "Träger bei %.2f" % p)
		for who: int in [0, 2]:
			assert_eq(_hit(boxes, DatacenterCrew.builder_pose(who, 12.0, p).at, 0.3), "", "Arbeiter %d bei %.2f" % [who, p])


func test_belag_folgt_dem_bau() -> void:
	var hall := Vector3(0, 0, 0)
	assert_eq(DatacenterPlan.ground(hall, -1.0), &"", "vor dem Kauf ist hier Wiese")
	assert_eq(DatacenterPlan.ground(hall, 0.05), &"earth")
	assert_eq(DatacenterPlan.ground(hall, 0.5), &"concrete")
	assert_eq(DatacenterPlan.ground(Vector3(0, 0, 25), 0.5), &"", "vor dem Bauzaun bleibt die Wiese")
	assert_eq(DatacenterPlan.ground(Vector3(0, 0, 25), 1.0), &"concrete")
	for pad in DatacenterPlan.TRAILER_PADS:
		assert_eq(DatacenterPlan.ground(pad.origin, 1.0), &"asphalt_new")
	assert_eq(DatacenterPlan.ground(Vector3(0, 0, 80), 1.0), &"")


func test_gebaeude_zeigt_den_stand_der_simulation() -> void:
	var d := _building()
	assert_false(d.started(), "am Anfang nur ein Bauplatz")
	assert_false((d.parts["SiteFence"] as Node3D).visible)
	assert_true(d.door.locked())
	_put_progress(d, 0.6)
	assert_true((d.parts["Wall0"] as Node3D).visible)
	assert_true((d.parts["SiteCrane"] as Node3D).visible)
	assert_false((d.parts["Roof"] as Node3D).visible)
	assert_eq((d.parts["Roof"] as Node3D).process_mode, Node.PROCESS_MODE_DISABLED, "was nicht steht, hält niemanden auf")
	assert_true(d.door.locked(), "abgeschlossen, bis es fertig ist")
	assert_true(d.door.open, "steht aber offen: niemand wird eingesperrt")
	_put_progress(d, 1.0)
	assert_true((d.parts["Roof"] as Node3D).visible)
	assert_false((d.parts["SiteCrane"] as Node3D).visible)
	assert_false(d.door.locked())
	assert_true(d.turnkey.racks.size() == 24)


func test_spaeter_dazu_sieht_dasselbe() -> void:
	for p: float in [0.0, 0.33, 0.77, 1.0]:
		var watched := _building()
		for q: float in [0.0, 0.33, 0.77, 1.0]:
			if q <= p:
				_put_progress(watched, q)
		var saved := Game.sim.to_dict()
		Game.stop()
		Game.start()
		Game.sim.load_dict(saved)
		var late := Datacenter.new()
		add_child_autofree(late)
		assert_almost_eq(late.progress, watched.progress, 0.001)
		for part: String in watched.parts:
			assert_eq((late.parts[part] as Node3D).process_mode, (watched.parts[part] as Node3D).process_mode, "%s bei %.2f" % [part, p])
		Game.stop()


func test_abgaenge_haengen_nur_ueber_ausgepackten_reihen() -> void:
	var d := _building()
	_put_progress(d, 1.0)
	var spots := TurnkeyFloor.spots_at(Datacenter.SITE)
	Game.sim.floor_racks.place(&"airow_colony", "Colony", 1.0, Datacenter.SITE)
	d.refresh()
	assert_eq(d._taps.size(), 0, "über einer Kiste hängt noch nichts")
	Game.sim.floor_racks.unpack(spots[0])
	d.refresh()
	assert_eq(d._taps.keys(), [spots[0]])
	Game.sim.floor_racks.clear(spots[0], Game.sim.pool)
	d.refresh()
	assert_eq(d._taps.size(), 0)


func test_aussenlampen_brennen_nachts_und_nur_wo_sie_haengen() -> void:
	for row: Array in DatacenterLife.PORCH:
		assert_true(row[0] in DatacenterPlan.all_parts(), "Bauteil %s" % row[0])
	var d := _building()
	Game.sim.clock.hours = 23.0
	for p: float in [0.3, 0.9999, 1.0]:
		_put_progress(d, p)
		d.life._process(0.1)
		for row: Array in d.life._porch:
			assert_eq((row[1] as OmniLight3D).visible, d.stands(row[0]), "%s bei %.2f" % [row[0], p])
	Game.sim.clock.hours = 12.0
	d.life._process(0.1)
	for row: Array in d.life._porch:
		assert_false((row[1] as OmniLight3D).visible, "mittags aus")


func test_leute_stehen_auf_dem_gelaende() -> void:
	var d := _building()
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = d.to_global(Vector3(0, 2, 0))
	cam.make_current()
	Game.sim.clock.hours = 12.0
	_put_progress(d, 0.5)
	d.crew._process(0.1)
	assert_eq(d.crew._builders.size(), DatacenterCrew.BUILDERS.size())
	for i in d.crew._builders.size():
		var at := d.to_local(d.crew._builders[i].global_position)
		assert_true(DatacenterPlan.LOT.has_point(Vector2(at.x, at.z)), "Bauarbeiter %d bei %s" % [i, at])
	_put_progress(d, 1.0)
	d._process(0.1)
	d.crew._process(0.1)
	assert_almost_eq(d.to_local(d.crew._operator.global_position), DatacenterCrew.DESK, Vector3.ONE * 0.05)


func test_schatten_der_naechsten_lampe() -> void:
	assert_eq(DatacenterLife.near_lamp(Vector3(0, 0, 40), 2), -1, "draußen zeichnet keine")
	for i in DatacenterLife.LAMPS.size():
		assert_eq(DatacenterLife.near_lamp(DatacenterLife.LAMPS[i] * Vector3(1, 0, 1), -1), i)
	assert_eq(DatacenterLife.near_lamp(Vector3(-0.5, 0, 5), 3), 3, "in der Gasse springt der Schatten nicht hin und her")
	assert_eq(DatacenterLife.near_lamp(Vector3(-6.0, 0, 5), 3), 2)


## Der Nebel von Sky3D bewegt sich immer: Teilt er sich eine Ebene mit dem Gebäude, zeichnen die Lampen in jedem Bild neu.
func test_schattenebenen_gehoeren_nur_dem_rechenzentrum() -> void:
	var fog: int = (load("res://addons/sky_3d/src/SkyDome.gd") as Script).get_property_default_value("fog_layers")
	assert_gt(fog, 0)
	assert_eq(fog & (DatacenterLife.HOUSE_LAYER | DatacenterLife.ACTOR_LAYER), 0)


func test_huelle_haelt_das_licht_in_der_halle() -> void:
	var hits := func(from: Vector3, to: Vector3) -> bool:
		return DatacenterPlan.shell().any(func(b: AABB) -> bool: return b.intersects_segment(from, to) != null)
	for lamp in DatacenterLife.LAMPS:
		for i in 48:
			for y: float in [0.3, 2.0, 5.0, 12.0]:
				var out := Vector3(cos(TAU * i / 48.0) * 40.0, y, sin(TAU * i / 48.0) * 40.0)
				var t := (DatacenterPlan.INNER.z * 0.5 + 0.15 - lamp.z) / (out.z - lamp.z)
				var at := lamp.lerp(out, t)
				var door := out.z > 14.0 and absf(at.x) < DatacenterPlan.DOOR_WIDTH * 0.5 + 0.2 and at.y < DatacenterPlan.DOOR_HEIGHT + 0.2
				assert_true(door or hits.call(lamp, out), "Licht dringt von %s nach %s" % [lamp, out])
	assert_false(hits.call(Vector3(0, 2, 5), Vector3(0, 2, 30)), "durch das Tor scheint es hinaus")


func test_schattennetz_ist_ein_einziger_aufruf() -> void:
	var d := _building()
	var net := d.life._inside.get_node("Schattennetz") as MeshInstance3D
	assert_eq(net.mesh.get_surface_count(), 1)
	assert_eq(net.layers, DatacenterLife.HOUSE_LAYER)
	assert_gt(net.mesh.get_faces().size(), 30000)
