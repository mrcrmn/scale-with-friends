class_name Datacenter
extends Node3D
## Rechenzentrum neben dem Umspannwerk: begehbare Halle mit 24 Stellplätzen für ganze Rack-Reihen,
## Leitstand, Trafo und Kühlanlage. Es wird nach dem Kauf erst gebaut: Welche Teile stehen, folgt
## allein aus dem Baufortschritt in der Simulation (Tabellen in DatacenterPlan), deshalb sehen Host,
## Gäste, späte Beitreter und geladene Spielstände dasselbe, ohne dass etwas übertragen wird.
## Aussehen: tools/blender/build_datacenter.py. Betrieb (Lüfter, Dampf, Licht) in DatacenterLife,
## Firmenlogo und Schrift in DatacenterSigns.

const SITE := TurnkeyFloor.DATACENTER
const FILE := "datacenter.glb"
const INNER := DatacenterPlan.INNER
const PARCEL_SPOT := DatacenterPlan.PARCEL_SPOT
const BREAKER := Vector3(-3.5, 1.5, 13.94)
const EVERY := 0.25               ## s zwischen zwei Blicken auf den Baufortschritt
const SEEN := 260.0               ## m: weiter weg wird beim Bauen nichts bewegt
const JUMP := 0.1
const DROP := 1.6                 ## m, die ein neues Teil herabschwebt
const BLOB_ROOM := 0.5
## Teile, die an einem anderen hängen: Der Ausleger gehört zum Kran, der Oberwagen zum Bagger
const HANGS_ON := {"SiteJib": "SiteCrane", "SiteDiggerTop": "SiteDigger"}
## Freier Platz für den Van, wenn dort, wo er steht, gebaut wird: auf der Zufahrt vor dem Tor
const VAN_ASIDE := Transform3D(Basis(), Vector3(0.0, 0.4, 38.0))

var racks: Array[Rack] = []       ## hier stehen keine einzelnen Racks
var turnkey := TurnkeyRow.new()
var door: GarageDoor
var breaker: BreakerBox
var laptop: Laptop                ## auf dem Pult im Leitstand, sobald das Haus steht
var strips: Array[Dictionary] = []
var life: DatacenterLife
var signs: DatacenterSigns
var crew: DatacenterCrew
var helmet: MeshInstance3D        ## Vorlage für die Bauhelme der Leute
var parts := {}                   ## Teil → MeshInstance3D
## Baufortschritt, den man gerade sieht; −1 = noch leerer Bauplatz
var progress := -1.0
var stakes: Array[Node3D] = []    ## Pflöcke und Schild des freien Bauplatzes, verschwinden beim ersten Spatenstich

var _world: Node3D
var _model: Node3D
var _inside: Node3D               ## alles, was man nur durch das Tor sieht
var _line: Node3D
var _taps := {}                   ## Stellplatz → Abgang von der Stromschiene
var _tap: MeshInstance3D
var _wait := 0.0
var _known := false               ## der erste Abgleich nach Start, Laden oder Beitritt zeigt den Stand ohne Bewegung
var _room: ReflectionProbe


func _init(world: Node3D = null) -> void:
	name = "Rechenzentrum"
	_world = world
	turnkey.plan = TurnkeyPlan.of(SITE)
	turnkey.world = world


func _ready() -> void:
	position = DatacenterPlan.ORIGIN
	_model = ModelLib.scene(FILE)
	add_child(_model)
	_inside = Node3D.new()
	_inside.name = "Innen"
	add_child(_inside)
	_collect()
	_build_door()
	breaker = BreakerBox.new()
	breaker.site = SITE
	var g := grid()
	breaker.circuits = g.sockets() if g else 2
	breaker.position = BREAKER
	_inside.add_child(breaker)
	_inside.add_child(turnkey)
	laptop = Laptop.new()
	laptop.site = SITE
	laptop.position = DatacenterPlan.LAPTOP
	_inside.add_child(laptop)
	laptop.set_shown(false)
	_line = _build_line()
	life = DatacenterLife.new(self, _inside)
	add_child(life)
	signs = DatacenterSigns.new(self, _inside)
	add_child(signs)
	crew = DatacenterCrew.new(self, _world, _inside)
	add_child(crew)
	refresh()


