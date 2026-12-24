extends Node
## Ablauf zu tools/boat_world_check.gd: ein Fall nach dem anderen, jeder druckt eine Zeile.

const CASES := ["steg", "leiter", "strand", "einsteigen", "aussteigen", "kai", "steg_ramme", "strand_boot", "kentern", "ruhend", "verkehr", "ladung", "treibgut", "bruecke"]

var world: Node
var blob: Blob
var bad := 0


func _ready() -> void:
	name = "BoatWatch"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	while world == null or world.get("local_blob") == null or world.get("boats") == null:
		world = get_tree().root.find_child("World", true, false)
		await get_tree().process_frame
	blob = world.local_blob
	await _wait(1.0)
	var only := PackedStringArray()
	var args := OS.get_cmdline_user_args()
	if args.has("--only"):
		only = args[args.find("--only") + 1].split(",")
	for c: String in CASES:
		if not only.is_empty() and not only.has(c):
			continue
		await _clear()
		await call("_" + c)
		_release()
		world.boats.request_seat(-1, -1)
		await _wait(0.2)
	print("BOOTSWELT %s" % ("ok" if bad == 0 else "FEHLER: %d Fälle" % bad))
	get_tree().quit(0 if bad == 0 else 1)


# --- Hilfen -------------------------------------------------------------------------------------

func _wait(s: float) -> void:
	for i in int(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _until(ready: Callable, limit: float) -> bool:
	for i in int(limit * Engine.physics_ticks_per_second):
		if ready.call():
			return true
		await get_tree().physics_frame
	return ready.call()


func _say(what: String, ok: bool, text: String) -> void:
	print("BOOTSWELT %-12s %s  %s" % [what, "ok    " if ok else "FEHLER", text])
	bad += int(not ok)


func _press(action: StringName, on := true, power := 1.0) -> void:
	if on:
		Input.action_press(action, power)
	else:
		Input.action_release(action)


func _release() -> void:
	for a: StringName in [&"move_forward", &"jump", &"sprint", &"car_throttle", &"car_brake", &"car_left", &"car_right"]:
		Input.action_release(a)


func _put(at: Vector3, to: Vector3) -> void:
	blob.global_position = at
	blob.velocity = Vector3.ZERO
	blob.motor.velocity = Vector3.ZERO
	blob.look_yaw = atan2(-(to.x - at.x), -(to.z - at.z))
	blob.reset_physics_interpolation()


## Boot dieser Art: aufs Wasser stellen, Bug zum Ziel, Blob ans Steuer.
func _boat(id: StringName, at: Vector2, to: Vector2, sit := true) -> Boat:
	for b: Boat in world.boats.boats:
		if b.tune.id != id:
			continue
		b.wake_up()
		var d := to - at
		b.place(Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(at.x, ValleyLayout.WATER_LEVEL + 0.06, at.y)))
		if sit:
			world.boats.request_seat(b.index, 0)
			await _wait(0.3)
		return b
	return null


## Alle Boote an ihre Plätze, damit kein Fall dem nächsten im Weg liegt.
func _clear() -> void:
	for i in world.boats.boats.size():
		world.boats.boats[i].rest(world.boats.berths[i].xf)
	await _wait(0.1)


## Verlauf eines Aufpralls, mit --trace hinter --only.
var _tr := 0
func _trace(b: Boat) -> void:
	if not OS.get_cmdline_user_args().has("--trace"):
		return
	_tr += 1
	if b.get_contact_count() > 0 and _tr % 6 == 0 or _tr % 60 == 0:
		print("  %5.2f  %s  oben %.2f  Bug %.2f  v %s  w %s  Berührung %s Schub %.0f biss %.2f" % [_tr / 120.0, b.global_position.snapped(Vector3.ONE * 0.1), b.global_basis.y.y, -b.global_basis.z.y, b.linear_velocity.snapped(Vector3.ONE * 0.1), b.angular_velocity.snapped(Vector3.ONE * 0.1), b.get_colliding_bodies().map(func(n: Node) -> String: return n.name), b.drive.push, b.drive.bite])


func _flat(b: Node3D) -> Vector2:
	return Vector2(b.global_position.x, b.global_position.z)


