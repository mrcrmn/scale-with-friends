class_name Traffic
extends Node3D
## Straßenverkehr der Welt. Der Host rechnet alle Autos (TrafficSim, TrafficSpawner) und schickt
## ihren Stand fünfmal je Sekunde, rund 15 Byte je Auto; Gäste rollen sie dazwischen auf denselben
## Spuren weiter. Aussehen, Ton, Fahrer und Kollision entstehen auf jedem Rechner selbst, Letzteres
## nur in der Nähe.

signal compared(ok: bool, text: String)   ## Gast: Ergebnis von ask_host()

const PARTS := 6               ## jeder Physikschritt rechnet ein Sechstel der Autos (jedes 20-mal je Sekunde)
const SEND_EVERY := 0.2
const SPAWN_EVERY := 0.35
const NEAR_EVERY := 0.15       ## Fahrer, Licht und Ton neu verteilen
const BODY_DIST := 45.0
const DRIVERS := 6
const DRIVER_DIST := 34.0
const LAMPS := 6
const LAMP_DIST := 90.0
const VOICES := 5
const VOICE_DIST := 70.0
const KNOCK_SPEED := 2.6       ## ab hier wirft ein Auto einen Blob um
const LIGHTS_FROM := 18.75     ## Scheinwerfer an
const LIGHTS_TO := 6.75

var world: Node
var enabled := false
var graph: LaneGraph
var sim: TrafficSim
var spawner: TrafficSpawner
var visuals := {}              ## Auto-id → TrafficVisual
var duty := {}                 ## Auto-id → [Tür offen, Fahrer draußen]: Postvan beim Ausliefern
var _started := false
var _step := 0
var _time := 0.0
var _send_t := 0.0
var _spawn_t := 0.0
var _near_t := 0.0
var _props_t := 0.0
var _road_props: Array[Node3D] = []
var _van_pos := Vector3.INF
var _van_vel := Vector3.ZERO
var _lamps: Array[SpotLight3D] = []
var _voices: Array[AudioStreamPlayer3D] = []


func _init(w: Node) -> void:
	world = w
	name = "Traffic"
	enabled = Args.traffic > 0.0 and not Args.autotest and Args.minigame == &"" and Args.cars == ""


func _ready() -> void:
	if not enabled:
		return
	var roads: RoadNetwork = world.valley.roads
	graph = LaneGraph.new(roads, RoadBuilder.LIFT, world.town.junctions, world.town.signals)
	# Wo Spieler ein- und ausfahren, staut sich niemand
	for at: Vector3 in [Vector3(0.0, 0.0, Street.Z), TownPlan.SHOP, TownPlan.HALL, CourierService.street(Datacenter.SITE, Vector3.ZERO, world.valley)]:
		graph.keep_clear(at, 7.0, 26.0)
	sim = TrafficSim.new(graph, 7 if Args.screenshot_path != "" else int(randi()))
	spawner = TrafficSpawner.new(sim, Args.traffic)
	TrafficVisual.warm_up()
	for i in LAMPS:
		var l := SpotLight3D.new()
		l.light_color = Color("ffdca0")
		l.spot_angle_attenuation = 2.2
		l.light_energy = 0.0
		l.spot_range = 26.0
		l.spot_angle = 42.0
		l.spot_attenuation = 0.8
		l.visible = false
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(l)
		_lamps.append(l)
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.stream = Sfx.loop("car")
		p.bus = Sfx.BUS_WORLD
		p.unit_size = 5.0
		p.max_distance = VOICE_DIST + 15.0
		p.volume_db = -60.0
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(p)
		_voices.append(p)


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if Net.is_host():
		_host_step(delta)
	else:
		sim.clock += delta
		for c in sim.cars:
			c.coast(graph, delta)
			c.clock = sim.clock
	_move_bodies()
	_knock_blob()


# --- Host -----------------------------------------------------------------------------

func _host_step(delta: float) -> void:
	_track_van(delta)
	if not _started:
		if world.blobs.is_empty() or world.van.scripted:
			return
		_started = true
		_watch_players()
		if world.get_node_or_null("Intro") == null:
			spawner.fill()
	_step = (_step + 1) % PARTS
	if _step == 0:
		_props_t -= delta * PARTS
		_watch_road()
	sim.signal_time = world.town.signals.now
	sim.advance(delta, _step, PARTS)
	_check_van_hits()
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = SPAWN_EVERY
		_watch_players()
		spawner.tick()
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = SEND_EVERY
		if Net.is_online() and Net.players.size() > 1:
			_state.rpc(pack())