## Teile aus dem Modell holen, Kollision anhängen und alles erst einmal wegräumen.
func _collect() -> void:
	for part: String in HANGS_ON:
		var mi := _piece(part)
		var to := _piece(HANGS_ON[part])
		mi.reparent(to)
	for part in DatacenterPlan.all_parts():
		var mi := _piece(part)
		if part == "SiteBoard":
			mi.position = DatacenterPlan.BOARD_SPOT
		if part in DatacenterPlan.INDOORS:
			mi.reparent(_inside)
		for b: Array in DatacenterPlan.solids(part):
			Garage.solid(mi, b[1], (b[0] as Vector3) - mi.position)
		if part == "SitePile":
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = mi.mesh.create_trimesh_shape()
			body.add_child(shape)
			mi.add_child(body)
		parts[part] = mi
		_put(mi, false)
	helmet = take("Helmet")
	_tap = take("Tap")


func _piece(part: String) -> MeshInstance3D:
	return _model.find_child(part, true, false) as MeshInstance3D


func _exit_tree() -> void:
	for mi: MeshInstance3D in [_tap, helmet]:
		if is_instance_valid(mi):
			mi.queue_free()


## Ein Netz, das es im Modell einmal gibt und das im Spiel mehrfach steht (Fan, Pole), herausnehmen.
func take(part: String) -> MeshInstance3D:
	var mi := _piece(part)
	mi.owner = null
	mi.get_parent().remove_child(mi)
	return mi


func _build_door() -> void:
	door = GarageDoor.new().setup(DatacenterPlan.DOOR_WIDTH, DatacenterPlan.DOOR_HEIGHT)
	door.site = SITE
	door.open = true              # auf der Baustelle steht es offen, damit niemand eingesperrt wird
	door.position = Vector3(0, 0, INNER.z * 0.5)
	add_child(door)


## Freileitung vom Portal des Umspannwerks über einen Mast zum Gerüst am Trafo.
func _build_line() -> Node3D:
	var pole := take("Pole")
	var foot := DatacenterPlan.POLE
	if _world:
		foot.y = float(_world.valley.height(position.x + foot.x, position.z + foot.z)) - position.y
	var b := SolidBuilder.new()
	b.bumper(foot + Vector3.UP * 3.0, Vector3(0.45, 6.0, 0.45))
	var tops := [Vector3(-1.5, 8.04, 0), Vector3(0, 9.22, 0), Vector3(1.5, 8.04, 0)]
	for i in 3:
		var far: Vector3 = DatacenterPlan.PORTAL + [Vector3(-2.52, 8.42, 0), Vector3(1.62, 10.42, 0), Vector3(2.52, 8.42, 0)][i]
		var top: Vector3 = foot + tops[i]
		_wire(b, far, top, 1.1)
		_wire(b, top, Vector3(-35.6 + (i - 1) * 2.2, 6.15, -8.1), 0.9)
	var line := b.build("Freileitung")
	add_child(line)
	pole.position = foot
	line.add_child(pole)
	return line


