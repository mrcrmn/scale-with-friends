extends GutTest
## Solarfeld, Batterien und Windräder in der Szene: Was die Simulation sagt, steht auch da.

static var town: TownPlan
static var plan: RenewablesPlan
var _was: GameSim


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	plan = RenewablesPlan.new(town)


func before_each() -> void:
	_was = Game.sim
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))


func after_each() -> void:
	Game.sim = _was


func _farm() -> SolarFarm:
	var f := SolarFarm.new(plan)
	add_child_autofree(f)
	return f


func test_ruin_then_building_site_then_running() -> void:
	var f := _farm()
	var n := RenewablesPlan.tables()
	assert_eq(f._panels.visible_instance_count, 2 * n, "zwei alte Reihen stehen schon")
	assert_gt(f._wrecks.visible_instance_count, 10)
	assert_eq(f._inverters[0].visible_instance_count, 2)
	assert_true(f._abandoned[0].visible, "Kette am Tor")
	assert_almost_eq(f._open, 0.0, 0.001)
	RenewablesDemo.start(Game.sim, "site")
	f.refresh()
	assert_false(f._abandoned[0].visible)
	assert_between(f._panels.visible_instance_count, 4 * n + 1, 5 * n - 1, "fünfte Reihe bekommt Paneele")
	assert_eq(f._panels.visible_instance_count + f._frames.visible_instance_count, 5 * n, "auf dem Rest stehen Gestelle")
	assert_true(f._supplies[0].visible)
	RenewablesDemo.start(Game.sim, "run")
	f.refresh()
	assert_eq(f._panels.visible_instance_count, 12 * n)
	assert_eq(f._wrecks.visible_instance_count, 0, "Reste sind abgeräumt")
	assert_false(f._supplies[0].visible)


func test_wiped_table_stays_clean_until_the_host_confirms() -> void:
	Renewables.open_field(Game.sim, 2)
	var f := _farm()
	assert_almost_eq(f.dust_at(0, 3), 0.9, 0.01)
	f.show_wipe(0, 3)
	assert_eq(f.dust_at(0, 3), 0.0)
	f._process(SolarFarm.TRUST_S + 0.1)
	assert_almost_eq(f.dust_at(0, 3), 0.9, 0.01, "ohne Bestätigung ist es wieder staubig")


func test_row_collision_matches_the_panels() -> void:
	var f := _farm()
	for r in f.rows.size():
		var glass := f.rows[r].glass()
		var a := glass.affine_inverse() * (plan.table(r, 0) + Vector3(0, RenewablesPlan.PANEL_Y + 0.1, 0))
		assert_almost_eq(a.y, 0.0, 0.01)
		assert_true(f.rows[r].seen_from(plan.table(r, 4) + Vector3(0, 1.2, 2.4)), "von Süden sieht man das Glas")
		assert_false(f.rows[r].seen_from(plan.table(r, 4) + Vector3(0, 1.2, -2.4)), "von Norden nur die Gestelle")


## Wer später beitritt oder lädt, bekommt nur das Dictionary und muss dieselbe Baustelle sehen
func test_same_site_after_loading() -> void:
	RenewablesDemo.start(Game.sim, "site")
	Renewables.battery(Game.sim.sources).grid_charge = false
	var a := _farm()
	var before := [a._panels.visible_instance_count, a._frames.visible_instance_count, a._open]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.sim.to_dict()))
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	Game.sim.load_dict(saved)
	var b := _farm()
	assert_eq([b._panels.visible_instance_count, b._frames.visible_instance_count, b._open], before)
	assert_almost_eq(b.dust_at(1, 5), a.dust_at(1, 5), 0.011, "Staub kommt auf ein Prozent gerundet an")
	assert_eq(b._open, 1.0, "das Tor steht sofort offen")
	var w := Renewables.wind(Game.sim.sources)
	assert_eq(w.leased, [true, true, true, false, false] as Array[bool])
	assert_eq(w.waiting(), [2])
	assert_eq(Renewables.battery(Game.sim.sources).units, 1)
	assert_false(Renewables.battery(Game.sim.sources).grid_charge)