func _track_van(delta: float) -> void:
	var p: Vector3 = world.van.global_position
	if _van_pos != Vector3.INF:
		var v := (p - _van_pos) / delta
		_van_vel = _van_vel.lerp(v, 0.15) if v.length() < 80.0 else Vector3.ZERO
	_van_pos = p


func _watch_players() -> void:
	spawner.hour = world.day_night.clock.hours
	spawner.viewers.clear()
	for b: Blob in world.blobs.values():
		if not b.has_meta("dummy"):
			spawner.viewers.append(TrafficSpawner.Viewer.new(b.global_position, Basis(Vector3.UP, b.look_yaw) * Vector3.FORWARD))


## Was den Autos im Weg sein kann: Van, Blobs und Gegenstände auf der Fahrbahn.
func _watch_road() -> void:
	var list: Array[TrafficSim.Obstacle] = []
	var van: Van = world.van
	for z in [-1.65, 0.0, 1.65]:
		list.append(TrafficSim.Obstacle.new(van.global_transform * Vector3(0, 0, z), 1.0, _van_vel, true))
	for b: Blob in world.blobs.values():
		if b.vehicle == null:
			var at := b.ragdoll_body.torso.global_position if b.is_ragdoll() and b.ragdoll_body else b.global_position
			var o := TrafficSim.Obstacle.new(at, 0.45, b.velocity)
			o.walker = not b.is_ragdoll()      # für ihn halten die Autos am Überweg
			list.append(o)
	if _props_t <= 0.0:
		_props_t = 0.5
		_road_props.clear()
		for p: Prop in world.props.values():
			var at := p.global_position
			if _road_props.size() < 12 and at.distance_squared_to(van.global_position) > 12.0 and graph.covers(at):
				_road_props.append(p)
	for p in _road_props:
		if is_instance_valid(p):
			var o := TrafficSim.Obstacle.new(p.global_position, 0.4)
			o.parked = p.data.id == TaxiSync.CONE      # Pylone räumt niemand schneller weg, wenn man hupt
			list.append(o)
	sim.obstacles = list


## Ein Spieler ist mit dem Van in ein Auto gefahren: Es bleibt stehen, hupt und warnt.
func _check_van_hits() -> void:
	var van: Van = world.van
	if _van_vel.length() < 1.5:
		return                             # Vorbeischrammen am stehenden Van zählt nicht
	for c in sim.cars:
		if c.hazard > 1.0 or c.pos.distance_squared_to(van.global_position) > 90.0:
			continue
		if (_van_vel - c.fwd * c.v).length() < 2.0:
			continue
		var xf := pose_of(c).affine_inverse()
		var half := Vector3(c.data.width * 0.5, 0.0, c.length() * 0.5)
		for z in [-2.35, 0.0, 2.35]:
			for x in [-0.95, 0.95]:
				var p := xf * (van.global_transform * Vector3(x, 0.8, z))
				p.z -= (c.data.span.x + c.data.span.y) * 0.5
				if absf(p.x) < half.x + 0.12 and absf(p.z) < half.z + 0.12 and absf(p.y) < 2.5:
					sim.bump(c)


## Lage eines Autos auf dem Host: Mitte zwischen den Achsen, auf der Straße
func pose_of(c: TrafficCar) -> Transform3D:
	var v: TrafficVisual = visuals.get(c.id)
	return v.pose(graph, c.v * (sim.clock - c.clock)) if v else Transform3D(Basis.looking_at(c.fwd), c.pos + c.fwd * c.data.front_z)


func pack() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(sim.cars.size() * TrafficCar.BYTES)
	for i in sim.cars.size():
		sim.cars[i].write(graph, out, i * TrafficCar.BYTES)
	return out


# --- Gast -----------------------------------------------------------------------------

