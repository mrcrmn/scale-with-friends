class_name VanDamage
extends Node3D
## Schäden am Van (Kind des Vans, van.damage). Drei Aufgaben:
## Treffer erkennen (nur auf dem Rechner, der den Van gerade rechnet), das Blech zeigen (auf jedem
## Rechner aus derselben Trefferliste) und Anbauteile lösen: Sie hängen erst lose und fallen dann ab.
## Am Fahren ändert sich nichts. Wer den Stand an alle weitergibt, ist DamageSync.
##
## Andere Systeme melden einen Treffer mit hit(ort, richtung, stärke) in Weltkoordinaten.

## Teile, deren Blech nachgibt. Boden und Armaturenbrett gehen mit, sonst schauen ihre Kanten durch die
## eingedrückte Tür. Fahrwerk, Räder und Sitze bleiben heil.
const BODYWORK: Array[StringName] = [&"Body", &"Hood", &"DoorL", &"DoorR", &"SlideDoor", &"Tailgate", &"Roof", &"Front", &"LightsRear",
	&"BumperFront", &"BumperRear", &"Windscreen", &"GlassDoorL", &"GlassDoorR", &"GlassTailgate", &"WiperL", &"WiperR", &"Floor", &"Dashboard"]
## Anbauteil → Bauteil, in dessen Netz es steckt. Stoßstangen sind schon eigene Bauteile.
const INSIDE := {&"MirrorL": &"DoorL", &"MirrorR": &"DoorR", &"PlateFront": &"BumperFront", &"PlateRear": &"Tailgate"}
## Drehpunkt am Fahrzeug, um den ein loses Teil hängt; x nach der Seite gespiegelt, an der es noch hält
const PIVOT := {&"BumperFront": Vector3(0.80, 0.50, -2.30), &"BumperRear": Vector3(0.80, 0.50, 2.30), &"MirrorL": Vector3(-1.0, 1.22, -1.0),
	&"MirrorR": Vector3(1.0, 1.22, -1.0), &"PlateFront": Vector3(0.22, 0.52, -2.49), &"PlateRear": Vector3(0.22, 0.81, 2.36)}
## So weit hängt es herunter (rad)
const SAG := {&"BumperFront": 0.13, &"BumperRear": 0.13, &"MirrorL": 0.75, &"MirrorR": 0.75, &"PlateFront": 0.62, &"PlateRear": 0.62}
const MIDDLE := Vector3(0, 0.95, 0)
const CONTACTS := 48           ## Kisten im Laderaum melden auch Kontakte
const AGAIN := 2.6             ## m/s: so hart muss es bei schon anliegendem Hindernis erneut krachen
const SCRAPE_SPEED := 3.0      ## m/s entlang des Hindernisses: Schrammen
const SCRAPE := 0.11
const SCRAPE_EVERY := 0.12
const HOOD := 1.1              ## m: Oberkante des Kastens vorn
const BUMPER := 0.7            ## m: hier drückt ein Aufprall vorn und hinten
const WIDE := 0.95             ## m: ab dieser Breite zählt ein Aufprall als zwei Dellen nebeneinander

var van: Van
var state := CarDamage.new(LooseParts.new())
var skin := DentSkin.new()
var _spare := {}               ## Anbauteil → MeshInstance3D, aus dem Träger herausgelöst
var _piece := {}               ## Anbauteil → seine Flächen
var _raw := {}                 ## Bauteil → ausgelesene Flächen (ohne die Anbauteile)
var _whole := {}               ## Bauteil → heiles Netz
var _signs: Array = []         ## [Knoten, Ruhelage, Ursprung des Trägers am Fahrzeug, halbe Größe]
var _dressed := false
var _stage := {}               ## Anbauteil → zuletzt gezeigte LooseParts.Stage
var _job := -1                 ## laufende Netzaufgabe
var _again := false            ## seit ihrem Start kam ein Treffer dazu
var _shaped := {}              ## Bauteil → Treffer, für die sein Netz schon verfeinert ist
# Treffererkennung
var _vel := Vector3.ZERO       ## Bewegung vor dem letzten Physikschritt
var _spin := Vector3.ZERO
var _known := false
var _touched := {}             ## Hindernis → Zeit des letzten Kontakts
var _clock := 0.0
var _scrape_in := 0.0
# Wackeln loser Teile
var _sway := 0.0
var _sway_v := 0.0
var _last_v := Vector3.ZERO


