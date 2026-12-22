class_name TrafficVisual
extends Node3D
## Ein Verkehrsauto auf dem Bildschirm: Nahmodell mit vier drehenden Rädern, dahinter das einfache
## Fernmodell; nickt beim Bremsen, wankt in Kurven, blinkt und leuchtet. Alle Autos eines Typs
## teilen sich die Netze, alle Autos zusammen ein Material (CarPaint).

const NEAR := 62.0             ## bis hierhin das Nahmodell
const MARGIN := 4.0
const DETAIL := 150.0          ## weiter weg genügt eine einfachere Rechnung
const UNSEEN := 14.0           ## hinter der Kamera drehen sich ab hier keine Räder
const SHADOW_FAR := 130.0      ## Fernmodelle werfen nur bis hier Schatten
const RUMBLE := 0.004
const DOOR_OUT := 0.09         ## Schiebetür: erst so weit nach außen (m) …
const DOOR_BACK := 1.12        ## … dann so weit nach hinten
const DOOR_TIME := 0.9

static var _meshes := {}       ## "typ/Name" → Mesh
static var _raw := {}          ## Mesh → ausgelesene Flächen (nur Typen, die schon einen Unfall hatten)

var car: TrafficCar
var look: CarLook
var close := Node3D.new()      ## alles, was nur in der Nähe zu sehen ist
var hull := Node3D.new()       ## federt; Räder bleiben auf der Straße
var body: AnimatableBody3D     ## nur in der Nähe
var driver: BlobModel
var speed := 0.0               ## für Ton und Räder
var pace := 0.0                ## Tempo, klingt nach einem Rempler kurz nach (VanDamage: wie hart war es?)
var _skin: DentSkin            ## erst nach dem ersten Treffer
var _hurt: CarDamage
var _job := -1                 ## Netzverfeinerung im Nebenfaden
var _again := false
var _signs: Array = []         ## [Schriftzug, Ruhelage, halbe Größe]
var _near := MeshInstance3D.new()
var _far := MeshInstance3D.new()
var _wheels: Array[MeshInstance3D] = []
var away := false              ## Fahrer ist ausgestiegen (Paketbote)
var _door: MeshInstance3D      ## Schiebetür, falls das Modell eine hat
var _door_open := false
var _door_at := 0.0            ## 0 zu – 1 offen
var _spin := 0.0
var _steer := 0.0
var _yaw := INF
var _tilt := Vector2.ZERO      ## Nicken, Wanken
var _tilt_v := Vector2.ZERO
var _lamps := Vector4(-1, 0, 0, 0)
var _last_v := 0.0
var _face := BlobMood.new(0)
var _shown_honks := 0
var _shown_hazard := false
var _bumped := false           ## Warnblinker wegen eines Remplers, nicht wegen eines Arbeitshalts


func _init(c: TrafficCar) -> void:
	car = c
	look = CarLooks.look(c.type, c.look_seed)
	name = "Car%d" % c.id
	speed = c.v
	_last_v = c.v
	_shown_honks = c.honks & 3
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(close)
	close.add_child(hull)
	_near.mesh = mesh(c.data, "Near")
	_near.visibility_range_end = NEAR
	_near.visibility_range_end_margin = MARGIN
	hull.add_child(_near)
	_far.mesh = mesh(c.data, "Far")
	_far.visibility_range_begin = NEAR
	_far.visibility_range_begin_margin = MARGIN
	add_child(_far)
	if has_mesh(c.data, "Door"):
		_door = MeshInstance3D.new()
		_door.mesh = mesh(c.data, "Door")
		_door.visibility_range_end = NEAR
		_door.visibility_range_end_margin = MARGIN
		hull.add_child(_door)
	for mi: MeshInstance3D in [_near, _far, _door]:
		if mi:
			CarPaint.apply(mi, c.data, look)
	hull.add_child(CarText.new(c.data, look))
	for i in 4:
		var w := MeshInstance3D.new()
		w.mesh = wheel(look.rim)
		w.visibility_range_end = NEAR
		w.visibility_range_end_margin = MARGIN
		CarPaint.apply(w, c.data, look)
		close.add_child(w)
		_wheels.append(w)


## Netz aus <typ>_lod.glb; einmal geladen, dann für alle Autos dieses Typs dasselbe.
static func mesh(data: CarData, node: String) -> Mesh:
	return _load(data.file("_lod"), node)


## Hat dieser Typ ein eigenes Netz mit diesem Namen? Die Schiebetür gibt es nur am Postvan.
static func has_mesh(data: CarData, node: String) -> bool:
	mesh(data, "Near")                     # lädt alle Netze der Datei
	return _meshes.has(data.file("_lod") + "/" + node)


