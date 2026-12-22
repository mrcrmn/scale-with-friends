extends GutTest
## Kühlgeräte mit eigenen Werten: Leistung und Strom je Gerät, gemischte Räume, Sicherungen, die Halle
## mit Reihenkühlern und alte Spielstände.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const NEW_DEVICES: Array[StringName] = [&"fan_gale", &"ac_portable", &"ac_inverter", &"ac_industrial", &"ac_row"]
const HALL := &"hall"


func test_die_ersten_geraete_behalten_ihre_werte() -> void:
	for pair: Array in [[&"fan_frostbyte", &"fan"], [&"ac_split", &"ac"]]:
		var spec := SimConfig.hardware_spec(ItemDB.get_item(pair[0]))
		for key: String in Cooling.STANDARD[pair[1]]:
			assert_eq(spec[key], Cooling.STANDARD[pair[1]][key], "%s %s" % [pair[0], key])


func test_jedes_neue_geraet_hat_werte_karton_und_angebot() -> void:
	var catalog: CatalogData = load("res://data/catalog/cooling.tres")
	var offered := catalog.entries.map(func(e: CatalogEntry) -> StringName: return e.item.id)
	for id in NEW_DEVICES:
		var spec := _spec(id)
		assert_gt(float(spec.power_kw), 0.0, "%s zieht Strom" % id)
		assert_gt(float(spec.noise), 0.0, "%s ist zu hören" % id)
		assert_gt(float(spec.airflow if spec.kind == &"fan" else spec.cool_kw), 0.0, "%s wirkt" % id)
		assert_has(offered, id, "%s gibt es zu kaufen" % id)
		var crate := Deliveries.parcel_for({"item_id": id, "id": 1})
		assert_eq((ItemDB.get_item(crate.id) as CrateData).contents, id, "%s kommt im eigenen Karton" % id)


func test_ein_blob_allein_kann_alles_tragen_und_abstellen() -> void:
	for data: ItemData in ItemDB.all():
		if data is DeviceData or (data is CrateData and _device_in(data)):
			var limit := CarryModel.max_hold_force(1) / CarryModel.HOLD_G
			assert_lte(data.weight_kg, limit, "%s hebt einer allein" % data.id)
			assert_lte(data.size.y, 1.601, "%s schleift beim Tragen nicht am Boden" % data.id)


func test_kuehlleistung_je_geraet() -> void:
	for id in NEW_DEVICES:
		var spec := _spec(id)
		if spec.kind != &"ac":
			continue
		var heat := float(spec.cool_kw) * 0.8
		var c := _room([id])
		_run(c, heat, Cooling.AC_TARGET, 40.0)
		assert_lt(c.temp, Cooling.THROTTLE_START, "%s schafft 80 %% seiner Leistung" % id)
		_run(c, float(spec.cool_kw) * 1.6, 30.0, 200.0)
		assert_gt(c.temp, Cooling.THROTTLE_START, "%s ist mit 160 %% überfordert" % id)


func test_strom_je_geraet_unter_volllast() -> void:
	for id in NEW_DEVICES:
		var spec := _spec(id)
		var c := _room([id])
		c.temp = 35.0
		c.step(0.01, 60.0, 35.0)
		assert_almost_eq(c.power_kw(), float(spec.power_kw), 0.0001, "%s unter Volllast" % id)


func test_inverter_regelt_statt_zu_takten() -> void:
	var c := _room([&"ac_inverter"])
	var spec := _spec(&"ac_inverter")
	_run(c, 2.0, 24.0, 20.0)
	assert_almost_eq(c.temp, Cooling.AC_TARGET, 0.01, "hält genau die Zieltemperatur")
	assert_almost_eq(c.inverter_load, 2.0 / float(spec.cool_kw), 0.01)
	assert_almost_eq(c.power_kw(), float(spec.power_kw) * c.inverter_load, 0.0001, "zieht nur, was er braucht")
	_run(c, 0.0, 10.0, 40.0)
	assert_eq(c.inverter_load, 0.0, "im kühlen Raum steht er still")
	c.temp = 24.0
	c.step(50.0, 2.0, 24.0)
	assert_almost_eq(c.temp, Cooling.AC_TARGET, 0.01, "auch in einem großen Schritt stabil")