func _init(k: Van) -> void:
	van = k
	name = "Damage"


func _ready() -> void:
	van.max_contacts_reported = CONTACTS
	set_process(false)
	if not Args.is_headless():
		_warm_up()


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


# --- Treffer melden ----------------------------------------------------------------------------

## Etwas trifft den Van: Ort und Richtung in der Welt, Stärke 0–1 (0,1 Kratzer, 0,3 Delle, ab 0,7
## schwerer Schaden). Ob dir ins Blech hinein oder in Fahrtrichtung zeigt, ist egal: Gedrückt wird
## immer nach innen. Wirkt nur dort, wo der Van gerechnet wird, damit ein Treffer bei zwei Spielern
## nicht doppelt zählt; aufrufen darf man es auf jedem Rechner.
func hit(at: Vector3, dir: Vector3, power: float) -> void:
	if not van.simulating:
		return
	var here := van.to_local(at)
	var way := van.global_basis.inverse() * dir
	if way.dot(MIDDLE - here) < 0.0:
		way = -way
	_report(here, way, power, CarDamage.Kind.HIT)


func _report(at: Vector3, dir: Vector3, power: float, kind: CarDamage.Kind) -> void:
	var sync := _sync()
	if sync:
		sync.report(DamageSync.VAN, at, dir, power, kind)
	elif state.take(kind, at, dir, power):
		show_state(true)


func _sync() -> DamageSync:
	var w := van._world()
	return w.get("damage") as DamageSync if w else null


## Kontakte des letzten Physikschritts: Wie hart ein Aufprall war, sagt das Tempo kurz davor.
func _physics_process(dt: float) -> void:
	_clock += dt
	_scrape_in -= dt
	if not van.simulating or van.scripted:
		_known = false
		return
	if _known:
		_read_contacts()
	_vel = van.linear_velocity
	_spin = van.angular_velocity
	_known = true


func _read_contacts() -> void:
	var s := PhysicsServer3D.body_get_direct_state(van.get_rid())
	if s == null or s.get_contact_count() == 0:
		return
	var com := van.global_transform * van.center_of_mass
	var into := van.global_transform.affine_inverse()
	var bumps := {}                    # Hindernis → gesammelter Aufprall
	for i in s.get_contact_count():
		var who := s.get_contact_collider_object(i)
		if who == null or who is Prop or who is Blob:
			continue                   # Ladung und Leute verbeulen nichts
		var p := s.get_contact_local_position(i)
		var n := s.get_contact_local_normal(i)
		var lp := into * p
		var ln := into.basis * n
		if ln.y > 0.6 and lp.y < 0.62:
			continue                   # er setzt auf: Der Unterboden hält das aus
		var move := _vel + _spin.cross(p - com) - _speed_of(who)
		var b: Dictionary = bumps.get_or_add(who.get_instance_id(), {"who": who, "hard": 0.0, "along": 0.0, "at": Vector3.ZERO, "n": Vector3.ZERO, "w": 0.0, "box": AABB(lp, Vector3.ZERO)})
		var hard := -move.dot(n) * _weight_of(who)
		var w := maxf(hard, 0.05)
		b.hard = maxf(b.hard, hard)
		b.along = maxf(b.along, (move - n * move.dot(n)).length())
		b.at += lp * w
		b.n += (ln * 1.0 - into.basis * move.normalized() * 0.3) * w
		b.w += w
		b.box = (b.box as AABB).expand(lp)
	for id: int in bumps:
		_strike(id, bumps[id])


