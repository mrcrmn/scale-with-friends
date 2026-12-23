class_name Signals
extends Node3D
## Ampeln in der Welt: Masten, Signalgeber, Drücker und Schaltkasten aus signals.glb. Welche Lampe
## leuchtet, rechnet jeder Rechner selbst aus der gemeinsamen Spieluhr (SignalPlan), übers Netz geht nichts.

const FILE := "signals.glb"
const LAMP := preload("res://world/signal_lamp.gdshader")
const HALO := preload("res://world/signal_halo.gdshader")
const SIGHT := 280.0
const LAMP_SIGHT := 420.0
const EVERY := 0.1                 ## so oft wird nach einem Wechsel geschaut
const RED := Color("ff2410")
const YELLOW := Color("ffa80a")
const GREEN := Color("12f08a")
const WALK_WHITE := Color("d8fff0")
const DEAD_GLASS := 0.16           ## Glas ohne Strom bei Nacht: Sonst sähen im Dunkeln alle drei Farben wie an aus
const HIGH := 5.62                 ## Höhe der großen Signalgeber
const LOW := 2.5
const PLATE := 3.28                ## Vorfahrtszeichen darüber, es gilt, wenn die Ampel blinkt
const WALK := 2.25

var plan: SignalPlan
var town: TownPlan
var layout: ValleyLayout
var clock: DayClock                ## Uhr der Welt (null = Zeit kommt von show_time)
var _junctions: Array[Dictionary] = []     ## {"ji", "lamps": [{group, kind}], "colors", "mats"}
var _items: Array = []
var _lamps: Array[Dictionary] = []
var _mark: BreakPiece              ## Mast samt allem, was daran hängt
var _check := 0.0


func _init(valley: ValleyLayout, town_plan: TownPlan, day_clock: DayClock = null) -> void:
	name = "Signals"
	layout = valley
	town = town_plan
	plan = town.signals
	clock = day_clock


func _ready() -> void:
	for ji: int in plan.programs:
		_build(plan.programs[ji])
	MergedMesh.forget()
	set_process(clock != null)
	if clock:
		plan.follow(0.0, SignalPlan.time_of(clock))
	show_time(plan.now if clock else 600.0)


func _process(delta: float) -> void:
	plan.follow(delta, SignalPlan.time_of(clock))
	_check -= delta
	if _check <= 0.0:
		_check = EVERY
		show_time(plan.now)


## Lampen für die Zeit t stellen (nur was sich geändert hat, geht an die Grafikkarte).
func show_time(t: float) -> void:
	var hour := fposmod(t / plan.seconds_per_hour, DayClock.HOURS)
	var night := smoothstep(20.0, 22.0, hour) + 1.0 - smoothstep(5.0, 7.0, hour)
	for j in _junctions:
		var colors: PackedColorArray = j.colors
		var changed := false
		for i in (j.lamps as Array).size():
			var l: Dictionary = j.lamps[i]
			var on := 1.0 if is_lit(l.kind, plan.state(j.ji, l.group, t), t) else 0.0
			if colors[i].a != on:
				colors[i].a = on
				changed = true
		var dead := plan.is_dark(j.ji)
		if changed or dead != j.dead or absf(float(j.night) - night) > 0.02:
			j.night = night
			j.dead = dead
			j.colors = colors
			for m: ShaderMaterial in j.mats:
				m.set_shader_parameter("lamps", colors)
			j.mats[0].set_shader_parameter("energy", lerpf(2.6, 1.7, night))
			j.mats[0].set_shader_parameter("glass", lerpf(1.0, DEAD_GLASS, night) if dead else 1.0)
			j.mats[1].set_shader_parameter("strength", lerpf(0.55, 0.8, night))


## Brennt diese Lampe (0 Rot, 1 Gelb, 2 Grün, 3 Steh, 4 Geh, 5 Linkspfeil Rot … 7 Grün) in diesem Zustand?
static func is_lit(kind: int, s: SignalPlan.State, t: float) -> bool:
	match s:
		SignalPlan.State.RED:
			return kind in [0, 3, 5]
		SignalPlan.State.RED_YELLOW:
			return kind in [0, 1, 3, 5, 6]
		SignalPlan.State.YELLOW:
			return kind in [1, 6]
		SignalPlan.State.GREEN:
			return kind in [2, 4, 7]
		SignalPlan.State.BLINK:
			return kind == 1 and SignalPlan.blink_on(t)
	return false


