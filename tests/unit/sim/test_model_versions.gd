extends GutTest
## Nächste trainierbare Version einer Generation: Name, Budget, Zielqualität, Sperren.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")

var models: Dictionary
var tech: TechTree


func before_each() -> void:
	models = Fixture.config().models
	tech = TechTree.new(Fixture.config().tech)


func test_namen_und_zielqualitaet() -> void:
	assert_eq(ModelVersions.label(1, 0), "v1")
	assert_eq(ModelVersions.label(1, 2), "v1.2")
	assert_almost_eq(ModelVersions.target_quality(50.0, 0), 50.0, 0.001)
	assert_almost_eq(ModelVersions.target_quality(50.0, 1), 54.0, 0.001)
	assert_almost_eq(ModelVersions.target_quality(50.0, 5), 50.0 * (1.0 + 0.08 + 0.05 + 0.03 + 0.01 + 0.01), 0.001)


func test_erste_version_braucht_das_volle_budget() -> void:
	var v := ModelVersions.next(&"v0_mini", models, {}, tech, 1, 0.9)
	assert_eq(v.name, "v0 Mini")
	assert_true(v.available)
	assert_almost_eq(float(v.budget_ce_h), 340.0 * 0.9, 0.001)
	assert_eq(ModelVersions.next(&"gibt_es_nicht", models, {}, tech, 1, 1.0), {})


func test_minor_baut_auf_dem_vorgaenger_auf() -> void:
	var v := ModelVersions.next(&"v0_mini", models, {0: {"minor": 0, "quality": 48.0}}, tech, 1, 1.0)
	assert_eq(v.label, "v0.1")
	assert_almost_eq(float(v.base_quality), 48.0, 0.001)
	assert_almost_eq(float(v.budget_ce_h), 340.0 * ModelVersions.MINOR_BUDGET, 0.001)


func test_sperren_der_reihe_nach() -> void:
	var done := {0: {"minor": 0, "quality": 50.0}, 1: {"minor": 0, "quality": 70.0}}
	assert_eq(ModelVersions.next(&"v2_pro", models, {}, tech, 1, 1.0).lock, &"previous")
	var v := ModelVersions.next(&"v2_pro", models, done, tech, 1, 1.0)
	assert_eq(v.lock, &"research")
	assert_eq(v.missing, ["Mixture of Experts", "Synthetic Data"])
	for id: StringName in models[&"v2_pro"].requires:
		tech.done[id] = true
	assert_eq(ModelVersions.next(&"v2_pro", models, done, tech, 1, 1.0).lock, &"site")
	assert_true(ModelVersions.next(&"v2_pro", models, done, tech, 2, 1.0).available)


func test_viele_zwischenversionen_werden_teurer() -> void:
	assert_eq(ModelVersions.minor_budget(1), ModelVersions.MINOR_BUDGET)
	assert_eq(ModelVersions.minor_budget(3), ModelVersions.MINOR_BUDGET, "die ersten drei bleiben günstig")
	assert_almost_eq(ModelVersions.minor_budget(5), ModelVersions.MINOR_BUDGET * pow(ModelVersions.MINOR_LATE_COST, 2), 0.0001)