func _strike(id: int, b: Dictionary) -> void:
	var lying := _clock - float(_touched.get(id, -INF)) < 0.15
	_touched[id] = _clock
	if _touched.size() > 40:
		_touched.clear()
	var at: Vector3 = b.at / b.w
	var dir: Vector3 = (b.n as Vector3).normalized()
	if dir.is_zero_approx():
		return
	# Die Stoßstange steht vor dem Kasten für die Physik: Was vorn oder hinten unterhalb der Haube
	# anstößt, trifft sie mit
	if absf(dir.z) > 0.7 and at.y < HOOD:
		at.y = minf(at.y, BUMPER)
	var power := CarDamage.strength(b.hard)
	if power >= CarDamage.LEAST and (not lying or b.hard > AGAIN):
		# Eine Wand über die ganze Breite drückt nicht nur die Mitte ein
		var size: Vector3 = b.box.size
		if maxf(size.x, size.z) > WIDE:
			_report(at, dir, power * 0.85, CarDamage.Kind.WIDE)
		else:
			_report(at, dir, power, CarDamage.Kind.HIT)
		_hurt_other(b.who, at, dir, power, CarDamage.Kind.HIT)
	elif b.along > SCRAPE_SPEED and _scrape_in <= 0.0:
		_scrape_in = SCRAPE_EVERY
		_report(at, dir, SCRAPE, CarDamage.Kind.SCRAPE)
		_hurt_other(b.who, at, dir, SCRAPE, CarDamage.Kind.SCRAPE)


## Das andere Auto bekommt denselben Stoß ab, gemessen an ihm selbst.
func _hurt_other(who: Object, at: Vector3, dir: Vector3, power: float, kind: CarDamage.Kind) -> void:
	var car := _car_of(who)
	var sync := _sync()
	if car == null or sync == null:
		return
	var body := (who as Node3D).global_transform.affine_inverse()
	sync.report(car.car.id, body * van.to_global(at), body.basis * van.global_basis * -dir, power, kind)


static func _car_of(who: Object) -> TrafficVisual:
	return (who as Node).get_parent() as TrafficVisual if who is AnimatableBody3D else null


static func _speed_of(who: Object) -> Vector3:
	var car := _car_of(who)
	if car:
		return -(who as Node3D).global_basis.z * car.pace
	return (who as RigidBody3D).linear_velocity if who is RigidBody3D else Vector3.ZERO


## Anteil des Stoßes, den der Van abbekommt: Leichtes fliegt weg, statt ihn zu verbeulen.
func _weight_of(who: Object) -> float:
	var r := who as RigidBody3D
	return r.mass / (r.mass + van.mass) if r and not r.freeze else 1.0


# --- Anzeigen ----------------------------------------------------------------------------------

## Den Stand aus state zeigen. live: Es ist gerade passiert, abfallende Teile fliegen also weg;
## sonst (Spielstand, spätes Beitreten) fehlen sie einfach.
func show_state(live := false) -> void:
	if van.model == null or (state.is_empty() and not _dressed):
		return
	if state.is_empty():
		_undress()
	else:
		_dress()
		skin.show(state)
		_shape()
	for e: Array in _signs:
		var on := e[2] as Vector3
		var rest: Transform3D = e[1]
		var laid := state.lay(Transform3D(rest.basis, rest.origin + on), e[3])
		(e[0] as Node3D).transform = Transform3D(laid.basis, laid.origin - on)
	for part in LooseParts.NAMES:
		_set_stage(part, state.parts.stage(part), live)
	set_process(_stage.values().has(LooseParts.Stage.LOOSE))


## Beim ersten Treffer: Anbauteile herauslösen und jedem Blech seine Fassung mit Dellen geben.
func _dress() -> void:
	if _dressed:
		return
	_dressed = true
	var m := van.model
	for part in BODYWORK:
		var mi := m.part(part)
		if mi == null or mi.mesh == null:
			continue
		if not _whole.has(part):
			_whole[part] = mi.mesh
			_raw[part] = MeshShaping.read(mi.mesh)
			_take_out(part, mi)
		_cover(mi, _raw[part], origin_of(part))
	for n: StringName in _spare:
		_cover(_spare[n], _piece[n], origin_of(INSIDE[n]))
	if _signs.is_empty():
		for part: StringName in [&"Body", &"SlideDoor"]:
			var sign := m.part(part).get_node_or_null("BrandSign") as Node3D if m.part(part) else null
			if sign:
				_signs.append([sign, sign.transform, origin_of(part), Vector2(0.30, 0.27)])