## Schwimmt nach vorn und drückt Springen, bis er oben steht.
func _climb(what: String, from: Vector3, to: Vector3, over: float) -> void:
	_put(from, to)
	var swam := await _until(func() -> bool: return blob.swim.swims, 3.0)
	await _wait(1.0)
	var float_y := blob.global_position.y
	_press(&"move_forward")
	var hint := [""]
	var up := await _until(func() -> bool:
		if blob.prompt.contains("Climb") or blob.prompt.contains("Space"):
			hint[0] = blob.prompt
			_press(&"jump")
		return blob.is_on_floor() and blob.global_position.y > over and not blob.swim.swims, 15.0)
	_release()
	_say(what, swam and up, "schwimmt %s (Füße %.2f), Hinweis „%s“, danach auf %.2f bei %s" % [swam, float_y, hint[0], blob.global_position.y, blob.global_position.snapped(Vector3.ONE * 0.1)])


# --- Schwimmen ----------------------------------------------------------------------------------

func _steg() -> void:
	await _climb("steg", Vector3(628, -1.6, 614.6), Vector3(628, 0, 619), HarborPlan.DECK - 0.1)


func _leiter() -> void:
	await _climb("leiter", Vector3(586, -1.6, 628.5), Vector3(586, 0, 634), HarborPlan.QUAY - 0.25)


func _strand() -> void:
	_put(Vector3(352, -1.6, 392), Vector3(330, 0, 396))
	await _wait(1.0)
	_press(&"move_forward")
	_press(&"sprint")
	var ok := await _until(func() -> bool: return blob.is_on_floor() and blob.global_position.y > ValleyLayout.WATER_LEVEL + 0.1, 25.0)
	_say("strand", ok, "steht auf %.2f bei %s" % [blob.global_position.y, blob.global_position.snapped(Vector3.ONE * 0.1)])


func _einsteigen() -> void:
	var b := await _boat(&"dinghy", Vector2(560, 440), Vector2(560, 400), false)
	await _wait(1.0)
	_put(b.global_position + Vector3(2.4, -0.6, 0.4), b.global_position)
	await _wait(1.0)
	_press(&"move_forward")
	var seen := {}
	var ok := await _until(func() -> bool:
		seen[blob.prompt] = true
		if not blob.swim.way_out(Vector3.ZERO).is_empty():
			_press(&"jump")
		return blob.aboard.active(), 6.0)
	_say("einsteigen", ok, "sitzt %s, Hinweise %s, Schwimmer %s Boot %s" % [blob.aboard.active(), seen.keys(), blob.global_position.snapped(Vector3.ONE * 0.1), b.global_position.snapped(Vector3.ONE * 0.1)])


func _aussteigen() -> void:
	var b := await _boat(&"dinghy", Vector2(560, 440), Vector2(560, 400))
	_press(&"car_throttle")
	await _wait(5.0)
	var pace := b.km_h()
	world.boats.request_seat(-1, -1)
	await _wait(0.4)
	var fell := blob.is_ragdoll()
	_release()
	var swims := await _until(func() -> bool: return blob.swim.swims and not blob.is_ragdoll(), 12.0)
	var stops := await _until(func() -> bool: return b.resting, 40.0)
	_say("aussteigen", fell and swims and stops, "bei %.0f km/h über Bord (Ragdoll %s), schwimmt danach %s auf %.2f, Boot ruht %s" % [pace, fell, swims, blob.global_position.y, stops])


# --- Zusammenstöße ------------------------------------------------------------------------------

## Volle Fahrt aufs Hindernis: bleibt draußen, bleibt aufrecht, kommt rückwärts wieder weg.
func _ram(what: String, id: StringName, from: Vector2, to: Vector2, inside: Callable) -> void:
	var b := await _boat(id, from, to)
	_press(&"car_throttle")
	var top := [0.0, 1.0, false]
	await _until(func() -> bool:
		top[0] = maxf(top[0], b.km_h())
		top[1] = minf(top[1], b.global_basis.y.y)
		top[2] = top[2] or inside.call(_flat(b))
		_trace(b)
		return false, 9.0)
	_release()
	var held := _flat(b)
	_press(&"car_brake")
	await _wait(6.0)
	_release()
	var away := _flat(b).distance_to(held)
	_say(what, not top[2] and top[1] > 0.3 and away > 3.0, "%s mit %.0f km/h, kleinste Aufrichtung %.2f, rückwärts %.1f m weg, steht bei %s" % [id, top[0], top[1], away, held.snapped(Vector2.ONE * 0.1)])