@rpc("authority", "call_remote", "unreliable_ordered")
func _state(data: PackedByteArray) -> void:
	if not enabled:
		return
	var known := {}
	for c in sim.cars:
		known[c.id] = c
	var list: Array[TrafficCar] = []
	for i in data.size() / TrafficCar.BYTES:
		var got := TrafficCar.read(graph, data, i * TrafficCar.BYTES)
		var mine: TrafficCar = known.get(got.id)
		if mine and mine.type == got.type and mine.look_seed == got.look_seed:
			mine.correct(graph, got)
			mine.honks = got.honks
			list.append(mine)
		else:
			got.off_goal = got.off
			got.clock = sim.clock
			list.append(got)
	sim.cars = list


# --- Prüfung (Smoke-Test) -------------------------------------------------------------

## Gast: dem Host sagen, welche Autos hier wo stehen; er vergleicht und antwortet (compared).
func ask_host() -> void:
	var list := []
	for c in sim.cars:
		list.append([c.id, c.type, c.look_seed, c.path(graph, 0.0)])
	_compare.rpc_id(1, list)


@rpc("any_peer", "call_remote", "reliable")
func _compare(list: Array) -> void:
	if not Net.is_host():
		return
	var mine := {}
	for c in sim.cars:
		mine[c.id] = c
	var same := 0
	var worst := 0.0
	for e: Array in list:
		var c: TrafficCar = mine.get(int(e[0]))
		if c and c.type == int(e[1]) and c.look_seed == int(e[2]):
			same += 1
			worst = maxf(worst, (e[3] as Vector3).distance_to(c.path(graph, 0.0)))
	var ok := same > 0 and absi(same - sim.cars.size()) <= 2 and list.size() - same <= 2 and worst < 5.0
	var text := "%d von %d Autos gleich, größte Abweichung %.1f m" % [same, sim.cars.size(), worst]
	_compared.rpc_id(multiplayer.get_remote_sender_id(), ok, text)


@rpc("authority", "call_remote", "reliable")
func _compared(ok: bool, text: String) -> void:
	compared.emit(ok, text)


# --- Bild und Ton (alle) --------------------------------------------------------------

func _process(delta: float) -> void:
	if not enabled:
		return
	_time += delta
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var look_dir := -cam.global_basis.z if cam else Vector3.FORWARD
	var hours: float = world.day_night.clock.hours
	var dark := hours > LIGHTS_FROM or hours < LIGHTS_TO
	var lead := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	var alive := {}
	for c in sim.cars:
		alive[c.id] = true
		var v: TrafficVisual = visuals.get(c.id)
		if v == null or v.car != c:
			if v:
				_drop(c.id)
			v = TrafficVisual.new(c)
			visuals[c.id] = v
			add_child(v)
			if duty.has(c.id):
				v.serve(duty[c.id][0], duty[c.id][1], true)
			world.damage.dress(v)
		v.update(graph, c.v * (sim.clock - c.clock + lead), delta, eye, look_dir, dark or _in_tunnel(c), _time)
		v.react(v.position.distance_to(eye))
	for id: int in visuals.keys():
		if not alive.has(id):
			_drop(id)
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = NEAR_EVERY
		_share_out(eye, dark)
	_shine()
	_sound(delta, eye)


## Postvan beim Ausliefern: Schiebetür und Fahrer, auf jedem Rechner. Gemerkt je Auto-id, damit es
## auch stimmt, wenn das Bild des Autos erst später oder neu entsteht.
func serve(id: int, open: bool, away: bool) -> void:
	if open or away:
		duty[id] = [open, away]
	else:
		duty.erase(id)
	if visuals.has(id):
		(visuals[id] as TrafficVisual).serve(open, away)


func _drop(id: int) -> void:
	(visuals[id] as TrafficVisual).queue_free()
	visuals.erase(id)
	world.damage.forget(id)


func _in_tunnel(c: TrafficCar) -> bool:
	for z in graph.lanes[c.lane].dark:
		if c.s > z.x - 15.0 and c.s < z.y:
			return true
	return false


