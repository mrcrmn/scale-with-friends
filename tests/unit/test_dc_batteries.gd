extends GutTest
## Batterien am Rechenzentrum in der Welt: eigene Stellplätze vor dem Zaun, die erst mit dem fertigen Haus da sind.

static var layout: ValleyLayout
static var town: TownPlan
static var plan: RenewablesPlan
var _was: GameSim


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	plan = RenewablesPlan.new(town)


func after_all() -> void:
	layout = null
	town = null
	plan = null


func before_each() -> void:
	_was = Game.sim
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))


func after_each() -> void:
	Game.sim = _was


func _yard() -> BatteryYard:
	var y := BatteryYard.new(plan, Renewables.BATTERY_DC)
	add_child_autofree(y)
	return y


func test_pads_lie_between_fence_and_road() -> void:
	var strip := DcBatteryPlan.strip()
	var o := Vector2(DatacenterPlan.ORIGIN.x, DatacenterPlan.ORIGIN.z)
	var lot := Rect2(DatacenterPlan.LOT.position + o, DatacenterPlan.LOT.size)
	assert_false(strip.intersects(lot.grow(0.8)), "vor dem Zaun bleibt ein Durchgang")
	assert_lt(strip.position.y - lot.end.y, 6.0, "aber nah am Rechenzentrum")
	assert_lt(strip.end.x, o.x - DatacenterPlan.GATE_HALF - 2.0, "Einfahrt bleibt frei")
	for i in 40:
		var p := strip.position + strip.size * Vector2(fmod(i * 0.618, 1.0), i / 39.0)
		assert_false(layout.roads.on_road(p.x, p.y, 3.0), "Straße")
		assert_almost_eq(layout.height(p.x, p.y), DatacenterPlan.ORIGIN.y, 0.06, "eben")
	for l in town.lots:
		assert_false(TownPlan.footprint(l).intersects(strip), String(l.kind))
	for i in RenewablesData.current().dc_units - 1:
		assert_gt(DcBatteryPlan.pad(i + 1).origin.x - DcBatteryPlan.pad(i).origin.x, DcBatteryPlan.PAD.x, "Platten berühren sich nicht")


func test_nothing_grows_or_stands_on_the_pads() -> void:
	var strip := DcBatteryPlan.strip()
	var nature := NaturePlan.new(layout, town)
	for it in nature.items:
		assert_false(strip.has_point(Vector2(it.pos.x, it.pos.z)), String(it.piece))
	for p in Landmarks.lantern_spots(town):
		assert_false(strip.grow(0.5).has_point(Vector2(p.x, p.y)), "Laterne")
	var spots := DecorSpots.new(town, nature, null)
	assert_false(spots.is_free(strip.get_center(), 1.0), "für Deko belegt")


func test_pads_appear_with_the_datacenter() -> void:
	var y := _yard()
	assert_false(y.visible, "Baustelle: noch keine Plätze")
	Game.sim.sites.rent(TurnkeyFloor.DATACENTER)
	y.refresh()
	assert_true(y.visible)
	assert_true(y._pads.all(func(n: Node3D) -> bool: return n.visible))
	assert_false(y._boxes.any(func(b: BatteryBox) -> bool: return b.visible))


func test_containers_show_their_own_charge() -> void:
	Game.sim.sites.rent(TurnkeyFloor.DATACENTER)
	RenewablesDemo.start(Game.sim, "site")
	var b := Renewables.battery(Game.sim.sources, Renewables.BATTERY_DC)
	b.charge = b.size_kwh() * 0.25
	var y := _yard()
	assert_eq(y._boxes.map(func(x: BatteryBox) -> bool: return x.visible), [true, false, false, false])
	assert_false(y._pads[0].visible)
	assert_almost_eq(float(y._gauge.get_shader_parameter("level")), 0.25, 0.001)
	assert_string_contains(y._boxes[0].interaction_prompt(null), "Battery 5")
	assert_eq(y._boxes[1].interaction_prompt(null), "")
	b.units = 2
	y.refresh()
	assert_true(y._boxes[1].visible, "Lieferung setzt auf")


## Gäste und geladene Spielstände bekommen nur das Dictionary
func test_same_row_after_loading() -> void:
	Game.sim.sites.rent(TurnkeyFloor.DATACENTER)
	RenewablesDemo.start(Game.sim, "run")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.sim.to_dict()))
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	Game.sim.load_dict(saved)
	var y := _yard()
	assert_true(y.visible)
	assert_eq(y._boxes.map(func(x: BatteryBox) -> bool: return x.visible), [true, true, true, false])