static func wheel(rim: StringName) -> Mesh:
	return _load("cars/wheels.glb", rim)


## Alle Netze, Räder und einen Fahrer mit Hut schon beim Start laden, damit es später nicht ruckelt.
static func warm_up() -> void:
	for c in CarLooks.cars():
		mesh(c, "Near")
		wheel(c.rims[0])
	BlobModel.new(Palette.blob(0), Wardrobe.all()[-1].id).free()


static func _load(file: String, node: String) -> Mesh:
	var key := file + "/" + node
	if not _meshes.has(key):
		var root := (load(ModelLib.DIR + file) as PackedScene).instantiate()
		for mi in ModelLib.meshes(root):
			for i in mi.mesh.get_surface_count():
				var slot := mi.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
				mi.mesh.surface_set_material(i, CarPaint.material() if slot == "car" else ModelLib.material(slot))
			_meshes[file + "/" + String(mi.name)] = mi.mesh
		root.free()
	return _meshes[key]


## Lage des Autos: Vorder- und Hinterachse stehen auf dem Weg. ahead = Meter seit dem letzten
## Rechenschritt.
func pose(g: LaneGraph, ahead: float) -> Transform3D:
	var base := car.data.wheelbase()
	var f := car.path(g, ahead)
	var r := car.path(g, ahead - base)
	var back := (r - f).normalized()
	var right := Vector3.UP.cross(back).normalized()
	f += right * car.off
	r += right * car.off_rear
	back = (r - f).normalized()
	right = Vector3.UP.cross(back).normalized()
	return Transform3D(Basis(right, back.cross(right), back), f - back * car.data.front_z)


## In der Ferne genügt die Richtung der Spur.
func _far_pose(g: LaneGraph, ahead: float) -> Transform3D:
	var here := g.lanes[car.lane]
	var back := -here.heading(car.s + ahead)
	var right := Vector3.UP.cross(back).normalized()
	return Transform3D(Basis(right, back.cross(right), back), car.path(g, ahead) + right * car.off - back * car.data.front_z)


## Jedes Bild: Lage, Räder, Federung, Lampen. eye = Kamera, look_dir = ihre Blickrichtung.
func update(g: LaneGraph, ahead: float, delta: float, eye: Vector3, look_dir: Vector3, headlights: bool, time: float) -> void:
	var d := position.distance_to(eye)
	var first := _lamps.x < 0.0
	if d > DETAIL and not first and (Engine.get_process_frames() + car.id) % 2 == 0:
		return                             # in der Ferne genügt jedes zweite Bild
	transform = pose(g, ahead) if d < DETAIL or first else _far_pose(g, ahead)
	speed = car.v
	pace = maxf(car.v, pace - 30.0 * delta)
	_set_lamps(headlights, time)
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < SHADOW_FAR else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	close.visible = d < NEAR + MARGIN * 2.0
	# Auch wenn gerade niemand hinschaut, sonst stünde sie beim Umdrehen noch zu
	if _door and _door_at != float(_door_open):
		_slide_door(move_toward(_door_at, float(_door_open), delta / DOOR_TIME))
		if _door_at == 0.0:
			Sfx.play("flap", _door_place(), -6.0, 1.25)
	if not close.visible or (d > UNSEEN and (position - eye).dot(look_dir) < 0.0):
		_yaw = INF
		_last_v = car.v
		return
	var yaw := basis.get_euler().y
	if _yaw == INF:
		_yaw = yaw
	var turn := angle_difference(_yaw, yaw) / maxf(delta, 0.001)
	_yaw = yaw
	_spring(delta, turn)
	_roll_wheels(g, ahead, delta)
	if driver:
		_drive_pose(delta, eye, time)


func _spring(delta: float, turn: float) -> void:
	var acc := clampf((car.v - _last_v) / maxf(delta, 0.001), -9.0, 5.0)
	_last_v = lerpf(_last_v, car.v, 1.0 - exp(-10.0 * delta))
	var soft := clampf(car.data.height / 1.7, 0.8, 1.5)
	var want := Vector2(clampf(acc * 0.0065, -0.045, 0.03), clampf(-car.v * turn * 0.011, -0.055, 0.055)) * soft
	var dt := minf(delta, 0.033)
	_tilt_v += ((want - _tilt) * 90.0 - _tilt_v * 9.0) * dt
	_tilt += _tilt_v * dt
	hull.rotation = Vector3(_tilt.x, 0.0, _tilt.y)
	hull.position.y = sin(position.x * 3.1) * sin(position.z * 2.7) * RUMBLE * minf(car.v * 0.3, 1.0)


