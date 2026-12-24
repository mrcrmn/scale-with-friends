class_name BoatTraffic
extends Node3D
## Bootsverkehr auf See, Fluss und im Hafen: Ausflugsboot, Segler, Angler, Schlepper mit Schute, Flitzer, Ruderer,
## Stehbretter, dazu Boote am Steg, vor Anker und die Tonnen im Fahrwasser.
##
## Der Host rechnet FleetPilot zehnmal je Sekunde weiter und schickt zweimal je Sekunde Weg, Tempo und Versatz;
## alle zeichnen daraus selbst. Gelegt wird jedes Boot auf dieselben Wellen, auf denen auch die Spielerboote fahren.

const THINK := 0.1               ## s
const SEND := 0.5
const SHOAL := 1.1               ## m: flacher weicht niemand hin
const LOOK := 170.0              ## m: so nah an einem Spieler verschwindet oder erscheint kein Boot

var world: Node
var pilot := FleetPilot.new()
var views: Array[CraftView] = []
var still: Array[CraftView] = []         ## festgemacht oder vor Anker
var buoys: Array[Node3D] = []
var _flat: Array[Transform3D] = []       ## Lage der Festgemachten ohne Schaukeln
var _ropes: Array[Mooring] = []
var _tied: Array = []                    ## je Leine [Boot, Klampe, Steg]
var _tow: Mooring
var _lamps: Array[MeshInstance3D] = []
var _lamp_mats: Array[StandardMaterial3D] = []
var _think := 0.0
var _send := 0.0
var _slow := 0.0
var _tick := 0
var _lit := -1.0


func _init(w: Node) -> void:
	world = w
	name = "Bootsverkehr"


func _ready() -> void:
	pilot.deep = func(p: Vector2) -> bool: return world.valley.height(p.x, p.y) < ValleyLayout.WATER_LEVEL - SHOAL
	for i in pilot.crafts.size():
		var v := CraftView.new(pilot.crafts[i].data, i)
		add_child(v)
		views.append(v)
	for m in FleetPlan.moored():
		var v := CraftView.new(m, 100 + still.size())
		v.transform = m.xf
		add_child(v)
		still.append(v)
		_flat.append(m.xf)
		if not Args.is_headless():
			for t: Array in m.ties:
				_ropes.append(_rope())
				_tied.append([v, t[1], t[0]])
	if not Args.is_headless():
		_tow = _rope()
		_tow.visibility_range_end = 160.0
		_lay_buoys()
	_settle_all()


func _rope() -> Mooring:
	var m := Mooring.new()
	add_child(m)
	return m


func _lay_buoys() -> void:
	for b: Array in FleetPlan.BUOYS:
		var n := Node3D.new()
		n.position = Vector3(b[1].x, ValleyLayout.WATER_LEVEL, b[1].y)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)
		var mi := ModelShelf.take("boats/fleet.glb", b[0])
		mi.visibility_range_end = 380.0
		n.add_child(mi)
		var lamp := ModelShelf.take("boats/fleet.glb", StringName(str(b[0]) + "Lamp")) if ModelShelf.has("boats/fleet.glb", StringName(str(b[0]) + "Lamp")) else null
		if lamp:
			lamp.visibility_range_end = 600.0
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(lamp)
			var m := lamp.get_active_material(0) as StandardMaterial3D
			if m:
				m = m.duplicate()
				lamp.set_surface_override_material(0, m)
				_lamps.append(lamp)
				_lamp_mats.append(m)
		buoys.append(n)


func _decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _hours() -> float:
	return BoatLights.hours(self)


# --- Fahren -------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_tick += 1
	if _decides():
		_think += dt
		if _think >= THINK:
			pilot.step(_think, _hours(), Waves.hs, _strangers(), _watched)
			_think = 0.0
			for i in pilot.honks:
				_honk(i)
				if Net.is_online():
					_honk.rpc(i)
		_send += dt
		if _send >= SEND and Net.is_online():
			_send = 0.0
			_fleet.rpc(pilot.pack())
	else:
		pilot.glide(dt)
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3(0, 0, 0)
	for i in views.size():
		var c := pilot.crafts[i]
		var v := views[i]
		v.hide_away(c.away)
		if c.away:
			continue
		var far := Vector2(eye.x, eye.z).distance_to(c.at)
		if far > CraftView.MOVE and (_tick + i) % 6 != 0:
			continue
		var since := _think if _decides() else 0.0       # seit der letzten Entscheidung gefahren
		var flat := FleetPlan.place(c.route, c.s + c.v * since, c.side + c.drift * since, minf(c.half(), 5.0), -atan2(c.drift, maxf(c.v, 0.6)) * 0.8)
		v.speed = c.v
		v.scared = c.scared
		v.helm = clampf(-c.route.bend(c.s + 3.0) * 14.0 - c.drift * 0.6, -1.0, 1.0)
		v.ride(flat, far < CraftView.MOVE, dt * (1.0 if far < CraftView.MOVE else 6.0))
	for i in still.size():
		if eye.distance_to(_flat[i].origin) < CraftView.MOVE:
			still[i].ride(_flat[i], true, dt)
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.4
		_settle_all()


