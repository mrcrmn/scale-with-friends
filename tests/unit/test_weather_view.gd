extends GutTest
## Darstellung des Wetters, soweit sie ohne Bild prüfbar ist: Dachkarte, Himmel, Blitz, Klang, Scheibe.

const ROOF := Vector3(-20.0, 3.0, -30.0)      ## Mitte eines Dachs, absichtlich bei negativen Koordinaten


class FakeWorld:
	extends Node3D
	var van: Van
	var day_night: DayNight


var _dn: DayNight


func after_all() -> void:
	if _dn:
		_dn.free()


func _roof(at: Vector3, size: Vector3) -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	Garage.solid(holder, size, at)


func _state(id: StringName) -> Dictionary:
	var w := Weather.new(SimConfig.weather(), 1)
	w.set_hold(id, 12.0)
	return w.at(12.0)


# --- Dachkarte -------------------------------------------------------------------------------

func _full(map: ShelterMap, eye: Vector3) -> void:
	var space := get_viewport().world_3d.direct_space_state
	while map.update(space, eye, 4000) > 0:
		pass


func test_dachkarte_kennt_dach_und_freien_himmel() -> void:
	_roof(ROOF, Vector3(8, 0.2, 6))
	await wait_physics_frames(2)
	var map := ShelterMap.new(0.75)
	_full(map, ROOF)
	for off: Vector2 in [Vector2.ZERO, Vector2(3.2, 2.2), Vector2(-3.2, -2.2)]:
		assert_almost_eq(map.height(Vector2(ROOF.x, ROOF.z) + off), 3.1, 0.02, "unter dem Dach %s" % off)
	assert_eq(map.height(Vector2(ROOF.x + 6.0, ROOF.z)), ShelterMap.OPEN, "daneben ist frei")
	assert_eq(map.pending(), 0)


func test_dachkarte_misst_beim_gehen_nur_den_neuen_streifen() -> void:
	await wait_physics_frames(1)
	var map := ShelterMap.new(1.0)
	_full(map, Vector3.ZERO)
	var space := get_viewport().world_3d.direct_space_state
	map.update(space, Vector3(1.0, 0, 0), 0)
	assert_eq(map.pending(), 0, "ein Schritt reicht noch nicht")
	map.update(space, Vector3(2.5, 0, 0), 0)
	assert_eq(map.pending(), 2 * ShelterMap.CELLS, "zwei neue Spalten")
	map.update(space, Vector3(2.5, 0, 0), 1)
	assert_eq(map.pending(), 2 * ShelterMap.CELLS - 1, "ein Strahl, ein Feld")


func test_dachkarte_laeuft_als_ring() -> void:
	assert_eq(ShelterMap.slot(Vector2i(0, 0)), Vector2i(0, 0))
	assert_eq(ShelterMap.slot(Vector2i(-1, -97)), Vector2i(95, 95), "auch links und oberhalb vom Ursprung")
	# % mit negativen Ganzzahlen rechnet nicht jeder Treiber gleich: Unter Windows regnete es so in die Halle
	assert_false((load("res://world/weather/rain.gdshader") as Shader).code.contains("%"), "Umlauf im Regen-Shader ohne %")


# --- Himmel ----------------------------------------------------------------------------------

func _look(id: StringName, hours: float, indoors := 0.0) -> Dictionary:
	if _dn == null:                       # einmal für alle: Der Himmel braucht zum Aufbauen am längsten
		_dn = DayNight.new()
		add_child(_dn)
	var dn := _dn
	dn.weather.now = _state(id)
	dn.weather.indoors = indoors
	dn.set_time(hours, 1)
	var env := dn.sky.environment
	return {"sun": dn.sky.sun_energy, "ambient": dn.sky.ambient_energy, "begin": env.fog_depth_begin, "end": env.fog_depth_end,
		"color": env.fog_light_color, "sky": dn.sky.cloud_intensity, "exposure": dn.sky.tonemap_exposure, "air": dn.sky.sky.atm_wavelengths}


func test_jede_lage_ergibt_ein_brauchbares_bild() -> void:
	for path: String in SimConfig.WEATHER:
		var id := StringName(path.get_file().get_basename())
		for hours: float in [13.0, 20.5, 1.0]:
			var l := _look(id, hours)
			assert_lt(l.begin, l.end, "%s um %s: Dunst beginnt vor seinem Ende" % [id, hours])
			assert_gt(l.exposure * l.ambient, 0.15, "%s um %s: nie ganz schwarz" % [id, hours])