func _roll_wheels(g: LaneGraph, ahead: float, delta: float) -> void:
	var data := car.data
	_spin = fmod(_spin - car.v * delta / data.wheel_radius, TAU)
	var to := car.path(g, ahead + 1.2) - car.path(g, ahead - 0.2)
	var local := basis.inverse() * to
	var want := clampf(atan2(-local.x, -local.z) + (car.off_rear - car.off) * 0.25, -0.65, 0.65)
	_steer = lerpf(_steer, want, 1.0 - exp(-9.0 * delta))
	place_wheels()


func place_wheels() -> void:
	var data := car.data
	var scaling := Vector3(data.wheel_half, data.wheel_radius, data.wheel_radius)
	for i in 4:
		var left := i % 2 == 0
		var b := Basis(Vector3.UP, _steer) if i < 2 else Basis()
		b = b * Basis(Vector3.RIGHT, _spin)
		if left:
			b = b * Basis(Vector3.UP, PI)
		_wheels[i].transform = Transform3D(b.scaled_local(scaling),
			Vector3(-data.wheel_x if left else data.wheel_x, data.wheel_radius, data.front_z if i < 2 else data.rear_z))


func _set_lamps(headlights: bool, time: float) -> void:
	var on := 1.0 if fmod(time * 1.5 + car.id * 0.37, 1.0) < 0.5 else 0.0
	var side := car.blink_side
	var warn := car.hazard > 0.0
	var turning := car.data.beacon or (warn and look.wears(car.data, &"LightBar"))
	var l := Vector4((1.0 if headlights else 0.0) + (2.0 if turning else 0.0), 1.0 if car.braking else 0.0,
		on if warn or side < 0 else 0.0, on if warn or side > 0 else 0.0)
	if l != _lamps:
		_lamps = l
		CarPaint.set_lamps(_near, l)
		CarPaint.set_lamps(_far, l)


## Fahrer ans Steuer setzen, ins Robotaxi einen Fahrgast (nur in der Nähe).
func seat_driver() -> void:
	var room := (car.data.headroom - car.data.seats[0].y) / car.data.seat_scale
	if car.data.id == Courier.VAN:
		driver = Courier.in_uniform()
	else:
		driver = BlobModel.new(Palette.blob(look.driver_color), look.driver_hat)
	if car.data.id != Courier.VAN and look.driver_hat != &"" and driver.top > room:
		driver.free()
		driver = BlobModel.new(Palette.blob(look.driver_color))
	if driver.antenna and driver.top > room:
		driver.antenna.hide()
	driver.position = car.data.seats[0]
	driver.scale = Vector3.ONE * car.data.seat_scale
	for i in driver.arms.size():
		var sgn := -1.0 if i == 0 else 1.0
		driver.arms[i].rotation = Vector3(0.35 if car.data.driverless else 1.18, 0.0, sgn * -0.08)
	hull.add_child(driver)


func remove_driver() -> void:
	driver.queue_free()
	driver = null


## Paketbote bei der Arbeit: Schiebetür auf oder zu, Fahrer draußen oder am Steuer. now = ohne
## Bewegung, wenn das Auto gerade erst auf den Bildschirm kommt.
func serve(open: bool, out: bool, now := false) -> void:
	away = out
	if driver:
		driver.visible = not out
	if _door == null or open == _door_open:
		return
	_door_open = open
	if now:
		_slide_door(float(open))
	else:
		Sfx.play("door_roll", _door_place(), -9.0, 1.7)


func _door_place() -> Vector3:
	return to_global(_door.get_aabb().get_center())


func _slide_door(to: float) -> void:
	_door_at = to
	_door.position = Vector3(DOOR_OUT * smoothstep(0.0, 0.22, to), 0.0, DOOR_BACK * smoothstep(0.15, 1.0, to))


func _drive_pose(delta: float, eye: Vector3, time: float) -> void:
	var cross := not car.data.driverless and (_bumped or car.waited > TrafficSim.HONK_AFTER)
	_face.step(delta, BlobMood.Mood.ANGRY if cross else BlobMood.Mood.HAPPY)
	driver.set_face(_face)
	var to := driver.global_transform.affine_inverse() * eye
	var yaw := atan2(-to.x, -to.z)
	# Wer nah vor oder neben dem Auto steht, wird angeschaut
	var near := absf(yaw) < 1.3 and to.length() < 14.0
	var goal := Vector2(yaw, atan2(to.y - 1.0, Vector2(to.x, to.z).length())) if near else Vector2(_steer * 0.8, 0.0)
	driver.look(goal.x, goal.y)
	driver.pivot.rotation = Vector3(-_tilt.x * 2.0, clampf(goal.x, -0.5, 0.5) * 0.6, -_tilt.y * 2.5)
	driver.pivot.scale.y = 1.0 + sin(time * 2.3 + car.id) * 0.012


