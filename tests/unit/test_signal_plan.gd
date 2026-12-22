extends GutTest
## Ampelschaltung: feindliche Richtungen nie gleichzeitig, Räumzeiten, Nachtblinken, gleiche Zeit überall.

const S := SignalPlan.State
const NOON := 600.0                ## 12 Uhr in Echtzeitsekunden

static func graphs() -> Array[LaneGraph]:
	return [LaneGraph.new(preload("res://tests/unit/test_junction_plan.gd").town_net()), LaneGraph.new(ValleyLayout.new().roads)]


static func _go(s: SignalPlan.State) -> bool:
	return s == S.GREEN or s == S.YELLOW


func test_crossing_ways_never_go_together() -> void:
	for g in graphs():
		var pairs := []
		for lane in g.lanes:
			if not lane.turn or lane.from < 0 or g.lanes[lane.from].signal_group < 0:
				continue
			for o in lane.clashes:
				if lane.blink < 0 and g.lanes[o].blink < 0 and g.plan.nodes[lane.node].arms[lane.arm].host == g.plan.nodes[lane.node].arms[g.lanes[o].arm].host:
					continue               # zwei Linksabbieger voreinander: TrafficSim lässt sie nacheinander fahren
				# Wer wartet (Linksabbieger ohne eigene Phase), darf neben dem Gegenverkehr Grün haben
				if o > lane.id and not o in lane.yields and not lane.id in g.lanes[o].yields:
					pairs.append([g.lanes[lane.from], g.lanes[g.lanes[o].from]])
				elif g.plan.nodes[lane.node].arms[lane.arm].host != g.plan.nodes[lane.node].arms[g.lanes[o].arm].host:
					pairs.append([g.lanes[lane.from], g.lanes[g.lanes[o].from]])
		assert_gt(pairs.size(), 0, "es gibt Ampeln")
		var t := NOON
		while t < NOON + SignalPlan.CYCLE * 2.0:
			for p: Array in pairs:
				var a := g.signals.state(p[0].node, p[0].signal_group, t)
				var b := g.signals.state(p[1].node, p[1].signal_group, t)
				if _go(a) and _go(b):
					fail_test("Kreuzung %d: Spuren %d und %d dürfen beide fahren (t=%.1f)" % [p[0].node, p[0].id, p[1].id, t])
					return
			t += 0.1


func test_protected_left_has_no_oncoming_traffic() -> void:
	var found := 0
	for g in graphs():
		for ji: int in g.signals.programs:
			var p: SignalPlan.Program = g.signals.programs[ji]
			for i in p.groups.size():
				if p.groups[i].what != SignalPlan.What.LEFT or not p.node.arms[p.groups[i].arm].host:
					continue
				found += 1
				for k in p.groups.size():
					var o := p.groups[k]
					if o.what == SignalPlan.What.DRIVE and o.arm != p.groups[i].arm:
						for t in range(0, int(SignalPlan.CYCLE)):
							assert_false(_go(g.signals.state(ji, i, NOON + t)) and _go(g.signals.state(ji, k, NOON + t)), "Linkspfeil und Gegenverkehr")
	assert_gt(found, 0)


func test_walkers_get_off_in_time() -> void:
	for g in graphs():
		for ji: int in g.signals.programs:
			var p: SignalPlan.Program = g.signals.programs[ji]
			for i in p.groups.size():
				if p.groups[i].what != SignalPlan.What.WALK:
					continue
				var a := p.node.arms[p.groups[i].arm]
				var need := 2.0 * a.half / SignalPlan.WALK_SPEED
				var last := -INF
				var seen := 0.0
				var t := NOON
				while t < NOON + SignalPlan.CYCLE * 2.0:
					if g.signals.state(ji, i, t) == S.GREEN:
						last = t
						seen += 0.1
					for k in p.groups.size():
						if p.groups[k].arm == p.groups[i].arm and p.groups[k].what != SignalPlan.What.WALK and g.signals.state(ji, k, t) == S.GREEN:
							assert_gte(t - last, minf(need, 2.0), "Kreuzung %d Arm %d: Fußgänger ist drüben" % [ji, a.road])
					t += 0.1
				assert_gt(seen / 2.0, 3.5, "jeder Überweg bekommt genug Grün")


