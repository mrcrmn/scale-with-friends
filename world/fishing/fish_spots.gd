class_name FishSpots
extends Node3D
## Gute Stellen auf dem Wasser: Möwen kreisen darüber, Ringe laufen über die Fläche, ab und zu springt ein
## Fisch. Schimmert eine Stelle golden, stehen dort die seltenen. Alles nur Bild, die Plätze rechnet FishPlan.

const SEEN := 260.0
const CLOSE := 95.0              ## ab hier Ringe, Sprünge und Rufe
const GULLS := 4
const HEIGHT := Vector2(4.5, 8.0)
const FADE_S := 6.0              ## so lange ziehen die Möwen um, wenn die Schwärme wandern

var sync: FishingSync
var _flocks: Array[Dictionary] = []      ## {root, gulls: [{node, l, r, a, r0, h, speed, flap}], glow, at, shiny, ring, jump, cry}
var _slot := -1
var _t := 0.0
var _jumps: Array[Dictionary] = []


func _init(s: FishingSync) -> void:
	sync = s
	name = "Schwaerme"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(dt: float) -> void:
	_t += dt
	if DisplayServer.get_name() == "headless":
		return
	var list := sync.spots()
	if sync._slot != _slot:
		_slot = sync._slot
		_settle(list)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for f in _flocks:
		_fly(f, cam.global_position, dt)
	_jump_on(dt)


## Neue Plätze: Die Schwärme fliegen dorthin um.
func _settle(list: Array[Dictionary]) -> void:
	while _flocks.size() < list.size():
		_flocks.append(_flock())
	for i in _flocks.size():
		var f := _flocks[i]
		f.on = i < list.size()
		if not f.on:
			(f.root as Node3D).visible = false
			continue
		var to := Vector3(list[i].pos.x, ValleyLayout.WATER_LEVEL, list[i].pos.y)
		f.from = f.at if (f.at as Vector3).is_finite() else to
		f.to = to
		f.move = 0.0
		f.shiny = list[i].shiny
		f.river = list[i].river


func _flock() -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var gulls := []
	for i in GULLS:
		var g := ModelShelf.take("fishing.glb", &"seagull")
		root.add_child(g)
		g.scale = Vector3.ONE * randf_range(1.25, 1.55)
		for m in ModelLib.meshes(g):
			m.visibility_range_end = SEEN
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gulls.append({"node": g, "l": g.find_child("Wing_L*", true, false), "r": g.find_child("Wing_R*", true, false), "a": TAU * i / GULLS + randf(),
			"far": randf_range(2.6, 6.0), "h": randf_range(HEIGHT.x, HEIGHT.y), "speed": randf_range(0.5, 0.8) * (1.0 if i % 3 else -1.0), "flap": randf() * TAU})
	var glow := OmniLight3D.new()
	glow.light_color = FishRarity.color(FishRarity.Tier.LEGENDARY)
	glow.omni_range = 11.0
	glow.shadow_enabled = false
	glow.visible = false
	root.add_child(glow)
	glow.position.y = 1.2
	return {"root": root, "gulls": gulls, "glow": glow, "at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "move": 1.0, "shiny": false, "river": false,
		"on": true, "ring": randf(), "jump": randf_range(3.0, 9.0), "cry": randf_range(2.0, 8.0), "spark": 0.0}