## Fahrer, Scheinwerfer, Töne und Kollision bekommen nur die nächsten Autos.
func _share_out(eye: Vector3, dark: bool) -> void:
	var near: Array[TrafficVisual] = []
	near.assign(visuals.values())
	var dist := {}
	for v in near:
		dist[v] = v.position.distance_squared_to(eye)
	near.sort_custom(func(a: TrafficVisual, b: TrafficVisual) -> bool: return dist[a] < dist[b])
	var seated := false
	for i in near.size():
		var v := near[i]
		var d := sqrt(dist[v])
		var wants := i < DRIVERS and not v.away and d < (DRIVER_DIST + 6.0 if v.driver else DRIVER_DIST)
		if v.driver and not wants:
			v.remove_driver()
		elif wants and v.driver == null and not seated:
			seated = true                   # höchstens ein neuer Blob je Durchgang
			v.seat_driver()
		v.make_body(_wants_body(v), v.pose(graph, v.car.v * (sim.clock - v.car.clock)))
	for i in LAMPS:
		var v: TrafficVisual = near[i] if i < near.size() else null
		var on: bool = v != null and dist[v] < LAMP_DIST * LAMP_DIST and (dark or _in_tunnel(v.car))
		_lamps[i].visible = on
		_lamps[i].set_meta(&"car", v.car.id if on else 0)
	# Stimmen behalten ihr Auto, solange es noch zu den nächsten gehört
	var heard: Array[int] = []
	for i in mini(VOICES, near.size()):
		if dist[near[i]] < VOICE_DIST * VOICE_DIST:
			heard.append(near[i].car.id)
	for p in _voices:
		var id: int = p.get_meta(&"car", 0)
		if id in heard:
			heard.erase(id)
		else:
			p.set_meta(&"car", 0)
	for p in _voices:
		if p.get_meta(&"car", 0) == 0 and not heard.is_empty() and p.volume_db < -45.0:
			p.set_meta(&"car", heard.pop_front())


func _wants_body(v: TrafficVisual) -> bool:
	var reach := BODY_DIST * (1.2 if v.body else 1.0)
	return v.position.distance_to(world.van.global_position) < reach \
		or (world.local_blob != null and v.position.distance_to(world.local_blob.global_position) < reach)


func _shine() -> void:
	for l in _lamps:
		if not l.visible:
			continue
		var v: TrafficVisual = visuals.get(l.get_meta(&"car"))
		if v == null:
			l.visible = false
			continue
		l.transform = v.transform * Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0.0, 0.8, v.car.data.span.x + 0.3))
		l.light_energy = 2.4


## Vorbeifahren: Rollen und Motor, mit etwas übertriebenem Doppler.
func _sound(delta: float, eye: Vector3) -> void:
	for p in _voices:
		var v: TrafficVisual = visuals.get(p.get_meta(&"car", 0))
		var goal := -60.0
		if v:
			var k := clampf(v.speed / 17.0, 0.0, 1.0)
			goal = lerpf(-24.0, -7.0, sqrt(k))
			p.position = v.position + Vector3.UP * 0.5
			var closing := (eye - p.position).normalized().dot(-v.basis.z) * v.speed
			p.pitch_scale = v.car.data.engine_pitch * lerpf(0.55, 1.15, k) * (1.0 + clampf(closing / 110.0, -0.18, 0.18))
			if not p.playing:
				p.play(randf() * 1.0)
		p.volume_db = move_toward(p.volume_db, goal, delta * 90.0)
		if v == null and p.playing and p.volume_db <= -59.0:
			p.stop()


# --- Kollision ------------------------------------------------------------------------

func _move_bodies() -> void:
	for v: TrafficVisual in visuals.values():
		if v.body:
			v.body.global_transform = v.pose(graph, v.car.v * (sim.clock - v.car.clock))


## Der eigene Blob steht einem fahrenden Auto im Weg: umfallen, mehr passiert nicht.
func _knock_blob() -> void:
	var b: Blob = world.local_blob
	if b == null or b.vehicle or b.is_ragdoll():
		return
	for v: TrafficVisual in visuals.values():
		if v.body == null or v.car.v < KNOCK_SPEED:
			continue
		var data := v.car.data
		var p := v.body.global_transform.affine_inverse() * b.global_position
		if absf(p.x) > data.width * 0.5 + Blob.RADIUS or p.z < data.span.x - Blob.RADIUS - v.car.v * 0.05 \
				or p.z > data.span.x + 1.2 or p.y < -1.2 or p.y > data.height * 0.7:
			continue
		var push := -v.body.global_basis.z * v.car.v * 0.8 + Vector3.UP * (2.6 + v.car.v * 0.12)
		push += v.body.global_basis.x * signf(p.x) * 1.2
		b.flop(push, v.body.global_basis.x * randf_range(-4.0, 4.0) + Vector3.UP * randf_range(-4.0, 4.0))
		Sfx.play("thud", b.global_position, 0.0, 0.8)
		return