## Den Scheiben ihr Glas mit Rissen zurückgeben, wenn jemand anders ihr Material kurz ersetzt hat
## (Regentropfen). Ohne Schaden passiert nichts.
func restore_glass() -> void:
	if not _dressed:
		return
	for part in BODYWORK:
		var mi := van.model.part(part)
		if mi and String(part) in ["Windscreen", "GlassDoorL", "GlassDoorR", "GlassTailgate"]:
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, mi.mesh.surface_get_material(i))


## Ursprung eines Bauteils am Fahrzeug (Scheiben hängen an ihrer Tür).
func origin_of(part: StringName) -> Vector3:
	var at := van.model.rest(part).origin
	var up := van.model.part(part).get_parent() as MeshInstance3D
	return at + (van.model.rest(StringName(up.name)).origin if up else Vector3.ZERO)


## Netz bauen und mit dem Material mit Dellen belegen. Es liegt auch am Netz selbst: Wer das Override
## kurz braucht (Regen auf der Scheibe) und wieder leert, bekommt so das verbeulte Glas zurück.
func _cover(mi: MeshInstance3D, parts: Array[Dictionary], at: Vector3) -> void:
	mi.mesh = MeshShaping.build(parts)
	for i in mi.mesh.get_surface_count():
		var slot := mi.mesh.surface_get_material(i).resource_name
		var m := skin.of_slot(ModelLib.material(slot), slot)
		mi.mesh.surface_set_material(i, m)
		mi.set_surface_override_material(i, m)
	mi.set_instance_shader_parameter(&"place", Vector4(at.x, at.y, at.z, 0.0))


## Spiegel und Kennzeichen aus dem Netz ihres Trägers lösen, die Schrift geht mit.
func _take_out(part: StringName, mi: MeshInstance3D) -> void:
	for n: StringName in INSIDE:
		if INSIDE[n] != part:
			continue
		var at := origin_of(part)
		var plate := n in [&"PlateFront", &"PlateRear"]
		var cut := MeshShaping.split(_raw[part], func(center: Vector3, slot: String) -> bool:
			return slot == "swf_plate" if plate else absf(center.x + at.x) > 1.03 and center.y + at.y > 1.1)
		if (cut[1] as Array).is_empty():
			continue
		_raw[part] = cut[0]
		var piece := MeshInstance3D.new()
		piece.name = n
		mi.add_child(piece)
		_spare[n] = piece
		_piece[n] = cut[1]
		if plate:
			for l in mi.find_children("*", "Label3D", false, false):
				l.reparent(piece, false)


func _undress() -> void:
	_dressed = false
	_shaped.clear()
	for part: StringName in _whole:
		var mi := van.model.part(part)
		mi.mesh = MeshShaping.build(_raw[part]) if INSIDE.values().has(part) else _whole[part]
		ModelLib.paint(mi)
	for n: StringName in _spare:
		_spare[n].mesh = MeshShaping.build(_piece[n])
		ModelLib.paint(_spare[n])


## Netze rund um die Treffer verfeinern, im Nebenfaden. Bis dahin (ein paar Zehntel) zeigen die groben
## Netze die Delle schon in Licht und Schatten.
func _shape() -> void:
	if _job >= 0:
		_again = true
		return
	_again = false
	var work := {}
	for part: StringName in _raw:
		var balls := DentSkin.reach(state, origin_of(part))
		var box := (_whole[part] as Mesh).get_aabb()
		var near := PackedVector4Array()
		for b in balls:
			if box.grow(b.w).has_point(Vector3(b.x, b.y, b.z)):
				near.append(b)
		# Nur was sich geändert hat: Beim Entlangschrammen kommen viele Treffer nacheinander
		if not near.is_empty() and _shaped.get(part) != near:
			_shaped[part] = near
			work[part] = [_raw[part], near]
	if not work.is_empty():
		_job = WorkerThreadPool.add_task(_refine.bind(work), false, "Dellen im Van")


