class_name FxWatch
extends Node
## Beobachtet die Welt und löst Effekte aus, wo etwas passiert. Alles kommt aus Zuständen, die Host
## und Gast ohnehin gespiegelt haben (Blobs, Van, Racks, Tore, Ereignisse der Simulation): Beide
## sehen und hören dasselbe am selben Ort, ohne einen einzigen zusätzlichen Netzbefehl.

const SETTLE := 1.5             ## s nach dem Start, in denen nichts als „neu“ gilt
const CRASH_JOLT := 2.2         ## m/s Geschwindigkeitssprung in einem Takt, ab dem es kracht
const TRAIL_SPEED := 3.5        ## m/s, ab hier wirbeln die Reifen Staub auf
const TRAIL_STEP := 0.5         ## m zwischen zwei Wölkchen je Rad
const FLOP_SPEED := 1.4        ## m/s, ab hier klatscht ein umgefallener Blob hörbar auf
const SKID_SPEED := 2.6         ## m/s Rutschen quer zur Fahrtrichtung bzw. am Reifen
const REAR := [Vector3(-0.75, 0.05, 1.45), Vector3(0.75, 0.05, 1.45)]

var world: Node
var stage: FxStage
var _t := 0.0
var _blobs := {}      ## Blob → letzter Zustand
var _racks := {}      ## Rack → {devices, on, ever}
var _doors := {}      ## GarageDoor → {amount, moving}
var _trips := {}      ## BreakerBox → Zahl geflogener Sicherungen
var _flying := {}     ## uid → letzte Geschwindigkeit fremd simulierter Gegenstände
var _van_vel := Vector3.ZERO
var _van_pos := Vector3.INF
var _crash_wait := 0.0
var _rolled := 0.0
var _skid: AudioStreamPlayer3D
var _gravel: AudioStreamPlayer3D
var _steam_wait := 0.0
var _slow := 0.0


func _init(game_world: Node, fx_stage: FxStage) -> void:
	world = game_world
	stage = fx_stage
	name = "FxWatch"


func _ready() -> void:
	Game.sim_event.connect(_on_event)
	if world.goals:
		world.goals.step_done.connect(func(_title: String) -> void: Fx.step_done(_feet()))
	for rack: Rack in world.racks:
		_racks[rack] = {"devices": _devices(rack), "on": _powered(rack), "ever": false}
		rack.model.changed.connect(_on_rack_changed.bind(rack))
	for door: GarageDoor in [world.garage.door, world.hall.door, world.datacenter.door]:
		_doors[door] = {"amount": door._amount, "moving": false}
	for b: Node3D in [world.garage, world.hall, world.datacenter]:
		_trips[b.breaker] = 0
	# Motor mit am Weltregler hängen lassen
	var engine := AudioServer.get_bus_index(&"VanEngine")
	if engine > AudioServer.get_bus_index(Sfx.BUS_WORLD):
		AudioServer.set_bus_send(engine, Sfx.BUS_WORLD)


func _physics_process(delta: float) -> void:
	_t += delta
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if is_instance_valid(b) and b.visible:
			_watch_blob(b, delta)
	_watch_van(delta)
	_watch_flying()
	_watch_doors()
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.1
		_watch_power()
	stage.overlay.rush = _rush()


# ---------------------------------------------------------------------------
# Blobs: Schritte, Hüpfer, Landungen, Bauchklatscher
# ---------------------------------------------------------------------------

func _watch_blob(b: Blob, delta: float) -> void:
	var pos := b.global_position
	var s: Dictionary = _blobs.get(b, {})
	if s.is_empty():
		_blobs[b] = {"step": 0, "floor": true, "fall": 0.0, "rag": false, "pos": pos, "peak": 0.0, "wait": 0.0}
		return
	s.wait = maxf(s.wait - delta, 0.0)
	if b.is_ragdoll():
		_watch_ragdoll(b, s, delta)
		return
	if s.rag:
		s.merge({"rag": false, "floor": true, "fall": 0.0}, true)
	if b.vehicle != null or b.visual == null:
		s.floor = true
		s.fall = 0.0
		return
	var on_floor := b.is_on_floor() if b.local else b.visual._air < 0.5
	var flat := Vector2(b.velocity.x, b.velocity.z).length()
	if on_floor and not s.floor:
		if s.fall > 2.5:
			Fx.land(pos, s.fall, world.surface_at(pos, null))
			# Was er trägt, gibt mit nach
			for p: Prop in world.props.values():
				if is_instance_valid(p) and p.holds.has(b.peer_id):
					stage.squash.hit(p.visual, clampf(s.fall * 0.022, 0.05, 0.22), p.data.size)
			if not b.local:
				Sfx.play("land", pos, clampf(s.fall * 1.5 - 18.0, -20.0, 0.0))
		s.fall = 0.0
	elif not on_floor and s.floor and b.velocity.y > 3.0:
		Fx.jump(pos, world.surface_at(pos, null))
		if not b.local:
			Sfx.play("boing", pos, -8.0)
	if not on_floor:
		s.fall = maxf(s.fall, -b.velocity.y)
	s.floor = on_floor
	# Der Fuß ist unten, wenn die Wippbewegung durch null geht
	var beat := floori((b._bob_phase if b.local else b.visual._phase) / PI)
	if beat != s.step:
		s.step = beat
		if on_floor and flat > 1.2:
			Fx.step(pos, world.surface_at(pos, null), clampf((flat - 3.6) / 3.0, 0.0, 1.0), b.local)