func test_himmel_folgt_der_lage() -> void:
	var clear := _look(&"clear", 13.0)
	var rain := _look(&"rain", 13.0)
	var storm := _look(&"storm", 13.0)
	var fog := _look(&"fog", 13.0)
	var heat := _look(&"heat", 13.0)
	assert_lt(rain.sun, clear.sun * 0.4, "kaum Sonne im Regen")
	assert_lt(storm.sky, rain.sky, "Gewitter ist dunkler als Regen")
	assert_lt(fog.end, 150.0, "im Nebel endet die Sicht")
	assert_gt(clear.end, 1500.0)
	assert_gt(heat.color.r - heat.color.b, clear.color.r - clear.color.b, "Hitze ist gelblich")
	assert_lt(rain.air.x - rain.air.z, clear.air.x - clear.air.z, "verhangen grau statt blau")


func test_nebel_beginnt_erst_vor_der_tuer() -> void:
	assert_gt(_look(&"fog", 9.0, 1.0).begin, 10.0)
	assert_lt(_look(&"fog", 9.0).begin, 5.0)


# --- Regen und Blitz -------------------------------------------------------------------------

func test_regen_netz_hat_jede_staerke() -> void:
	var m := Rain.mesh(100, 3)
	var arrays := m.surface_get_arrays(0)
	var rank: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	assert_eq(rank.size(), 400)
	assert_almost_eq(rank[0].x, 0.005, 0.0001)
	assert_almost_eq(rank[396].x, 0.995, 0.0001, "bei halbem Regen fällt die Hälfte")


func test_blitz_ist_ein_einziger_puls() -> void:
	assert_eq(Lightning.pulse(0.0), 0.0)
	assert_almost_eq(Lightning.pulse(Lightning.RISE), 1.0, 0.001)
	assert_eq(Lightning.pulse(Lightning.RISE + Lightning.FALL), 0.0)
	var turns := 0
	var up := true
	for i in range(1, 100):
		var rising := Lightning.pulse(i * 0.01) > Lightning.pulse((i - 1) * 0.01)
		turns += 1 if rising != up else 0
		up = rising
	assert_eq(turns, 1, "einmal an, einmal aus, kein Flackern")


func test_blitz_haelt_sich_an_regler_und_bremse() -> void:
	var before: float = FxSettings.amount(&"lightning")
	var l := Lightning.new()
	add_child_autofree(l)
	FxSettings.shared().values[&"lightning"] = 0.0
	l.strike(1.0, Vector3(300, 0, 0), Vector3.ZERO, 1, 10.0)
	l.advance(0.05, 1.0)
	assert_eq(l.brightness, 0.0, "abgeschaltet bleibt es dunkel")
	FxSettings.shared().values[&"lightning"] = 1.0
	l.strike(1.0, Vector3(300, 0, 0), Vector3.ZERO, 1, 20.0)
	l.advance(0.4, 1.0)
	var late := l.brightness
	l.strike(1.0, Vector3(300, 0, 0), Vector3.ZERO, 1, 20.2)
	l.advance(0.01, 1.0)
	assert_lt(l.brightness, late + 0.001, "der zweite kommt zu früh und fällt aus")
	l.advance(2.0, 1.0)
	assert_eq(l.brightness, 0.0)
	FxSettings.shared().values[&"lightning"] = before


func test_blitzstrahl_reicht_bis_zum_boden() -> void:
	var foot := Vector3(400, 12, -100)
	var box := Lightning.bolt(foot, Vector3(0, 2, 0), 7).get_aabb()
	assert_almost_eq(box.position.y, foot.y, 0.1)
	assert_almost_eq(box.end.y, foot.y + Lightning.CLOUDS, 0.1)


# --- Klang -----------------------------------------------------------------------------------

