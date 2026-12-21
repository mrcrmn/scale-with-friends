extends GutTest
## Van-Bauteile aus Blender, Aufhängungs-Kinematik und Explosionsansicht.

const REST := [0.0, 0.0, 0.0, 0.0]

var _model: VanModel


func before_each() -> void:
	_model = VanModel.new()
	add_child_autofree(_model)


func test_alle_module_sind_einzeln_da() -> void:
	for part: StringName in [&"Frame", &"Engine", &"Exhaust", &"Tank", &"AxleRear", &"SpringL", &"StrutTubeR", &"LeafFrontL",
			&"ShockRodR", &"WheelFL", &"DiscRR", &"Floor", &"Dashboard", &"SteeringWheel", &"SeatL", &"Bulkhead", &"Body",
			&"Roof", &"Hood", &"DoorL", &"DoorR", &"SlideDoor", &"Tailgate", &"Windscreen", &"Front", &"BumperRear"]:
		assert_not_null(_model.part(part), "Bauteil %s" % part)
	var seen := {}
	for part: StringName in _model.parts:
		seen[_model.layer_of(part)] = true
	assert_eq(seen.size(), VanModel.Layer.size(), "jede Ebene hat Bauteile")


func test_explosionsansicht_zieht_die_module_auseinander() -> void:
	var shut := {}
	for part: StringName in _model.parts:
		shut[part] = _model.part(part).position
	_model.explosion = 1.0
	for part: StringName in _model.parts:
		var way: Vector3 = _model.part(part).position - shut[part]
		assert_almost_eq(way.distance_to(_model.explode_vector(part)), 0.0, 0.001, "%s am Ziel" % part)
	assert_gt(_model.part(&"Roof").position.y, _model.part(&"Body").position.y, "Dach über der Karosserie")
	assert_gt(_model.part(&"Body").position.y, _model.part(&"Floor").position.y, "Karosserie über dem Boden")
	assert_gt(_model.part(&"Floor").position.y, _model.part(&"Frame").position.y, "Boden über dem Rahmen")
	_model.explosion = 0.0
	for part: StringName in _model.parts:
		assert_almost_eq(_model.part(part).position.distance_to(shut[part]), 0.0, 0.001, "%s wieder an seinem Platz" % part)


func test_aussen_loest_sich_zuerst() -> void:
	var n := VanModel.Layer.size()
	assert_eq(ExplodedView.amount(0, n, 0.0), 0.0)
	assert_eq(ExplodedView.amount(0, n, 1.0), 1.0)
	assert_eq(ExplodedView.amount(n - 1, n, 1.0), 1.0)
	assert_gt(ExplodedView.amount(VanModel.Layer.PANELS, n, 0.4), ExplodedView.amount(VanModel.Layer.CHASSIS, n, 0.4))
	for i in n - 1:
		assert_true(ExplodedView.amount(i, n, 0.5) <= ExplodedView.amount(i + 1, n, 0.5), "Ebene %d nie vor Ebene %d" % [i, i + 1])


func test_gelenkpunkte_passen_zum_modell() -> void:
	for e: Array in [[&"ArmR", SuspensionModel.ARM_IN], [&"StrutTubeR", SuspensionModel.STRUT_LOW], [&"StrutRodR", SuspensionModel.STRUT_TOP],
			[&"ShaftR", SuspensionModel.SHAFT_IN], [&"LeafFrontR", SuspensionModel.LEAF_FRONT], [&"LeafRearR", SuspensionModel.LEAF_REAR],
			[&"ShockTubeR", SuspensionModel.SHOCK_LOW], [&"ShockRodR", SuspensionModel.SHOCK_TOP],
			[&"WheelFR", Vector3(VanBody.WHEEL_X, VanBody.WHEEL_RADIUS, VanBody.WHEEL_FRONT_Z)],
			[&"WheelRR", Vector3(VanBody.WHEEL_X, VanBody.WHEEL_RADIUS, VanBody.WHEEL_REAR_Z)],
			[&"Tailgate", VanBody.GATE_HINGE]]:
		assert_almost_eq(_model.rest(e[0]).origin.distance_to(e[1]), 0.0, 0.002, "Ursprung von %s wie in Blender" % e[0])


func test_in_ruhelage_bewegt_sich_nichts() -> void:
	var poses := SuspensionModel.poses(PackedFloat32Array(REST))
	for part: StringName in poses:
		assert_true((poses[part] as Transform3D).is_equal_approx(Transform3D()), "%s in Ruhelage" % part)
		assert_not_null(_model.part(part), "%s gibt es im Modell" % part)


func test_lenker_und_feder_folgen_dem_rad() -> void:
	var up := Vector3.UP * 0.12
	var poses := SuspensionModel.poses(PackedFloat32Array([0.0, 0.12, 0.0, 0.0]))
	var arm: Transform3D = poses[&"ArmR"]
	assert_almost_eq((arm * SuspensionModel.ARM_IN).distance_to(SuspensionModel.ARM_IN), 0.0, 0.0001, "innen fest am Rahmen")
	assert_almost_eq((arm * SuspensionModel.ARM_OUT).distance_to(SuspensionModel.ARM_OUT + up), 0.0, 0.0001, "außen am Rad")
	var spring: Transform3D = poses[&"SpringR"]
	assert_almost_eq((spring * SuspensionModel.STRUT_TOP).distance_to(SuspensionModel.STRUT_TOP), 0.0, 0.0001, "Feder oben fest")
	assert_lt(spring.basis.get_scale().y, 0.8, "Feder wird beim Einfedern kürzer")
	assert_true((poses[&"ArmL"] as Transform3D).is_equal_approx(Transform3D()), "links bleibt ruhig")
	var tube: Transform3D = poses[&"StrutTubeR"]
	assert_almost_eq(tube.basis.get_scale().distance_to(Vector3.ONE), 0.0, 0.0001, "Dämpferrohr behält seine Länge")


func test_hinterachse_neigt_sich_zwischen_den_raedern() -> void:
	var ax := SuspensionModel.axle(-0.05, 0.1)
	var c := Vector3(VanBody.WHEEL_X, VanBody.WHEEL_RADIUS, VanBody.WHEEL_REAR_Z)
	assert_almost_eq((ax * c).y - c.y, 0.1, 0.002, "rechts oben")
	assert_almost_eq((ax * (c * Vector3(-1, 1, 1))).y - c.y, -0.05, 0.002, "links unten")