func _watch_ragdoll(b: Blob, s: Dictionary, delta: float) -> void:
	var pos := b.ragdoll_body.torso.global_position
	if not s.rag:
		s.merge({"rag": true, "pos": pos, "peak": 0.0}, true)
		return
	# Aufschlag: Der Fall bricht gegenüber seiner Spitze ab. Bei Mitspielern kommt die Lage geglättet
	# übers Netz, das dauert dort ein paar Takte länger.
	var fall: float = (s.pos.y - pos.y) / delta
	var jumped := pos.distance_to(s.pos) > 40.0 * delta
	s.pos = pos
	if jumped:
		return   # versetzt, nicht gefallen
	if s.wait <= 0.0 and s.peak > FLOP_SPEED and fall < s.peak * 0.4:
		Fx.flop(pos, s.peak)
		s.wait = 0.3
		s.peak = 0.0
	s.peak = maxf(s.peak - delta * 1.5, fall)


func _feet() -> Vector3:
	var b: Blob = world.local_blob
	return b.global_position if b and is_instance_valid(b) else Vector3.ZERO


## Tempolinien: beim Rennen dezent, mit Lachgas und bei Vollgas im Van stärker.
func _rush() -> float:
	var b: Blob = world.local_blob
	if b == null or not is_instance_valid(b) or stage.view() == null or b.is_ragdoll():
		return 0.0
	if b.vehicle:
		return smoothstep(17.0, 34.0, absf(b.vehicle.speed)) * 0.6
	var flat := Vector2(b.velocity.x, b.velocity.z).length()
	return smoothstep(5.4, 13.0, flat) * 0.5 + (0.5 if flat > 5.8 else 0.0)


# ---------------------------------------------------------------------------
# Van: Staubfahne, Qualm, Aufprall
# ---------------------------------------------------------------------------

func _watch_van(delta: float) -> void:
	var v: Van = world.van
	if v == null:
		return
	var vel := v.linear_velocity if v.simulating else v._net_vel
	var pos := v.global_position
	_crash_wait = maxf(_crash_wait - delta, 0.0)
	var jolt := vel - _van_vel
	var jumped := pos.distance_to(_van_pos) > 2.5
	if _t > SETTLE and not jumped and _crash_wait <= 0.0 and jolt.length() > CRASH_JOLT:
		_crash_wait = 0.35
		var way := -(v.global_basis.inverse() * jolt).normalized()
		var at := v.global_transform * Vector3(way.x * 1.0, 0.7, way.z * 2.2)
		var b: Blob = world.local_blob
		Fx.crash(at, jolt, b != null and is_instance_valid(b) and b.vehicle == v)
	_van_vel = vel
	_van_pos = pos
	var pace := vel.length()
	var slip := 0.0
	var surface: int = Van.Surface.ASPHALT
	if pace > 1.0 or v.simulating and v.is_burnout():
		surface = world.surface_at(pos, null)
		slip = absf(vel.dot(v.global_basis.x))
		if v.simulating:
			for w in v.wheels:
				if w.grounded:
					slip = maxf(slip, w.slide * 0.7)
	var soft := surface != Van.Surface.ASPHALT
	_rolled += maxf(pace, slip) * delta
	if _rolled >= TRAIL_STEP:
		_rolled = 0.0
		for rear: Vector3 in REAR:
			var at := v.global_transform * rear
			if soft and pace > TRAIL_SPEED:
				Fx.trail(at, vel, surface)
			elif not soft and slip > SKID_SPEED:
				Fx.tire_smoke(at)
	_skid = _loop(_skid, "skid", pos, 0.0 if soft else smoothstep(SKID_SPEED, SKID_SPEED + 5.0, slip), 0.9 + clampf(slip * 0.02, 0.0, 0.3), delta)
	_gravel = _loop(_gravel, "gravel", pos, smoothstep(1.5, 16.0, pace) if soft else 0.0, 0.8 + clampf(pace * 0.02, 0.0, 0.6), delta)


## Schleife weich ein- und ausblenden; ohne Bedarf spielt sie gar nicht.
func _loop(p: AudioStreamPlayer3D, sound: String, pos: Vector3, level: float, pitch: float, delta: float) -> AudioStreamPlayer3D:
	if p == null:
		if level <= 0.01:
			return null
		p = AudioStreamPlayer3D.new()
		p.stream = Sfx.loop(sound)
		p.bus = Sfx.BUS_WORLD
		p.unit_size = 7.0
		p.max_distance = 90.0
		p.volume_db = -60.0
		add_child(p)
	var now := db_to_linear(p.volume_db)
	var goal := move_toward(now, level * 0.6, delta * 4.0)
	if goal <= 0.002:
		if p.playing:
			p.stop()
		p.volume_db = -60.0
		return p
	p.volume_db = linear_to_db(goal)
	p.pitch_scale = pitch
	p.global_position = pos
	if not p.playing:
		p.play()
	return p