## Kollision nur in der Nähe eines Spielers; fährt fest auf der Spur, der Van prallt daran ab.
## at = Lage in der Welt: Sie muss schon beim Einhängen stimmen, sonst steht der Körper einen
## Moment lang im Ursprung, also in der Garage, und drückt den Spieler durch den Boden.
func make_body(on: bool, at := Transform3D.IDENTITY) -> void:
	if on == (body != null):
		return
	if not on:
		body.queue_free()
		body = null
		return
	var data := car.data
	body = AnimatableBody3D.new()
	body.name = "Body"
	body.sync_to_physics = false
	body.top_level = true
	body.transform = at
	body.collision_layer = Van.LAYER
	body.collision_mask = 0
	var full := data.height > 2.3 or data.driverless
	var belt := data.height if full else data.zones.z + data.zones.w
	_box(Vector3(data.width, belt - 0.25, data.length()), Vector3(0, (belt + 0.25) * 0.5, (data.span.x + data.span.y) * 0.5))
	if not full:
		var top := data.height - belt
		_box(Vector3(data.width * 0.8, top, 1.9), Vector3(0, belt + top * 0.5, data.seats[0].z + 0.35))
	add_child(body)


func _box(size: Vector3, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = at
	body.add_child(cs)


# --- Schäden ----------------------------------------------------------------------------------

## Beulen und Kratzer zeigen (DamageSync). Erst jetzt bekommt das Auto eigene Materialien; die Netze
## verfeinert ein Nebenfaden rund um die Treffer.
func show_damage(d: CarDamage) -> void:
	_hurt = d
	if _skin == null:
		_skin = DentSkin.new()
		for mi: MeshInstance3D in [_near, _far, _door]:
			if mi:
				for i in mi.mesh.get_surface_count():
					mi.set_surface_override_material(i, _skin.of(mi.mesh.surface_get_material(i)))
		var text := hull.get_node_or_null("Text")
		for t: MeshInstance3D in (text.get_children() if text else []):
			var size := t.mesh.get_aabb().size * t.scale
			_signs.append([t, t.transform, Vector2(size.x, size.y) * 0.5])
	_skin.show(d)
	for e: Array in _signs:
		(e[0] as Node3D).transform = d.lay(e[1], e[2])
	_reshape()


func _reshape() -> void:
	if _job >= 0:
		_again = true
		return
	_again = false
	var work := []
	for mi: MeshInstance3D in [_near, _door]:
		if mi:
			var whole := mesh(car.data, "Near" if mi == _near else "Door")
			if not _raw.has(whole):
				_raw[whole] = MeshShaping.read(whole)
			work.append([mi, _raw[whole]])
	_job = WorkerThreadPool.add_task(_refine.bind(work, DentSkin.reach(_hurt)), false, "Dellen im Verkehrsauto")


func _refine(work: Array, balls: PackedVector4Array) -> void:
	var out := []
	for e: Array in work:
		out.append([e[0], MeshShaping.refine(e[1], balls)])
	_refined.call_deferred(out)


func _refined(out: Array) -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	if not is_inside_tree():
		return
	for e: Array in out:
		(e[0] as MeshInstance3D).mesh = MeshShaping.build(e[1])
	if _again:
		_reshape()


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


## Hupen oder Rempler seit dem letzten Bild? Spielt den Ton und wackelt.
func react(dist: float) -> void:
	var honked := car.honks & 3 != _shown_honks
	if honked:
		_shown_honks = car.honks & 3
		if dist < 140.0:
			Sfx.play("honk", global_position + Vector3.UP, -5.0, car.data.honk_pitch)
	var warn := car.hazard > 0.0
	if warn and not _shown_hazard and honked:     # nach einem Rempler hupt jeder sofort
		_bumped = true
		if dist < 60.0:
			_tilt_v += Vector2(randf_range(-0.8, 0.8), randf_range(-0.9, 0.9))
			Sfx.play("thud", global_position, -1.0, 0.7)
	_bumped = _bumped and warn
	_shown_hazard = warn