func test_every_light_runs_through_all_colours_in_order() -> void:
	var order := {S.RED: S.RED_YELLOW, S.RED_YELLOW: S.GREEN, S.GREEN: S.YELLOW, S.YELLOW: S.RED}
	for g in graphs():
		for ji: int in g.signals.programs:
			var p: SignalPlan.Program = g.signals.programs[ji]
			for i in p.groups.size():
				var walk := p.groups[i].what == SignalPlan.What.WALK
				var now := g.signals.state(ji, i, NOON)
				var changes := 0
				for k in int(SignalPlan.CYCLE * 20.0) + 20:
					var s := g.signals.state(ji, i, NOON + k * 0.1)
					if s != now:
						if not walk:
							assert_eq(s, order[now], "Kreuzung %d Gruppe %d" % [ji, i])
						now = s
						changes += 1
				assert_gte(changes, 4 if walk else 8)


func test_small_junctions_blink_at_night_and_wake_up_safely() -> void:
	var g := LaneGraph.new(preload("res://tests/unit/test_junction_plan.gd").town_net())
	for ji: int in g.signals.programs:
		var p: SignalPlan.Program = g.signals.programs[ji]
		var was := p.sleeps
		p.sleeps = true
		assert_eq(g.signals.state(ji, 0, 2.0 * 50.0), S.BLINK, "nachts um zwei")
		assert_ne(g.signals.state(ji, 0, NOON), S.BLINK)
		var t := 4.0 * 50.0
		var last := S.BLINK
		var first_green := INF
		var all_red := 0.0
		while t < 8.0 * 50.0:
			var s := g.signals.state(ji, 0, t)
			if last == S.BLINK and s != S.BLINK:
				assert_eq(s, S.YELLOW, "nach dem Blinken zuerst Gelb")
				all_red = 0.0
			if first_green == INF:
				var red := true
				for i in p.groups.size():
					red = red and g.signals.state(ji, i, t) in [S.RED, S.RED_YELLOW]
					if g.signals.state(ji, i, t) == S.GREEN:
						first_green = t
				all_red += 0.05 if red else 0.0
			last = s
			t += 0.05
		assert_gt(all_red, 1.9, "dann alle Rot, bevor jemand fährt")
		p.sleeps = was


func test_all_computers_see_the_same_light() -> void:
	var clock := DayClock.new(9.0, 20.0)
	clock.day = 3
	var guest := DayClock.new(9.0, 20.0)
	guest.day = 3
	for i in 100:
		clock.advance(0.1)
		guest.advance(0.1)
	assert_almost_eq(SignalPlan.time_of(clock), SignalPlan.time_of(guest), 0.001)
	assert_almost_eq(SignalPlan.time_of(clock), 2.0 * 1200.0 + 9.0 * 50.0 + 10.0, 0.01, "Echtzeitsekunden")
	var a := SignalPlan.new(JunctionPlan.new(ValleyLayout.new().roads))
	var b := SignalPlan.new(JunctionPlan.new(ValleyLayout.new().roads))
	for ji: int in a.programs:
		for i in (a.programs[ji] as SignalPlan.Program).groups.size():
			for t in 200:
				assert_eq(a.state(ji, i, NOON + t * 0.37), b.state(ji, i, NOON + t * 0.37))


func test_shown_time_follows_the_clock_without_jumping_back() -> void:
	var p := SignalPlan.new(JunctionPlan.new(ValleyLayout.new().roads))
	p.follow(0.0, 100.0)
	assert_eq(p.now, 100.0, "der erste Stand gilt sofort")
	var last := p.now
	var target := 100.4                    # der Host geht etwas vor, dann etwas nach
	for i in 200:
		target += 0.05 - (0.6 if i == 80 else 0.0)
		p.follow(0.05, target)
		assert_gte(p.now, last, "läuft nie rückwärts")
		last = p.now
	assert_almost_eq(p.now, target, 0.05)
	p.follow(0.05, target + 500.0)
	assert_almost_eq(p.now, target + 500.0, 0.01, "nach einem Zeitsprung sofort")


func test_poles_stand_beside_the_road_and_outside_of_houses() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	var net := town.layout.roads
	assert_gt(town.signals.stands.size(), 0)
	for e in town.signals.stands:
		assert_false(net.on_road(e.pos.x, e.pos.y, 0.05), "Mast auf der Fahrbahn bei %s" % e.pos)
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).has_point(e.pos), "Mast im Haus bei %s" % e.pos)
