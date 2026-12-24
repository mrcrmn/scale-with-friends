extends GutTest
## Bootsverkehr: Jede Strecke hat Wasser unter dem Kiel und führt an Stegen, Tonnen und Festgemachtem vorbei, und die
## Boote fahren zwanzig Minuten umeinander herum, ohne sich zu berühren.

const Pilot := preload("res://world/boats/fleet_pilot.gd")

var valley := ValleyLayout.new()


## Abstand zweier Boote: Mittellinien als Strecken, abzüglich der halben Breiten
static func _gap(a: Vector2, wa: Vector2, ha: float, ra: float, b: Vector2, wb: Vector2, hb: float, rb: float) -> float:
	var p := Geometry2D.get_closest_points_between_segments(a - wa * (ha - ra), a + wa * (ha - ra), b - wb * (hb - rb), b + wb * (hb - rb))
	return p[0].distance_to(p[1]) - ra - rb


func test_unter_jedem_kiel_ist_wasser() -> void:
	for b in FleetPlan.BOATS:
		var k: Dictionary = FleetPlan.KINDS[b.kind]
		var r := FleetPlan.route(b.route)
		var least := INF
		var where := Vector2.ZERO
		for i in r.points.size():
			var s := r.length * i / r.points.size()
			for side: float in [-1.0, 0.0, 1.0]:
				for along: float in [-0.5, 0.0, 0.5]:
					var xf := FleetPlan.place(r, s, 0.0, minf(k.length * 0.5, 5.0))
					var p := xf * Vector3(side * k.beam * 0.5, 0, along * k.length)
					var d := ValleyLayout.WATER_LEVEL - valley.height(p.x, p.z)
					if d < least:
						least = d
						where = Vector2(p.x, p.z)
		assert_gt(least, float(k.draft) + 0.1, "%s auf %s bei %s: %.2f m" % [b.id, b.route, where, least])


func test_strecken_fuehren_an_allem_vorbei_was_fest_ist() -> void:
	var posts: Array = []
	for b: Array in FleetPlan.BUOYS:
		posts.append([b[1], 0.7, b[0]])
	for d in HarborPlan.docks(valley.height):
		for s: Array in d.solids:
			var box := (s[0] as Transform3D) if s[0] is Transform3D else Transform3D(Basis.IDENTITY, s[0])
			var size: Vector3 = s[1]
			for x: float in [-0.5, 0.0, 0.5]:
				for z: float in [-0.5, 0.0, 0.5]:
					var p := box * Vector3(size.x * x, 0, size.z * z)
					posts.append([Vector2(p.x, p.z), 0.3, d.id])
	for m in FleetPlan.moored():
		var k := FleetPlan.kind_of(m.kind)
		for z: float in [-0.5, 0.0, 0.5]:
			var p: Vector3 = m.xf * Vector3(0, 0, z * k.length)
			posts.append([Vector2(p.x, p.z), k.beam * 0.5, m.title])
	for m in HarborPlan.berths():
		posts.append([Vector2(m.xf.origin.x, m.xf.origin.z), 2.5, m.title])
	for b in FleetPlan.BOATS:
		var k: Dictionary = FleetPlan.KINDS[b.kind]
		var r := FleetPlan.route(b.route)
		for p: Array in posts:
			var s := r.nearest(p[0])
			var off: float = r.at(s).distance_to(p[0]) - float(p[1]) - k.beam * 0.5
			assert_gt(off, 0.8, "%s zu nah an %s %s" % [b.id, p[2], p[0]])


func test_schussbahn_am_bogenplatz_bleibt_frei() -> void:
	for id: StringName in FleetPlan.ROUTES:
		for p in FleetPlan.route(id).points:
			assert_false(p.y > 440.0 and p.y < 500.0 and p.x < 430.0, "%s bei %s" % [id, p])


func test_nachts_und_im_sturm_bleiben_die_kleinen_zu_hause() -> void:
	var out := func(h: float, w: float) -> Array: return FleetPlan.BOATS.filter(func(b: Dictionary) -> bool: return FleetPlan.sails(b, h, w)).map(func(b: Dictionary) -> StringName: return b.id)
	assert_gt(out.call(13.0, 0.15).size(), 12, "mittags ist viel los")
	assert_eq(out.call(2.0, 0.1), [&"tug", &"barge"], "nachts nur der Schlepper")
	assert_does_not_have(out.call(13.0, 0.5), &"standup1")
	assert_has(out.call(13.0, 0.5), &"tour")