func test_windmaschine_ersetzt_viele_ventilatoren() -> void:
	var gale := _room([&"fan_gale"])
	var small := _room([&"fan_frostbyte", &"fan_frostbyte"])
	for c: Cooling in [gale, small]:
		c.door_open = true
	assert_gt(gale.conductance(), small.conductance())
	assert_gt(gale.fan_heat_kw(), small.fan_heat_kw(), "braucht dafür mehr Strom")
	# Nur die beiden stärksten zählen: ein kleiner dritter ändert nichts, ein großer schon
	var two := _room([&"fan_gale", &"fan_frostbyte"])
	var three := _room([&"fan_frostbyte", &"fan_gale", &"fan_frostbyte"])
	assert_eq(two.airflow(), three.airflow())
	assert_gt(_room([&"fan_gale", &"fan_gale", &"fan_frostbyte"]).airflow(), two.airflow())


func test_verschiedene_geraete_im_selben_raum() -> void:
	var ids: Array = [&"fan_frostbyte", &"fan_gale", &"ac_split", &"ac_portable", &"ac_inverter"]
	var c := _room(ids)
	assert_eq(c.fans, 2)
	assert_eq(c.ac_units, 3)
	assert_almost_eq(c.capacity(false), 3.5 + 2.0, 0.0001)
	assert_almost_eq(c.capacity(true), 5.0, 0.0001)
	c.temp = 35.0
	c.step(0.01, 60.0, 35.0)
	var sum := 0.0
	var noise := 0.0
	for id: StringName in ids:
		sum += float(_spec(id).power_kw)
		noise += float(_spec(id).noise)
	assert_almost_eq(c.power_kw(), sum, 0.0001)
	assert_almost_eq(c.noise(), noise, 0.0001)
	# Reicht der Inverter allein, schaltet der laute Kompressor daneben irgendwann ab
	c.units = [_spec(&"ac_split"), _spec(&"ac_inverter")]
	_run(c, 3.0, 24.0, 30.0)
	assert_false(c.ac_on)
	assert_almost_eq(c.temp, Cooling.AC_TARGET, 0.05)


func test_leises_geraet_stoert_die_nachbarn_weniger() -> void:
	var quiet := {"device_noise": _room([&"ac_inverter"]).noise(), "hour": 12.0}
	var loud := {"device_noise": _room([&"ac_split"]).noise(), "hour": 12.0}
	assert_lt(Footprint.noise_of(quiet), Footprint.noise_of(loud))
	assert_eq(Footprint.noise_of(loud), Footprint.noise_of({"acs": 1, "hour": 12.0}), "CoolKing klingt wie bisher")


func test_sicherung_fliegt_bei_zu_viel_last() -> void:
	var s := _garage()
	s.add_device(50, &"ac_portable", 1)
	s.add_device(51, &"ac_inverter", 1)
	_heat_up(s)
	assert_eq(_tripped(s), [], "mobil und Inverter passen zusammen auf einen Kreis der Garage")
	s.add_device(52, &"ac_split", 1)
	_heat_up(s)
	assert_eq(_tripped(s), [1], "das dritte Gerät ist zu viel")
	s.add_device(53, &"ac_industrial", 2)
	_heat_up(s)
	assert_eq(_tripped(s), [2], "das Industriegerät ist nichts für die Garage")


func test_halle_mit_reihenkuehlern_drosselt_nicht() -> void:
	var hot := _hall(20)
	assert_gt(_run_day(hot), Cooling.THROTTLE_FULL, "ohne Kühlung wird es viel zu heiß")
	var cool := _hall(20)
	for i in 3:
		assert_true(cool.add_device(900 + i, &"ac_row", i, HALL).ok)
	var peak := _run_day(cool)
	assert_lt(peak, Cooling.THROTTLE_START, "drei Reihenkühler halten die volle Halle unter der Drosselgrenze")
	var room := cool.sites.cooling_of(HALL)
	assert_between(room.inverter_load, 0.3, 1.0, "und haben dabei noch Luft")


