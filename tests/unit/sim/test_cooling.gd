extends GutTest
## Tests für die Wärmebilanz der Garage.


func test_naehert_sich_dem_gleichgewicht() -> void:
	var c := Cooling.new()
	c.temp = 20.0
	for i in 1000:
		c.step(0.05, 0.6, 20.0)
	assert_almost_eq(c.temp, c.equilibrium(0.6, 20.0), 0.05)
	assert_gt(c.temp, 24.0, "Abwärme heizt den Raum auf")


func test_grosser_schritt_ist_stabil() -> void:
	var c := Cooling.new()
	c.step(100.0, 1.0, 20.0)
	assert_almost_eq(c.temp, c.equilibrium(1.0, 20.0), 0.01)


func test_tor_und_ventilator_kuehlen() -> void:
	var c := Cooling.new()
	var closed := c.equilibrium(1.0, 20.0)
	c.door_open = true
	var open := c.equilibrium(1.0, 20.0)
	c.fans = 1
	var fan := c.equilibrium(1.0, 20.0)
	assert_lt(open, closed)
	assert_lt(fan, open)
	c.fans = 5
	assert_almost_eq(c.conductance(), Cooling.K_WALLS + Cooling.K_DOOR + Cooling.K_FAN_OPEN * Cooling.MAX_FANS, 0.0001)


func test_klima_haelt_zieltemperatur() -> void:
	var c := Cooling.new()
	c.ac_units = 1
	c.temp = 30.0
	var on_power := 0.0
	for i in 200:
		c.step(0.05, 2.0, 28.0)
		if c.ac_on:
			on_power = c.power_kw()
	# Ein-Aus-Kompressor pendelt um das Ziel und zieht beim Laufen die volle Leistung
	assert_almost_eq(c.temp, Cooling.AC_TARGET, Cooling.AC_HYST + 0.4)
	assert_almost_eq(on_power, Cooling.AC_POWER_KW, 0.001)


func test_drosselung_und_notabschaltung() -> void:
	var c := Cooling.new()
	c.temp = 25.0
	assert_eq(c.throttle_factor(), 1.0)
	c.temp = 35.0
	assert_almost_eq(c.throttle_factor(), 0.75, 0.001)
	c.step(10.0, 5.0, 30.0)
	assert_true(c.critical)
	assert_eq(c.throttle_factor(), 0.0)
	c.step(10.0, 0.0, 20.0)
	assert_false(c.critical, "kühlt ab und läuft wieder an")


func test_pue() -> void:
	assert_almost_eq(Cooling.pue(2.0, 1.0), 1.5, 0.0001)
	assert_eq(Cooling.pue(0.0, 1.0), 1.0)


func test_aussentemperatur_nachmittags_waermer() -> void:
	assert_gt(Cooling.outside_temp(17.0), Cooling.outside_temp(5.0))