func _kai() -> void:
	for id: StringName in [&"dinghy", &"workboat"]:
		await _clear()
		await _ram("kai", id, Vector2(538, 590), Vector2(538, 634), func(p: Vector2) -> bool: return p.y > 634.0)


## Mit 40 km/h springt das leichte Boot auch einmal über den niedrigen Steg; liegen bleiben darf es darauf nicht.
func _steg_ramme() -> void:
	await _ram("steg_ramme", &"dinghy", Vector2(600, 614), Vector2(634, 614.5), func(_p: Vector2) -> bool: return false)


func _strand_boot() -> void:
	for id: StringName in [&"dinghy", &"workboat"]:
		await _clear()
		var b := await _boat(id, Vector2(400, 395), Vector2(330, 402))
		_press(&"car_throttle")
		var stuck := await _until(func() -> bool: return b.trouble.stuck, 25.0)
		var at := _flat(b)
		var y := b.global_position.y
		_release()
		world.boats.request_rescue(b)
		await _wait(3.0)
		var fine: bool = not b.high_and_dry() and not b.trouble.stuck and b.global_basis.y.y > 0.9
		_say("strand_boot", stuck and fine, "%s festgefahren %s bei %s (Höhe %.2f), flott bei %s, Wasser %.1f m" % [id, stuck, at.snapped(Vector2.ONE * 0.1), y, _flat(b).snapped(Vector2.ONE * 0.1), b.depth])


func _kentern() -> void:
	for id: StringName in [&"dinghy", &"workboat", &"pedalo"]:
		await _clear()
		var b := await _boat(id, Vector2(560, 440), Vector2(560, 400), false)
		b.place(b.global_transform * Transform3D(Basis(Vector3.BACK, 2.7), Vector3(0, 0.6, 0)))
		var over := await _until(func() -> bool: return b.trouble.over, 5.0)
		var y := b.global_position.y
		world.boats.request_rescue(b)
		await _wait(4.0)
		_say("kentern", (over or b.global_basis.y.y > 0.9) and b.global_basis.y.y > 0.95 and absf(b.global_position.y - ValleyLayout.WATER_LEVEL) < 0.5,
			"%s kieloben %s (Höhe %.2f), nach dem Aufrichten %.2f auf %.2f" % [id, over, y, b.global_basis.y.y, b.global_position.y])


func _ruhend() -> void:
	var still := await _boat(&"workboat", Vector2(560, 400), Vector2(560, 380), false)
	var calm := await _until(func() -> bool: return still.resting, 30.0)
	var at := _flat(still)
	var b := await _boat(&"dinghy", Vector2(560, 419), Vector2(560, 400))
	_press(&"car_throttle")
	var upright := [1.0]
	await _until(func() -> bool:
		upright[0] = minf(upright[0], minf(b.global_basis.y.y, still.global_basis.y.y))
		_trace(b)
		return false, 7.0)
	var moved := _flat(still).distance_to(at)
	_say("ruhend", calm and moved > 0.2 and moved < 5.0 and upright[0] > 0.2, "ruhte %s, geschoben %.1f m, kleinste Aufrichtung %.2f, %s neben %s" % [calm, moved, upright[0], _flat(b).snapped(Vector2.ONE * 0.1), at.snapped(Vector2.ONE * 0.1)])