# ---------------------------------------------------------------------------
# Gegenstände, die ein anderer Rechner simuliert: Aufschlag aus der Bewegung erkennen
# ---------------------------------------------------------------------------

func _watch_flying() -> void:
	var targets: Dictionary = world.sync._targets
	if targets.is_empty():
		_flying.clear()
		return
	for uid: int in targets:
		var vel: Vector3 = targets[uid].vel
		var before: Vector3 = _flying.get(uid, Vector3.ZERO)
		_flying[uid] = vel
		if before.length_squared() < Prop.IMPACT_SOUND_SPEED * Prop.IMPACT_SOUND_SPEED or vel.length() > before.length() * 0.5:
			continue
		var p: Prop = world.props.get(uid)
		if p and is_instance_valid(p) and not p.is_carried():
			Fx.impact(p, before.length())


# ---------------------------------------------------------------------------
# Tore und Strom
# ---------------------------------------------------------------------------

func _watch_doors() -> void:
	for door: GarageDoor in _doors:
		var s: Dictionary = _doors[door]
		var amount := door._amount
		if amount != s.amount:
			s.moving = absf(amount - s.amount) < 0.2   # ein Sprung ist kein Rollen (Spielstand)
			s.amount = amount
		elif s.moving:
			s.moving = false
			Fx.door_end(door.global_position, door.width, amount > 0.5)


func _watch_power() -> void:
	for box: BreakerBox in _trips:
		var out := box._state.count(false)
		if out < _trips[box] and _t > SETTLE:
			Fx.breaker_reset(box.global_position, -box.global_basis.z)
		_trips[box] = out
	_steam_wait -= 0.1
	var hot := _steam_wait <= 0.0
	if hot:
		_steam_wait = 0.7
	for rack: Rack in _racks:
		var s: Dictionary = _racks[rack]
		var on := _powered(rack)
		var fresh := false
		for uid: int in on:
			fresh = fresh or not (s.on as Dictionary).has(uid)
		if _t > SETTLE:
			if fresh:
				var first: bool = not s.ever and (s.on as Dictionary).is_empty()
				# Erst einrasten hören, dann hochfahren
				get_tree().create_timer(0.35).timeout.connect(func() -> void: Fx.rack_online(rack, first))
				s.ever = true
			elif on.is_empty() and not (s.on as Dictionary).is_empty():
				Sfx.play("power_down", rack.global_position + Vector3.UP, -3.0)
		elif not on.is_empty():
			s.ever = true
		s.on = on
		if hot and not on.is_empty() and _critical(rack):
			Fx.steam(rack.global_position + Vector3.UP * (Rack.HEIGHT + 0.05))


func _powered(rack: Rack) -> Dictionary:
	var on := {}
	if Game.sim:
		for uid: int in rack.model.devices:
			if bool((Game.sim.pool.servers.get(uid, {}) as Dictionary).get("powered", false)):
				on[uid] = true
	return on


func _critical(rack: Rack) -> bool:
	var c := Game.sim.sites.cooling_of(rack.site) if Game.sim else null
	return c != null and c.critical


# ---------------------------------------------------------------------------
# Racks: was ist neu dazugekommen?
# ---------------------------------------------------------------------------

static func _devices(rack: Rack) -> Dictionary:
	var out := {}
	for uid: int in rack.model.devices:
		out[uid] = (rack.model.devices[uid].gpus as Array).size()
	return out


func _on_rack_changed(rack: Rack) -> void:
	var s: Dictionary = _racks[rack]
	var now := _devices(rack)
	if _t > SETTLE:
		for uid: int in now:
			var d: Dictionary = rack.model.devices[uid]
			if not s.devices.has(uid):
				Fx.server_seated(rack, d.unit, d.height)
			elif now[uid] > s.devices[uid]:
				Fx.gpu_seated(rack, d.unit, d.height)
	s.devices = now


# ---------------------------------------------------------------------------
# Ereignisse der Simulation
# ---------------------------------------------------------------------------

func _on_event(e: Dictionary) -> void:
	match StringName(e.get("type", &"")):
		&"breaker_tripped":
			var box: BreakerBox = world.building_of(StringName(e.get("site", &"garage"))).breaker
			Fx.breaker_trip(box.global_position, -box.global_basis.z)
		&"gpu_failed":
			for rack: Rack in _racks:
				for d: Dictionary in rack.model.devices.values():
					for g: Dictionary in d.gpus:
						if int(g.get("uid", 0)) == int(e.get("uid", -1)):
							Fx.steam(rack.to_global(Vector3(0.0, Rack.unit_local_y(d.unit), Rack.DEPTH * 0.5 + 0.05)), Fx.SMOKE, 16)
	var feet: Array[Vector3] = []
	for b: Blob in world.blobs.values():
		if is_instance_valid(b) and b.visible:
			feet.append(b.global_position)
	Fx.milestone(e, feet)