func _refine(work: Dictionary) -> void:
	var out := {}
	for part: StringName in work:
		out[part] = MeshShaping.refine(work[part][0], work[part][1])
	_refined.call_deferred(out)


func _refined(out: Dictionary) -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	if not _dressed or not is_inside_tree():
		return
	for part: StringName in out:
		_cover(van.model.part(part), out[part], origin_of(part))
	if _again:
		_shape()


## Wartet, bis die Netze fertig sind (Bilder und Tests).
func settled() -> bool:
	return _job < 0


# --- Lose Teile --------------------------------------------------------------------------------

func _node_of(part: StringName) -> MeshInstance3D:
	return _spare.get(part, van.model.part(part))


func _set_stage(part: StringName, to: LooseParts.Stage, live: bool) -> void:
	var was: LooseParts.Stage = _stage.get(part, LooseParts.Stage.FIXED)
	var mi := _node_of(part)
	if mi == null:
		return
	if to == LooseParts.Stage.OFF and was != to and live and is_inside_tree() and mi.is_visible_in_tree():
		LostPart.drop(self, mi, van.net_state()[2])
		Sfx.play("clack", mi.global_position, -2.0, 0.6)
	_stage[part] = to
	mi.visible = to != LooseParts.Stage.OFF
	_hang(part, 0.0)


## Loses Teil hängt an einer Seite herunter und wackelt, festes sitzt gerade.
func _hang(part: StringName, wobble: float) -> void:
	var loose: bool = _stage.get(part) == LooseParts.Stage.LOOSE
	var pivot: Vector3 = PIVOT[part]
	var turn := 0.0
	if loose:
		if part in [&"MirrorL", &"MirrorR"]:
			turn = -signf(pivot.x) * (float(SAG[part]) + wobble * 1.6)
		else:
			var side := -_heavy_side(pivot.z)      # hält an der Seite, die weniger abbekommen hat
			pivot.x *= side
			turn = side * (float(SAG[part]) + wobble)
	var motion := Transform3D(Basis(Vector3.BACK, turn), pivot) * Transform3D(Basis(), -pivot) if loose else Transform3D()
	if loose and _spare.has(part):
		motion.origin += Vector3(0, 0, 0.012 * signf(pivot.z))
	if _spare.has(part):
		var o := origin_of(INSIDE[part])
		(_spare[part] as MeshInstance3D).transform = Transform3D(motion.basis, motion * o - o)
	else:
		van.model.move(part, motion)


## Auf welcher Seite vorn bzw. hinten mehr eingeschlagen ist: -1 links, 1 rechts.
func _heavy_side(z: float) -> float:
	var sum := 0.01
	for i in state.power.size():
		if state.at[i].z * signf(z) > 1.2:
			sum += state.at[i].x * state.power[i]
	return signf(sum)


func _process(delta: float) -> void:
	var v: Vector3 = van.net_state()[2]
	var jolt := (v - _last_v) / maxf(delta, 0.001)
	_last_v = v
	var fast := minf(v.length() / 14.0, 1.0)
	var push := clampf(jolt.dot(van.global_basis.x) * 0.02 + jolt.y * 0.03, -0.6, 0.6)
	var dt := minf(delta, 0.03)
	_sway_v += ((push + fast * 0.10 * sin(_clock * 23.0) * sin(_clock * 7.1)) * 160.0 - _sway * 160.0 - _sway_v * 5.0) * dt
	_sway = clampf(_sway + _sway_v * dt, -0.25, 0.25)
	for part in LooseParts.NAMES:
		if _stage.get(part) == LooseParts.Stage.LOOSE:
			_hang(part, _sway)


## Die Shader schon beim Laden übersetzen, sonst ruckelt der erste Unfall: ein Splitter je Material,
## unsichtbar im Ladeboden.
func _warm_up() -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.002
	for slot: String in ["paint", "glass"]:
		var mi := MeshInstance3D.new()
		mi.mesh = bit
		mi.material_override = DentSkin.new().of(ModelLib.material(slot))
		mi.position = Vector3(0, VanBody.CARGO_FLOOR - 0.05, 0.6)
		add_child(mi)