## Quer vor dem Ausflugsboot liegen bleiben: Es darf nicht hindurchfahren.
func _verkehr() -> void:
	var tour: CraftView = null
	for v: CraftView in world.boats.traffic.views:
		if v.data.id == &"tour":
			tour = v
	if tour == null or not tour.visible:
		_say("verkehr", Game.sim.clock.hour() < 8.0 if Game.sim.get("clock") else false, "das Ausflugsboot ist gerade nicht unterwegs")
		return
	var ahead := tour.global_position - tour.global_basis.z * 26.0
	var side := tour.global_basis.x * 8.0
	var b := await _boat(&"workboat", Vector2(ahead.x, ahead.z), Vector2(ahead.x + side.x, ahead.z + side.z))
	var start := _flat(tour)
	var gap := [INF]
	await _until(func() -> bool:
		var p := tour.global_transform.affine_inverse() * b.global_position
		gap[0] = minf(gap[0], Vector2(maxf(absf(p.x) - 1.6, 0.0), maxf(absf(p.z) - 5.4, 0.0)).length())
		return false, 30.0)
	_say("verkehr", gap[0] > 1.5 and _flat(tour).distance_to(start) > 30.0, "Abstand zum Rumpf mindestens %.1f m, die Tour kam %.0f m weit" % [gap[0], _flat(tour).distance_to(start)])


func _bruecke() -> void:
	var worst := INF
	var hits := 0
	var b := await _boat(&"dinghy", Vector2(296, 347), Vector2(340, 352))
	var bot := BoatBot.new([Vector2(320, 347), Vector2(345, 353), Vector2(380, 360)] as Array[Vector2], 0.8, false)
	for i in 120 * 25:
		if bot.done():
			break
		b.auto_input = bot.drive(b.global_transform, b.linear_velocity)
		worst = minf(worst, b.global_basis.y.y)
		hits += int(b.get_contact_count() > 0)
		await get_tree().physics_frame
	b.auto_input = {}
	_say("bruecke", bot.done() and hits < 30, "unter der Brücke durch %s, %d Schritte mit Berührung, kleinste Aufrichtung %.2f" % [bot.done(), hits, worst])


# --- Ladung -------------------------------------------------------------------------------------

func _ladung() -> void:
	var b := await _boat(&"workboat", Vector2(560, 440), Vector2(560, 400), false)
	await _wait(1.5)
	var item: ItemInstance = world.make_item(&"server_racklord_2u")
	world.spawn_prop(item, b.global_transform * Transform3D(Basis(), Vector3(0.1, 0.8, 2.0)))
	var tied := await _until(func() -> bool: return world.boats.stowed.has(item.uid), 8.0)
	world.boats.request_seat(b.index, 0)
	await _wait(0.2)
	var at: Transform3D = world.boats.stowed[item.uid][1] if tied else Transform3D()
	_press(&"car_throttle")
	await _wait(6.0)
	_press(&"car_left")
	await _wait(6.0)
	_release()
	var kept: bool = world.boats.stowed.has(item.uid) and (b.deck().affine_inverse() * world.prop(item.uid).global_position).distance_to(at.origin) < 0.15
	# Kentern löst sie, dann schwimmt sie
	world.boats.request_seat(-1, -1)
	await _wait(0.2)
	b.place(Transform3D(Basis(Vector3.BACK, 2.9), Vector3(560, -0.4, 440)))
	await _wait(5.0)
	var p: Prop = world.prop(item.uid)
	var y := p.global_position.y
	b.place(b.upright())
	_say("ladung", tied and kept and not world.boats.stowed.has(item.uid) and y > ValleyLayout.WATER_LEVEL - 0.8,
		"festgezurrt %s, in der Kurve am Platz %s, nach dem Kentern lose %s auf %.2f" % [tied, kept, not world.boats.stowed.has(item.uid), y])


func _treibgut() -> void:
	_put(Vector3(6, 1.0, 16), Vector3.ZERO)
	var item: ItemInstance = world.make_item(&"server_racklord_2u")
	world.spawn_prop(item, Transform3D(Basis(), Vector3(530, 1.0, 460)))
	await _wait(8.0)
	var p: Prop = world.prop(item.uid)
	var y := p.global_position.y
	var home := await _until(func() -> bool: return p.global_position.distance_to(HarborPlan.lost_spot().origin) < 6.0, 60.0)
	await _wait(1.0)
	_say("treibgut", y > ValleyLayout.WATER_LEVEL - 0.6 and home, "schwimmt auf %.2f, nach einer Weile an der Fundkiste %s (%s)" % [y, home, p.global_position.snapped(Vector3.ONE * 0.1)])