func _fly(f: Dictionary, eye: Vector3, dt: float) -> void:
	if not f.on:
		return
	f.move = minf(f.move + dt / FADE_S, 1.0)
	f.at = (f.from as Vector3).lerp(f.to, smoothstep(0.0, 1.0, f.move))
	var root: Node3D = f.root
	root.global_position = f.at
	var far := eye.distance_to(f.at)
	root.visible = far < SEEN
	if not root.visible:
		return
	var night := _night()
	for g: Dictionary in f.gulls:
		var n: Node3D = g.node
		n.visible = night < 0.9
		g.a += g.speed * dt
		g.flap += dt * (9.0 if sin(_t * 0.7 + g.h) > 0.1 else 1.6)      # mal schlagen, mal gleiten
		var dive := maxf(sin(_t * 0.31 + g.h * 5.0) - 0.86, 0.0) * 6.0
		var r: float = g.far
		n.position = Vector3(cos(g.a) * r, g.h - dive * (g.h - 0.6) * 0.95, sin(g.a) * r)
		var way := Vector3(-sin(g.a), 0, cos(g.a)) * signf(g.speed)
		var bank := 0.35 * signf(g.speed)
		n.basis = (Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, bank)).scaled(Vector3.ONE * 1.4)
		var up := sin(g.flap) * 0.55 + 0.12
		if g.l and g.r:
			(g.l as Node3D).rotation.z = -up
			(g.r as Node3D).rotation.z = up
	var glow: OmniLight3D = f.glow
	glow.visible = f.shiny and far < 120.0
	if glow.visible:
		glow.light_energy = 0.8 + 0.4 * sin(_t * 1.9)
	if far > CLOSE or f.move < 1.0:
		return
	f.ring -= dt
	if f.ring <= 0.0:
		f.ring = randf_range(0.5, 1.3)
		SwimRings.at(self, _near(f.at, 5.0), randf_range(0.3, 0.9))
	f.jump -= dt
	if f.jump <= 0.0:
		f.jump = randf_range(5.0, 13.0)
		_leap(_near(f.at, 6.0))
	f.cry -= dt
	if f.cry <= 0.0 and night < 0.5:
		f.cry = randf_range(5.0, 14.0)
		Sfx.play("gull", f.at + Vector3.UP * 6.0, -4.0, randf_range(0.92, 1.12))
	if f.shiny and Fx._on():
		f.spark -= dt
		if f.spark <= 0.0:
			f.spark = 0.35
			Fx.stage.burst(FxParticles.Form.SPARK, 4, _near(f.at, 6.0) + Vector3.UP * 0.15, {"colors": Fx.GOLD, "speed": Vector2(0.2, 0.8), "life": Vector2(1.2, 2.4),
				"size": Vector2(0.04, 0.09), "spread": 0.3, "gravity": -0.2, "box": Vector3(2.0, 0.0, 2.0)})


func _night() -> float:
	if Game.sim == null:
		return 0.0
	var h: float = Game.sim.clock.hours
	return 1.0 if h < 4.8 or h > 21.6 else 0.0


static func _near(at: Vector3, r: float) -> Vector3:
	var a := randf() * TAU
	return at + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * r


# --- Springende Fische ----------------------------------------------------------------------------

func _leap(at: Vector3) -> void:
	if _jumps.size() >= 4:
		return
	var small: Array[FishData] = FishBook.fish().filter(func(f: FishData) -> bool: return f.is_small() and not f.junk)
	if small.is_empty():
		return
	var v := ItemVisual.build(small.pick_random())
	add_child(v)
	var a := randf() * TAU
	_jumps.append({"node": v, "from": at, "way": Vector3(cos(a), 0, sin(a)) * randf_range(1.2, 2.2), "t": 0.0, "high": randf_range(0.6, 1.1)})
	Sfx.play("splash", at, -14.0, 1.4)
	FishLine.splash(at, 0.25)


func _jump_on(dt: float) -> void:
	for j in _jumps.duplicate():
		j.t += dt / 0.75
		var t: float = j.t
		var v: Node3D = j.node
		if t >= 1.0:
			var end: Vector3 = j.from + j.way
			Sfx.play("splash", end, -11.0, 1.2)
			FishLine.splash(end, 0.4)
			SwimRings.at(self, end, 0.9)
			v.queue_free()
			_jumps.erase(j)
			continue
		var p: Vector3 = j.from + j.way * t + Vector3.UP * (4.0 * t * (1.0 - t) * j.high - 0.05)
		var vel: Vector3 = j.way + Vector3.UP * 4.0 * (1.0 - 2.0 * t) * j.high
		v.global_transform = Transform3D(Basis.looking_at(vel.normalized(), Vector3.UP) * Basis(Vector3.UP, sin(t * 20.0) * 0.2), p)