func test_zwanzig_minuten_ohne_beruehrung() -> void:
	var f := Pilot.new()
	var worst := {}
	var none: Array[FleetPilot.Thing] = []
	var t := 0.0
	var gone := PackedFloat32Array()
	gone.resize(f.crafts.size())
	while t < 1200.0:
		f.step(0.2, 13.0, 0.15, none, func(_p: Vector2) -> bool: return false)
		t += 0.2
		for i in f.crafts.size():
			var a := f.crafts[i]
			gone[i] += a.v * 0.2
			for k in range(i + 1, f.crafts.size()):
				var b := f.crafts[k]
				if a.at.distance_squared_to(b.at) > 400.0:
					continue
				var g := _gap(a.at, a.way, a.half(), a.radius(), b.at, b.way, b.half(), b.radius())
				var key := "%s-%s" % [a.data.id, b.data.id]
				if g < float(worst.get(key, [INF])[0]):
					worst[key] = [g, roundi(t), a.at, b.at]
	for key: String in worst:
		if worst[key][0] < 1.0:
			gut.p("%s %s" % [key, worst[key]])
		assert_gt(float(worst[key][0]), 0.15, "%s kommen sich zu nah: %s" % [key, worst[key]])
	for i in f.crafts.size():
		gut.p("%s %.0f m, im Mittel %.1f von %.1f m/s" % [f.crafts[i].data.id, gone[i], gone[i] / 1200.0, f.crafts[i].data.pace])
		if not f.crafts[i].data.has("stops"):
			assert_gt(gone[i], 1200.0 * float(f.crafts[i].data.pace) * 0.6, "%s kommt nicht voran" % f.crafts[i].data.id)


## Ein Spielerboot liegt quer auf der Strecke: Der Verkehr bremst, hupt und fährt herum.
func test_verkehr_faehrt_um_liegende_spielerboote_herum() -> void:
	for id: StringName in [&"tour", &"tug", &"flash", &"sloop", &"angler"]:
		var f := Pilot.new()
		var c: FleetPilot.Craft = f.crafts.filter(func(x: FleetPilot.Craft) -> bool: return x.data.id == id)[0]
		var spot := c.route.at(c.s + 60.0)
		var wall := FleetPilot.Thing.new(spot, Vector2.ZERO, 3.4, 1.2, Vector2(1, 0))
		var list: Array[FleetPilot.Thing] = [wall]
		var least := INF
		var passed := false
		var from := c.s
		for i in 900:
			f.step(0.2, 13.0, 0.1, list, func(_p: Vector2) -> bool: return true)
			least = minf(least, _gap(c.at, c.way, c.half(), c.radius(), spot, wall.way, 3.4, 1.2))
			if fposmod(c.s - from, c.route.length) > 60.0 + 3.4 + c.half() and fposmod(c.s - from, c.route.length) < c.route.length * 0.9:
				passed = true
				break
		assert_true(passed, "%s bleibt hängen (Versatz %.1f, Tempo %.1f)" % [id, c.side, c.v])
		assert_gt(least, 0.0, "%s rammt das Boot (%.2f m)" % [id, least])


func test_stand_kommt_beim_gast_an() -> void:
	var a := Pilot.new()
	var b := Pilot.new()
	var none: Array[FleetPilot.Thing] = []
	for i in 300:
		a.step(0.2, 13.0, 0.1, none, func(_p: Vector2) -> bool: return true)
	b.unpack(a.pack())
	for i in 50:
		b.glide(0.02)
	for i in a.crafts.size():
		assert_lt(a.crafts[i].at.distance_to(b.crafts[i].at), 1.0 + a.crafts[i].v * 1.2, a.crafts[i].data.id)


## Entsteht ein Boot mit eingeschalteter Kollision im Ursprung, schießt es dort alles weg, was in der Einfahrt steht.
func test_boote_sind_erst_am_platz_fest() -> void:
	for m: Dictionary in FleetPlan.moored() + FleetPlan.BOATS:
		var v := CraftView.new(m, 0)
		var shapes := v.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D)
		assert_gt(shapes.size(), 0, v.name)
		for c: CollisionShape3D in shapes:
			assert_true(c.disabled, "%s" % v.name)
		v.free()