func test_containers_follow_the_order() -> void:
	RenewablesDemo.start(Game.sim, "site")
	var y := BatteryYard.new(plan)
	add_child_autofree(y)
	assert_eq(y._boxes.map(func(b: BatteryBox) -> bool: return b.visible), [true, false, false, false])
	assert_true(y._big.visible)
	assert_string_contains(y._boxes[0].interaction_prompt(null), "Battery 1")
	assert_eq(y._boxes[1].interaction_prompt(null), "")


func test_battery_flow_tells_charging_from_supplying() -> void:
	var b := BatterySource.new()
	b.units = 2
	b.output_kw = -500.0
	assert_almost_eq(BatteryYard.flow_of(b), 0.5, 0.01)
	b.output_kw = 1000.0
	assert_almost_eq(BatteryYard.flow_of(b), -1.0, 0.01)
	assert_eq(BatteryYard.flow_of(null), 0.0)


func test_rotor_speed_follows_wind_and_brake() -> void:
	var w := WindSource.new()
	assert_eq(WindPark.speed_of(null, 0), 0.0)
	assert_eq(WindPark.speed_of(w, 0), 0.0, "nicht gepachtet")
	w.leased[0] = true
	assert_eq(WindPark.speed_of(w, 0), 0.0, "Bremse fest")
	w.locked[0] = false
	w.share = 0.1
	var slow := WindPark.speed_of(w, 0)
	w.share = 1.0
	assert_gt(slow, 0.0)
	assert_gt(WindPark.speed_of(w, 0), slow * 1.5)
	w.halted = true
	assert_eq(WindPark.speed_of(w, 0), 0.0, "Sturm")


func test_every_model_exists() -> void:
	for id: StringName in [&"rn_gate", &"rn_gate_lamp", &"rn_gate_wing", &"rn_chain", &"rn_forsale", &"rn_fence", &"rn_fence_end", &"rn_wire_reel", &"rn_frame",
			&"rn_frame_rusty", &"rn_pallet", &"rn_spool", &"rn_cone", &"rn_inverter", &"rn_container", &"rn_big_battery", &"rn_shed", &"rn_wallmop", &"rn_brake", &"rn_sign"]:
		assert_true(ModelShelf.has(SolarFarm.FILE, id), String(id))
	for id: StringName in [&"SolarPanel", &"TurbineRotor"]:
		assert_true(ModelShelf.has("town.glb", id), String(id))


func test_wiper_lies_on_the_glass() -> void:
	# Paneel 28° geneigt vor der Kamera, Augen gut einen halben Meter darüber: Der Kopf liegt auf, ohne einzutauchen
	var glass := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(RenewablesPlan.TILT)), Vector3(0, -0.75, -1.35))
	for x: float in [-0.4, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5, 0.9]:
			var lay := MopHand.lay_on(glass * Vector3(x, 0, z), glass.basis.y)
			if lay.slide >= MopHand.SLIDE_MAX:
				continue                 # so weit reicht der Stiel nicht
			var pose := Transform3D(lay.basis, lay.hand)
			var low := INF
			for side: float in [-0.19, 0.19]:
				for edge: float in [-MopHand.HEAD_HALF, MopHand.HEAD_HALF]:
					var corner := Vector3(side, MopHand.HEAD.y - MopHand.GRIP_Y + lay.slide + edge, MopHand.HEAD.z)
					low = minf(low, (glass.affine_inverse() * (pose * corner)).y)
			assert_between(low, -0.004, 0.03, "tiefste Kante bei %.1f/%.1f" % [x, z])


func test_gate_lamps_shine_only_at_night_and_only_for_an_owner() -> void:
	var f := _farm()
	Game.sim.clock.hours = 23.0
	f.refresh()
	assert_false(f._lamps[0].visible, "verlassen: dunkel")
	Renewables.open_field(Game.sim, 2)
	f.refresh()
	assert_true(f._lamps[0].visible, "nachts brennt die Hoflampe")
	Game.sim.clock.hours = 12.0
	f.refresh()
	assert_false(f._lamps[0].visible, "mittags ist sie aus")