## Was die Verkehrsboote sehen: Spielerboote und wer schwimmt.
func _strangers() -> Array[FleetPilot.Thing]:
	var out: Array[FleetPilot.Thing] = []
	for b: Boat in world.boats.boats:
		var v := b.velocity() if not b.resting else Vector3.ZERO
		var f := -b.global_basis.z
		out.append(FleetPilot.Thing.new(Vector2(b.global_position.x, b.global_position.z), Vector2(v.x, v.z), b.tune.length * 0.5, b.tune.beam * 0.5, Vector2(f.x, f.z).normalized()))
	for id: int in world.blobs:
		var blob: Blob = world.blobs[id]
		if is_instance_valid(blob) and blob.swim.swims:
			out.append(FleetPilot.Thing.new(Vector2(blob.global_position.x, blob.global_position.z)))
	return out


func _watched(at: Vector2) -> bool:
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if is_instance_valid(b) and Vector2(b.global_position.x, b.global_position.z).distance_to(at) < LOOK:
			return true
	return false


@rpc("authority", "call_remote", "unreliable_ordered")
func _fleet(d: PackedFloat32Array) -> void:
	pilot.unpack(d)


@rpc("authority", "call_remote", "unreliable")
func _honk(i: int) -> void:
	if i >= 0 and i < views.size():
		views[i].honk()


## Kollision nur um Spieler herum, Lichter nach der Uhr.
func _settle_all() -> void:
	for list: Array in [views, still]:
		for v: CraftView in list:
			if v.visible:
				v.set_solid(_near_player(v.global_position))
	var h := _hours()
	var level := 1.0 if h > Traffic.LIGHTS_FROM or h < Traffic.LIGHTS_TO else 0.0
	if level != _lit:
		_lit = level
		for list: Array in [views, still]:
			for v: CraftView in list:
				v.light(level)


func _near_player(p: Vector3) -> bool:
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if is_instance_valid(b) and b.global_position.distance_to(p) < CraftView.SOLID:
			return true
	return false


# --- Bild ---------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if Args.is_headless():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var player: Vector3 = world.local_blob.global_position if is_instance_valid(world.local_blob) else Vector3.INF
	for list: Array in [views, still]:
		for v: CraftView in list:
			if v.visible:
				v.show_life(dt, eye.distance_to(v.global_position), player)
	for i in buoys.size():
		var n := buoys[i]
		if eye.distance_to(n.position) < CraftView.MOVE:
			var up := Waves.normal(n.position.x, n.position.z, 0.8)
			up = (up + Vector3(0, 0.6, 0)).normalized()
			n.basis = Basis(Quaternion(Vector3.UP, up))
			n.position.y = ValleyLayout.WATER_LEVEL + Waves.height(n.position.x, n.position.z) + WakeField.here(n.position.x, n.position.z)
	# Tonnen blinken: rot und grün versetzt, nur im Dunkeln
	for i in _lamp_mats.size():
		var on := _lit > 0.0 and fmod(Waves.time + i * 0.7, 3.0) < 0.6
		_lamp_mats[i].emission_energy_multiplier = 9.0 if on else 0.15
	for i in _ropes.size():
		var t: Array = _tied[i]
		if eye.distance_to(t[2]) < Mooring.SEEN:
			_ropes[i].span(t[2], (t[0] as CraftView).get_global_transform_interpolated() * (t[1] as Vector3), 0.18)
	_draw_tow(eye)


## Schleppleine zwischen Schlepper und Schute.
func _draw_tow(eye: Vector3) -> void:
	for i in pilot.crafts.size():
		var c := pilot.crafts[i]
		if c.tail < 0:
			continue
		var front := views[c.tail]
		_tow.visible = not c.away and eye.distance_to(front.global_position) < 160.0
		if _tow.visible:
			_tow.span(front.get_global_transform_interpolated() * Vector3(0, 1.05, 2.6), views[i].get_global_transform_interpolated() * Vector3(0, 0.75, -6.2), 0.35)


# --- Beitritt -----------------------------------------------------------------------------------

func snapshot() -> PackedFloat32Array:
	return pilot.pack()


func apply_snapshot(d: Variant) -> void:
	if d is PackedFloat32Array:
		pilot.unpack(d)