# --- Aufbau -------------------------------------------------------------------------------------------------

func _build(p: SignalPlan.Program) -> void:
	var n := p.node
	_items = []
	_lamps = []
	var body := StaticBody3D.new()
	body.collision_mask = 0
	add_child(body)
	for s in plan.stands:
		if s.ji != n.id:
			continue
		var xf := RoadSigns.facing(Vector3(s.pos.x, layout.height(s.pos.x, s.pos.y), s.pos.y), s.dir)
		match s.part:
			SignalPlan.Part.MAST:
				_mast(p, s.arm, xf, body)
			SignalPlan.Part.POLE:
				_pole(p, s.arm, xf, body)
			SignalPlan.Part.WALK_POLE:
				_walk_pole(p, s.arm, xf, body)
			SignalPlan.Part.CABINET:
				_cabinet(xf, body)
	var mid := Vector3(n.pos.x, n.height, n.pos.y)
	var mi := MeshInstance3D.new()
	mi.name = "Ampel_%d" % n.id
	mi.mesh = MergedMesh.build(_items, mid)
	mi.position = mid
	mi.visibility_range_end = SIGHT
	mi.visibility_range_end_margin = 30.0
	add_child(mi)
	_junctions.append(_light_up(n.id, mid))


## Ausleger jenseits der Kreuzung mit den großen Signalgebern, einer je Spur.
func _mast(p: SignalPlan.Program, i: int, xf: Transform3D, body: StaticBody3D) -> void:
	var left := plan.group_of(p.node.id, i, true) if p.node.arms[i].has_pocket() else -1
	_mark = BreakMark.piece(FILE, &"mast", xf)
	_add(&"mast", xf)
	_add(&"arm_long" if left >= 0 else &"arm_short", xf)
	_solid(body, xf.translated_local(Vector3(0, 3.0, 0)), 0.13, 6.0)
	_head(xf.translated_local(Vector3(-2.35, HIGH, 0.1)), plan.group_of(p.node.id, i, false), false)
	if left >= 0:
		_head(xf.translated_local(Vector3(-5.5, HIGH, 0.1)), left, true)


func _head(xf: Transform3D, group: int, arrow: bool) -> void:
	_add(&"head", xf)
	for k in 3:
		_lamp(&"lens_left" if arrow else &"lens_round", xf.translated_local(Vector3(0, (1 - k) * 0.37, 0.137)), group, k + (5 if arrow else 0), 0.62)


## Mast an der Haltelinie: Wiederholer in Augenhöhe, darüber das Vorfahrtszeichen, zur Seite die
## Fußgängerampel.
func _pole(p: SignalPlan.Program, i: int, xf: Transform3D, body: StaticBody3D) -> void:
	_mark = BreakMark.piece(FILE, &"pole", xf)
	_add(&"pole", xf)
	_solid(body, xf.translated_local(Vector3(0, 1.6, 0)), 0.08, 3.2)
	var low := xf.translated_local(Vector3(0, LOW, 0.075))
	_add(&"head_low", low)
	for k in 3:
		_lamp(&"lens_small", low.translated_local(Vector3(0, (1 - k) * 0.25, 0.124)), plan.group_of(p.node.id, i, false), k, 0.34)
	var host := p.node.arms[i].host
	_add(&"sign_priority" if host else &"sign_yield", xf.translated_local(Vector3(0, PLATE + (0.0 if host else 0.1), 0.06)).scaled_local(Vector3(0.8, 0.8, 1.0)))
	_walk_head(p, i, xf, -PI * 0.5)


func _walk_pole(p: SignalPlan.Program, i: int, xf: Transform3D, body: StaticBody3D) -> void:
	_mark = BreakMark.piece(FILE, &"pole", xf)
	_add(&"pole", xf.scaled_local(Vector3(1.0, 0.82, 1.0)))
	_solid(body, xf.translated_local(Vector3(0, 1.4, 0)), 0.08, 2.8)
	_walk_head(p, i, xf, PI * 0.5)