func test_alter_spielstand_ohne_geraetename_laedt() -> void:
	var s := _garage()
	s.add_device(50, &"fan_frostbyte", 1)
	s.add_device(51, &"ac_split", 2)
	s.step(1.0)
	var old: Dictionary = s.to_dict().duplicate(true)
	for dev: Dictionary in old.devices.values():
		assert_true(dev.erase("item"))
	assert_true(old.cooling.erase("inverter_load"))
	var back := _garage()
	back.load_dict(old)
	assert_eq(back.device_spec(back.devices[50].item), Cooling.STANDARD[&"fan"])
	assert_eq(back.device_spec(back.devices[51].item), Cooling.STANDARD[&"ac"])
	for i in 20:
		s.step(0.1)
		back.step(0.1)
	assert_eq(back.cooling.temp, s.cooling.temp, "läuft genau gleich weiter")


func test_geraete_ueberstehen_speichern_und_laden() -> void:
	var s := _garage()
	s.add_device(50, &"ac_inverter", 1)
	s.step(1.0)
	var back := _garage()
	back.load_dict(s.to_dict())
	assert_eq(back.devices[50].item, &"ac_inverter")
	assert_eq(back.device_spec(&"ac_inverter").cool_kw, 5.0)
	var d: Dictionary = s.to_dict().duplicate(true)
	d.devices[50].item = &"gibt_es_nicht_mehr"
	back.load_dict(d)
	assert_eq(back.device_spec(back.devices[50].item), Cooling.STANDARD[&"ac"], "unbekanntes Gerät wird zum Standardgerät")
	assert_false(s.add_device(60, &"gpu_verdia").ok, "eine GPU ist kein Kühlgerät")


func _spec(id: StringName) -> Dictionary:
	return SimConfig.hardware_spec(ItemDB.get_item(id))


func _device_in(crate: CrateData) -> bool:
	return ItemDB.get_item(crate.contents) is DeviceData


func _room(ids: Array) -> Cooling:
	var c := Cooling.new()
	c.units = ids.map(_spec)
	return c


func _run(c: Cooling, heat_kw: float, outside: float, hours: float) -> void:
	for i in int(hours / 0.05):
		c.step(0.05, heat_kw, outside)


func _with_devices(config: Dictionary) -> Dictionary:
	for id: StringName in [&"fan_frostbyte", &"ac_split"] + NEW_DEVICES:
		config.hardware[id] = _spec(id)
	return config


func _garage() -> GameSim:
	var c := _with_devices(Fixture.config())
	c.circuit_kw = 2.3                                               # wie data/sites/garage.tres
	return GameSim.new(c)


## Heißer Raum, damit alle Klimageräte voll laufen.
func _heat_up(s: GameSim) -> void:
	s.cooling.temp = 38.0
	for i in 10:
		s.step(0.02)


## Stromkreise, deren Sicherung seit dem letzten Aufruf geflogen ist.
func _tripped(s: GameSim) -> Array:
	return s.take_events().filter(func(e: Dictionary) -> bool: return e.type == &"breaker_tripped") \
		.map(func(e: Dictionary) -> int: return e.circuit)


## Halle mit vollen Servern (je vier GPUs), gleichmäßig auf ihre sechs Kreise verteilt.
func _hall(servers: int) -> GameSim:
	var c := _with_devices(Fixture.config_with_hall())
	c.models[&"v0_mini"].budget_ce_h = 1e9                           # das Training hört nicht auf
	var s := GameSim.new(c)
	s.funding.seed_done = true
	s.ledger.cash = 5e6
	assert_true(s.rent_site(HALL).ok)
	for i in servers:
		s.add_server(100 + i, &"server_racklord_2u", i % 6, HALL)
		for g in 4:
			s.add_gpu(1000 + i * 10 + g, 100 + i, &"gpu_verdia", 90.0)
	assert_true(s.start_training(&"v0_mini").ok)
	return s


## Ein Tag unter Volllast; liefert die höchste Temperatur der Halle.
func _run_day(s: GameSim) -> float:
	var peak := 0.0
	for i in 240:
		s.step(0.1)
		peak = maxf(peak, s.sites.cooling_of(HALL).temp)
	return peak