func test_klang_nach_standort() -> void:
	var rain := _state(&"rain")
	var out := WeatherSound.mix(rain, 1.0, 0.0, INF)
	var room := WeatherSound.mix(rain, 0.0, 0.0, 1.5)
	var van := WeatherSound.mix(rain, 1.0, 1.0, INF)
	var tunnel := WeatherSound.mix(rain, 0.0, 0.0, 30.0)
	assert_eq(out[&"roof"], 0.0, "draußen trommelt nichts")
	assert_lt(room[&"rain"], out[&"rain"] * 0.5, "drinnen ist der Regen leiser")
	assert_gt(room[&"roof"], 0.0)
	assert_gt(van[&"roof"], room[&"roof"], "auf dem Blech ist es am lautesten")
	assert_eq(tunnel[&"roof"], 0.0, "unter dem Berg trommelt nichts")
	assert_lt(room.cutoff, out.cutoff * 0.1)
	assert_lt(room.thunder, out.thunder, "auch der Donner bleibt draußen")
	var clear := WeatherSound.mix(_state(&"clear"), 1.0, 0.0, INF)
	assert_eq([clear[&"rain"], clear[&"roof"], clear[&"wind"]], [0.0, 0.0, 0.0], "bei Sonne still")


func test_klang_uebersteuert_nicht() -> void:
	var peak := {}
	for id: StringName in [&"rain", &"roof", &"wind"]:
		var s := WeatherSound.load_loop(id)
		var data := s.data                # einmal holen: Jeder Zugriff auf s.data kopiert alles
		assert_eq(s.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		assert_eq(s.loop_end, data.size() / 2 - WeatherSound.TAIL, "%s endet vor dem Überhang" % id)
		var top := 0
		for i in range(0, data.size(), 2):
			top = maxi(top, absi(data.decode_s16(i)))
		peak[id] = top / 32768.0
		assert_lt(peak[id], 0.95)
		# Naht: Der erste Wert folgt auf den letzten wie jeder andere
		assert_eq(data.decode_s16(0), data.decode_s16(s.loop_end * 2), "%s läuft nahtlos weiter" % id)
	var storm := _state(&"storm")
	for place: Array in [[1.0, 0.0, INF], [0.0, 0.0, 1.5], [1.0, 1.0, INF]]:
		var m := WeatherSound.mix(storm, place[0], place[1], place[2])
		var sum := 0.0
		for id: StringName in peak:
			sum += float(m[id]) * float(peak[id])
		assert_lt(sum, 0.7, "Regen, Dach und Wind zusammen %s" % [place])


func test_donner_wird_mit_der_entfernung_leiser() -> void:
	assert_gt(WeatherSound.thunder_level(300.0, 1.0), WeatherSound.thunder_level(1200.0, 1.0))
	assert_gt(WeatherSound.thunder_level(3000.0, 0.5), 0.05, "ganz weg ist er nie")
	assert_lt(WeatherSound.thunder_level(10.0, 1.0), 1.0)


# --- Van -------------------------------------------------------------------------------------

func _van() -> Van:
	Van.ensure_input_actions()
	var van := Van.new()
	add_child_autofree(van)
	van.freeze = true
	return van


func test_scheibe_wird_nass_und_wieder_trocken() -> void:
	var van := _van()
	var w := Windscreen.new()
	add_child_autofree(w)
	w.mount(van)
	var glass := van.model.part(&"Windscreen")
	var plain := glass.get_active_material(0)
	w.advance(1.0, 0.8, van.global_position, 0.0)
	assert_almost_eq(w.wet, 1.0 / Windscreen.SOAK, 0.001)
	var wet := 0
	for i in glass.mesh.get_surface_count():
		wet += 1 if glass.get_active_material(i).next_pass != null else 0
	assert_eq(wet, 1, "Tropfen nur auf dem Glas")
	for i in 40:
		w.advance(1.0, 0.0, van.global_position, 0.0)
	assert_eq(w.wet, 0.0)
	assert_eq(glass.get_active_material(0), plain, "trocken kostet sie nichts mehr")


## Im Regen gegen etwas gefahren: Die Tropfen liegen auf dem gesprungenen Glas, jeder weitere Treffer kommt
## auch dort an, und trocken bleibt das gesprungene Glas.
func test_risse_sind_durch_die_tropfen_zu_sehen() -> void:
	var van := _van()
	var w := Windscreen.new()
	add_child_autofree(w)
	w.mount(van)
	var glass := van.model.part(&"Windscreen")
	w.advance(1.0, 0.8, van.global_position, 0.0)
	for hits in [1, 2]:
		van.damage.state.add(Vector3(0.2 * hits, 1.5, -1.7), Vector3(0, 0, 1), 0.4 + 0.2 * hits)
		van.damage.show_state()
		while not van.damage.settled():
			await wait_process_frames(2)
		w.advance(0.1, 0.8, van.global_position, 0.0)
		var pane := glass.get_active_material(Windscreen._pane(glass)) as ShaderMaterial
		assert_not_null(pane, "Glas mit Rissen")
		assert_not_null(pane.next_pass, "mit Tropfen")
		assert_eq(pane.get_shader_parameter(&"hit_count"), van.damage.state.power.size())
	for i in 40:
		w.advance(1.0, 0.0, van.global_position, 0.0)
	var dry := glass.get_active_material(Windscreen._pane(glass)) as ShaderMaterial
	assert_not_null(dry, "die Risse bleiben")
	assert_null(dry.next_pass, "die Tropfen nicht")


func test_wischer_laufen_nur_mit_fahrer_und_kehren_zurueck() -> void:
	var van := _van()
	var w := Windscreen.new()
	add_child_autofree(w)
	w.mount(van)
	w.advance(0.3, 1.0, van.global_position, 0.0)
	assert_eq(w.phase, 0.0, "ohne Fahrer bleiben sie liegen")
	van.seats.sit(1, 0)
	w.advance(0.3, 1.0, van.global_position, 0.0)
	assert_gt(w.phase, 0.0)
	var turned := van.model.part(&"WiperL").basis
	assert_false(turned.is_equal_approx(van.model.rest(&"WiperL").basis), "der Wischer bewegt sich")
	for i in 60:
		w.advance(0.1, 0.0, van.global_position, 0.0)
	assert_eq(w.phase, 0.0, "am Ende liegen sie wieder unten")
	assert_almost_eq(Windscreen.angle(PI), Windscreen.SWEEP, 0.0001)
	assert_almost_eq(Windscreen.angle(0.0), 0.0, 0.0001)


# --- Alles zusammen --------------------------------------------------------------------------

func test_haftung_nur_im_freien_schlechter() -> void:
	var before: GameSim = Game.sim
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 5))
	Game.sim.weather.set_hold(&"rain", Game.sim.clock.total_hours())
	var world := FakeWorld.new()
	add_child_autofree(world)
	world.van = _van()
	world.day_night = DayNight.new()
	world.add_child(world.day_night)
	var view := WeatherView.new(world)
	world.add_child(view)
	world.van.global_position = ROOF + Vector3.DOWN * 3.0
	view._read(Game.sim)
	view._look_up(1.0, world.van.global_position + Vector3.UP * 1.5)
	assert_almost_eq(view.van_grip(0.0), 1.0 - Weather.WET_PAVED, 0.001, "nasser Asphalt")
	assert_eq(view.outside, 1.0)
	_roof(ROOF + Vector3.UP, Vector3(14, 0.2, 14))
	await wait_physics_frames(2)
	view._look_up(1.0, world.van.global_position + Vector3.UP * 1.5)
	view._look_up(1.0, world.van.global_position + Vector3.UP * 1.5)
	assert_eq(view.van_grip(0.0), 1.0, "unter Dach trocken")
	assert_eq(view.outside, 0.0)
	Game.sim = before


func test_strassenlampen_spiegeln_nur_bei_naesse() -> void:
	var before: GameSim = Game.sim
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 5))
	var world := FakeWorld.new()
	add_child_autofree(world)
	world.day_night = DayNight.new()
	world.add_child(world.day_night)
	var porch := PorchLights.new()
	world.add_child(porch)
	porch.add(Vector3.ZERO, Vector3.BACK, 0.1, 18.0, 6.0)
	var lamp: OmniLight3D = porch.find_children("*", "OmniLight3D", true, false)[0]
	var plain := lamp.light_specular
	var view := WeatherView.new(world)
	world.add_child(view)
	for id: StringName in [&"rain", &"clear"]:
		Game.sim.weather.set_hold(id, Game.sim.clock.total_hours())
		view._read(Game.sim)
		assert_almost_eq(lamp.light_specular, WeatherView.LAMP_GLEAM if id == &"rain" else plain, 0.001, id)
	Game.sim = before