## Fußgängerampel und Drücker: Beide Enden des Überwegs sehen einander an.
func _walk_head(p: SignalPlan.Program, i: int, xf: Transform3D, turn: float) -> void:
	var group := plan.walk_of(p.node.id, i)
	if group < 0:
		return
	var head := xf.rotated_local(Vector3.UP, turn).translated_local(Vector3(0, WALK, 0.09))
	_add(&"walk_head", head)
	_lamp(&"lens_stop", head.translated_local(Vector3(0, 0.155, 0.126)), group, 3, 0.22)
	_lamp(&"lens_walk", head.translated_local(Vector3(0, -0.155, 0.126)), group, 4, 0.22)
	_add(&"button", xf.rotated_local(Vector3.UP, PI).translated_local(Vector3(0, 1.08, 0.055)))


func _cabinet(xf: Transform3D, body: StaticBody3D) -> void:
	_mark = BreakMark.piece(FILE, &"cabinet", xf)
	_add(&"cabinet", xf)
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.5, 0.5)
	c.shape = box
	c.transform = xf.translated_local(Vector3(0, 0.75, 0))
	body.add_child(c)


func _add(model: StringName, xf: Transform3D) -> void:
	_items.append({"file": FILE, "model": model, "xf": xf, "tint": Color.WHITE, "mark": _mark})


func _lamp(model: StringName, xf: Transform3D, group: int, kind: int, halo: float) -> void:
	_lamps.append({"model": model, "xf": xf, "group": group, "kind": kind, "halo": halo, "mark": _mark})


func _solid(body: StaticBody3D, xf: Transform3D, radius: float, height: float) -> void:
	var c := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	c.shape = shape
	c.transform = xf
	body.add_child(c)


## Lampen und Lichtscheine einer Kreuzung als zwei Netze.
func _light_up(ji: int, mid: Vector3) -> Dictionary:
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	var halo := SurfaceTool.new()
	halo.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := PackedColorArray()
	var bent := []                     # je Lampe: Netz, erste Ecke, Ecken und Lage (BreakMark)
	var corners := 0
	for i in _lamps.size():
		var l := _lamps[i]
		var xf: Transform3D = l.xf
		xf.origin -= mid
		var mi := ModelShelf.take(FILE, l.model)
		var arrays := MeshSource.read(mi.mesh, 0)
		mi.free()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if l.mark:
			var loose := PackedVector3Array()
			for k: int in arrays[Mesh.ARRAY_INDEX]:
				loose.append(points[k])
			var flat := PackedVector3Array()
			flat.resize(6)
			bent.append([l.mark, 0, corners, loose, xf])
			bent.append([l.mark, 1, i * 6, flat, xf])
		corners += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		for k: int in arrays[Mesh.ARRAY_INDEX]:
			lens.set_uv(Vector2(i, 0.0))
			lens.set_normal(xf.basis * normals[k])
			lens.add_vertex(xf * points[k])
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			halo.set_uv(c)
			halo.set_uv2(Vector2(i, l.halo))
			halo.set_normal(xf.basis.z)
			halo.add_vertex(xf.origin)
		var color: Color = [RED, YELLOW, GREEN, RED, WALK_WHITE, RED, YELLOW, GREEN][l.kind]
		colors.append(Color(color, 0.0))
	while colors.size() < 96:
		colors.append(Color(0, 0, 0, 0))
	var mats: Array[ShaderMaterial] = []
	var meshes: Array[ArrayMesh] = []
	for e: Array in [[lens, LAMP, "Lampen"], [halo, HALO, "Schein"]]:
		var m := ShaderMaterial.new()
		m.shader = e[1]
		m.set_shader_parameter("lamps", colors)
		mats.append(m)
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d" % [e[2], ji]
		mi.mesh = (e[0] as SurfaceTool).commit()
		meshes.append(mi.mesh)
		mi.material_override = m
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = LAMP_SIGHT
		mi.custom_aabb = mi.mesh.get_aabb().grow(6.0)      # auch wenn ein Mast sich biegt
		add_child(mi)
	for b: Array in bent:
		BreakMark.points(b[0], meshes[b[1]], b[2], b[3], b[4], Transform3D(Basis(), mid))
	assert(_lamps.size() <= 96)
	return {"ji": ji, "lamps": _lamps, "colors": colors, "mats": mats, "night": -1.0, "dead": false}