static func _wire(b: SolidBuilder, from: Vector3, to: Vector3, sag: float) -> void:
	const N := 14
	var last := from
	for i in N:
		var t := float(i + 1) / N
		var p := from.lerp(to, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		b.rod(last, p, 0.03, Palette.INK, 5)
		last = p


# --- Zustand -------------------------------------------------------------------------------------

func site() -> Dictionary:
	return Game.sim.sites.get_site(SITE) if Game.sim else {}


func grid() -> PowerGrid:
	return Game.sim.sites.grid_of(SITE) if Game.sim and Game.sim.sites.has_site(SITE) else null


func is_open_for_business() -> bool:
	return Game.sim != null and Game.sim.sites.is_rented(SITE)


func is_building() -> bool:
	return Game.sim != null and Game.sim.sites.is_building(SITE)


## Kaufpreis bezahlt? Dann stehen hier Bagger oder Gebäude, sonst nur Pflöcke im Gras.
func started() -> bool:
	return progress >= 0.0


func stands(part: String) -> bool:
	return started() and DatacenterPlan.stands(part, progress)


## Leisten gibt es hier keine: Die Reihen hängen an der Stromschiene.
func strips_global() -> Array:
	return Garage.strips_to_global(self, strips)


func flicker(seconds := 0.9) -> void:
	if life:
		life.flicker(seconds)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		refresh()
	var cam := get_viewport().get_camera_3d()
	_inside.visible = cam != null and DatacenterPlan.sees_inside(to_local(cam.global_position), door.open or not door.visible)


## Baufortschritt der Simulation auf die Teile übertragen.
func refresh() -> void:
	if Game.sim == null:
		return
	var p := -1.0
	if is_open_for_business():
		p = 1.0
	elif is_building():
		# 1,0 gehört dem fertigen Haus: Die letzten Minuten bleibt die Baustelle, bis die Simulation es übergibt
		p = minf(Game.sim.sites.build_progress(SITE, Game.sim.time_h), 0.9999)
	if p != progress:
		# Ein großer Sprung ist kein Baufortschritt, sondern der erste Zustand vom Host: Er steht sofort da
		_apply(p, _known and absf(p - maxf(progress, 0.0)) < JUMP)
	_known = true
	_update_taps()


func _apply(p: float, live: bool) -> void:
	var before := progress
	progress = p
	_show_stakes()
	var fresh: Array[String] = []
	for part: String in parts:
		var on := stands(part)
		var mi: MeshInstance3D = parts[part]
		if on == _is_put(mi):
			continue
		_put(mi, on)
		if on:
			_make_room(part)
			fresh.append(part)
		elif live and _near():
			_vanish(part, mi)
	_put(_line, stands("Trafo"))
	_put(door, stands("Openings"))
	_put(breaker, is_open_for_business())
	laptop.set_shown(is_open_for_business())
	if live and _near():
		for part in fresh:
			_drop_in(part)
	if stands("Roof") and (_room == null or before < 1.0 and p >= 1.0):
		if _room:
			_room.queue_free()
		_room = RoomLight.add(self, INNER + Vector3(0.1, 0.1, 0.1), Vector3(0, INNER.y * 0.5, 0), 0.26)
	elif not stands("Roof") and _room:
		_room.queue_free()
		_room = null
	life.stage_changed()
	signs.stage_changed()


## Sichtbar und anfassbar oder keins von beidem: Ein angehaltener Knoten nimmt seine Körper aus der Physik.
static func _put(n: Node3D, on: bool) -> void:
	n.visible = on
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


static func _is_put(n: Node3D) -> bool:
	return n.process_mode != Node.PROCESS_MODE_DISABLED


func _near() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_to(global_position) < SEEN


## Ein Teil kommt vom Kran: Es schwebt herab, setzt auf und staubt.
func _drop_in(part: String) -> void:
	var mi: MeshInstance3D = parts[part]
	var home := mi.position
	mi.position = home + Vector3.UP * DROP
	var tw := create_tween()
	tw.tween_property(mi, "position", home, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var boxes := DatacenterPlan.solids(part)
	var at: Vector3 = (boxes[0][0] if not boxes.is_empty() else Vector3.ZERO)
	tw.parallel().tween_callback(func() -> void:
		Sfx.play("set_heavy", to_global(at), 4.0, 0.7)
		for b: Array in boxes.slice(0, 6):
			var foot := (b[0] as Vector3) * Vector3(1, 0, 1) + Vector3.UP * 0.3
			Fx.steam(to_global(foot), Fx.DUST, 8)).set_delay(0.3)


## Baustellenkram zieht ab: eine Staubwolke, wo er stand.
func _vanish(part: String, mi: MeshInstance3D) -> void:
	var at := mi.mesh.get_aabb().get_center() if mi.mesh else Vector3.ZERO
	var foot := to_global(mi.position + at * Vector3(1, 0, 1) + Vector3.UP * 0.5)
	Fx.steam(foot, Fx.DUST, 22)
	if part != "SiteGround":
		Sfx.play("whoosh", foot, 0.0, 0.8)


# --- Platz machen ----------------------------------------------------------------------------------

## Wo gebaut wird, steht niemand: Jeder rückt seinen eigenen Blob, wer den Van simuliert, den Van, und
## wer entscheidet, die losen Gegenstände.
func _make_room(part: String) -> void:
	if _world == null:
		return
	var blob: Blob = _world.local_blob
	if is_instance_valid(blob) and blob.vehicle == null:
		var p := to_local(blob.global_position)
		var q := DatacenterPlan.push_out(part, p, BLOB_ROOM)
		if q != p:
			blob.global_position = to_global(q + Vector3.UP * 0.05)
	var van: Van = _world.van
	if is_instance_valid(van) and van.simulating and hits_car(part, global_transform.affine_inverse() * van.global_transform):
		van.place(global_transform * VAN_ASIDE)
	if not Net.is_online() or Net.is_host():
		for prop: Prop in _world.all_props():
			if prop.is_carried():
				continue
			var p := to_local(prop.global_position)
			var q := DatacenterPlan.push_out(part, p, 0.4)
			if q != p:
				prop.global_position = to_global(q + Vector3.UP * 0.1)


# --- Stellplätze ------------------------------------------------------------------------------------

## Wo eine ausgepackte Reihe steht, hängen Kabel und Schläuche von der Schiene herab.
func _update_taps() -> void:
	if not is_open_for_business():
		for t: Node in _taps.values():
			t.queue_free()
		_taps.clear()
		return
	for i: int in turnkey.plan.spots():
		var spot: Dictionary = Game.sim.floor_racks.at(i)
		var want: bool = not spot.is_empty() and StringName(spot.state) != TurnkeyFloor.CRATE
		if want and not _taps.has(i):
			var t := _tap.duplicate() as MeshInstance3D
			t.transform = turnkey.plan.place(i)
			_inside.add_child(t)
			_taps[i] = t
		elif not want and _taps.has(i):
			(_taps[i] as Node).queue_free()
			_taps.erase(i)


# --- Boden --------------------------------------------------------------------------------------------

## Belag auf dem Gelände je nach Baustand, leer außerhalb und auf dem Rasen.
func ground_at(pos: Vector3) -> StringName:
	return DatacenterPlan.ground(pos - DatacenterPlan.ORIGIN, progress)


# --- Von außen gefragt ----------------------------------------------------------------------------------

## Steht der Van dort, wo das Teil entsteht? car im Raum des Gebäudes.
static func hits_car(part: String, car: Transform3D, half := TurnkeyRow.VAN_HALF) -> bool:
	return DatacenterPlan.solids(part).any(func(b: Array) -> bool:
		var size: Vector3 = b[1]
		return (b[0] as Vector3).y - size.y * 0.5 < 2.2 and TurnkeyPlan.overlap(Transform3D(Basis(), b[0]), Vector2(size.x, size.z) * 0.5, car, half))


## Pflöcke, Schnur und Schild des freien Bauplatzes (Landmarks) gehören ab jetzt zum Rechenzentrum.
func claim_plot(nodes: Array) -> void:
	stakes.assign(nodes)
	_show_stakes()


func _show_stakes() -> void:
	for s in stakes:
		if is_instance_valid(s):
			_put(s, not started())


## Wohin die Zielführung zeigt: zum Tor, vor der Eröffnung an die Einfahrt des Grundstücks.
func goal_point() -> Vector3:
	return door.switch_position() + Vector3.UP * 0.25 if is_open_for_business() else to_global(Vector3(0.0, 1.8, DatacenterPlan.LOT.end.y))
