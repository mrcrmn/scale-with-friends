extends Node
## Ablauf zu tools/courier_check.gd: Der Host bestellt, sobald alles eingeschwungen ist, und schreibt mit,
## was der Bote tut. Der Gast schaut zu und meldet, was bei ihm ankommt.

const SETTLE := 10.0             ## einschwingen, bei --measure danach noch CALM s ohne Lieferung messen
const CALM := 12.0
const LIMIT := 420.0
## Gemischte Bestellung: große und kleine Kartons, dazu Kleinteile in einem Paket
const WARES: Array[StringName] = [&"gpu_verdia", &"server_racklord_2u", &"gpu_verdia", &"server_octet_4u", &"akkuschrauber", &"gpu_hodler",
	&"rack_kit", &"cuttermesser", &"gpu_verdia_tri", &"server_margherita_1u"]

var pieces := 8
var shots := ""
var measure := false
var block := false
var trap := -1.0
var van_gone := false
var crowd := 0

var world: Node
var _t := 0.0
var _asked := -1.0
var _before := 0
var _expected := 0
var _last := ""
var _had := false
var _done := -1.0
var _blocked := false
var _trapped := -1.0
var _stood := -1                 ## bei diesem Gang stand der eigene Blob schon im Weg
var _waited := 0.0               ## so lange stand der Bote höchstens vor vollen Plätzen (s)
var _old := []                   ## Gegenstände, die schon vor der Lieferung da waren
var _path := 0.0
var _low: Array[Vector3] = []    ## Deko ohne Kollision in der Nähe (x, z, Radius)
var _graze := INF                ## kleinster Abstand des Boten zu ihrem Rand
var _from := Vector3.INF
var _stats := {}                 ## Abschnitt → FrameStats
var _cost := PackedFloat32Array()        ## Rechenzeit der Zustellung je Physikschritt (ms)
var _slow := {}                  ## Schritt der Tour → längste Rechenzeit (ms)
var _cam: Camera3D
var _snaps := {}
var _quiet := 0.0                ## bis dahin nicht messen: Ein Bild zu speichern kostet selbst Zeit


func _ready() -> void:
	name = "CourierWatch"
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		var v := a[i + 1] if i + 1 < a.size() else ""
		match a[i]:
			"--pieces": pieces = int(v)
			"--shots": shots = v
			"--measure": measure = true
			"--block": block = true
			"--trap": trap = float(v)
			"--van-gone": van_gone = true
			"--crowd": crowd = int(v)


func _process(delta: float) -> void:
	_t += delta
	if world == null:
		world = get_tree().root.find_child("World", true, false)
		return
	if world.local_blob == null:
		return
	if _t > LIMIT:
		_finish(false, "dauert zu lange (%s)" % _last)
		return
	var c: Courier = world.courier.couriers.get(Garage.SITE)
	if Net.is_host() or not Net.is_online():
		_host(delta, c)
	else:
		if _t > SETTLE and _t > _quiet:
			_clock("%s (Gast)" % _phase(c), delta)
		_guest(c)
	if c:
		if _from != Vector3.INF:
			_path += c.global_position.distance_to(_from)
		else:
			_low = world.decor_spots.low_in(Rect2(c.global_position.x - 25, c.global_position.z - 25, 50, 50))
		for s in _low:
			_graze = minf(_graze, Vector2(c.global_position.x - s.x, c.global_position.z - s.y).length() - s.z)
		_from = c.global_position
	_film(c)


## Die Zustellung von hier aus takten, um ihre Rechenzeit zu messen.
func _physics_process(delta: float) -> void:
	if not measure or world == null or world.get("courier") == null:
		return
	var service: CourierService = world.courier
	service.set_physics_process(false)
	var tour: CourierService.Tour = service.tours.get(Garage.SITE)
	if tour == null:
		service._physics_process(delta)
		return
	var step: String = CourierService.Step.find_key(tour.step)
	var t0 := Time.get_ticks_usec()
	service._physics_process(delta)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_cost.append(ms)
	_slow[step] = maxf(_slow.get(step, 0.0), snappedf(ms, 0.1))


func _host(delta: float, c: Courier) -> void:
	var ready := _t > SETTLE + (CALM if measure else 0.0) and (not Net.is_online() or Net.players.size() > 1)
	if _t > SETTLE and _t > _quiet:
		_clock(_phase(c), delta)
	if _asked < 0.0:
		if ready:
			_order()
		return
	var tour: CourierService.Tour = world.courier.tours.get(Garage.SITE)
	var now: String = CourierService.Step.find_key(tour.step) if tour else "FERTIG"
	if now != _last:
		_last = now
		print("COURIER %5.1f s  %-7s Bote %s, noch %d Stücke, %d Gegenstände" % [_t - _asked, now,
			c.global_position.snapped(Vector3.ONE * 0.1) if c else "-", tour.loads.size() if tour else 0, world.props.size() - _before])
	if tour and tour.step == CourierService.Step.BRING:
		_waited = maxf(_waited, tour.stuck)
		if crowd > 0 and tour.walks != _stood and tour.t > 1.5:
			_stood = tour.walks
			world.local_blob.global_position = Vector3(tour.spot.origin.x, 0.1, tour.spot.origin.z)
	if block and not _blocked and tour and tour.step == CourierService.Step.DROP and tour.loads.is_empty():
		_block(tour)
	if trap >= 0.0:
		_trap(tour, c)
	if van_gone and tour and tour.car and tour.step == CourierService.Step.DROP:
		world.traffic.sim.remove(tour.car)
	if tour == null and _t > _asked + 5.0:
		if _done < 0.0:
			_done = _t
		elif _t > _done + (CALM if measure else 2.0):
			var got: int = world.props.size() - _before
			var bad := _misplaced()
			_finish(got == _expected and bad == 0 and world.courier.couriers.is_empty(), "%d von %d Stücken stehen da, %d davon falsch, Fußweg %.0f m, längstes Warten %.1f s" % [got, _expected, bad, _path, _waited])


func _phase(c: Courier) -> String:
	if _done >= 0.0:
		return "nachher"
	if c == null:
		return "vorher" if _asked < 0.0 else "Postvan fährt"
	if not measure:
		return "Bote zu Fuß"
	var shown := c.visible
	c.visible = int(_t) % 2 == 0         # das Bild eben entstand noch mit dem alten Zustand
	return "Bote sichtbar" if shown else "Bote versteckt"


func _guest(c: Courier) -> void:
	if c and not _had:
		_had = true
		_before = world.props.size()
		print("COURIER Gast: Bote steigt aus bei %s" % c.global_position.snapped(Vector3.ONE * 0.1))
	elif _had and c == null:
		if _done < 0.0:
			_done = _t
			print("COURIER Gast: Bote ist wieder eingestiegen bei %s" % _from.snapped(Vector3.ONE * 0.1))
		elif _t > _done + 1.0:
			_finish(world.props.size() > _before, "Gast: %d Stücke sind angekommen, Fußweg %.0f m" % [world.props.size() - _before, _path])


func _order() -> void:
	_asked = _t
	for i in crowd:
		var data := ItemDB.get_item(&"kiste_server")
		world.spawn_prop(world.make_item(data.id), world.free_place(world.parcel_place(Garage.SITE), data.size))
	_old = world.all_props()
	_before = world.props.size()
	var list := []
	for i in pieces:
		var id := WARES[i % WARES.size()]
		if ItemDB.get_item(id) == null:
			push_error("Ware fehlt: %s" % id)
			continue
		var o: Dictionary = Game.sim.orders.place({"id": id, "name": String(id), "hours": 0.0, "kind": &"paket"}, 1, Game.sim.time_h, null)
		list.append(o)
	_expected = Deliveries.loads(list).size()
	print("COURIER %d Stücke bestellt, %d Lasten" % [pieces, _expected])


## Wie viele gelieferte Stücke in etwas anderem, in der Tür oder in der Gasse vor dem Tor stehen
func _misplaced() -> int:
	var inv: Transform3D = world.parcel_place(Garage.SITE).affine_inverse()
	var bad := 0
	for p: Prop in world.all_props():
		if _old.has(p):
			continue
		var area := Deliveries.footprint(inv * p.global_transform, p.data.size).grow(-0.02)
		var hits := CourierSpot.keep_clear(Garage.SITE).filter(func(r: Rect2) -> bool: return r.intersects(area)).size()
		for q: Prop in world.all_props():
			if q != p and Deliveries.footprint(inv * q.global_transform, q.data.size).intersects(area):
				hits += 1
		if hits > 0:
			bad += 1
			print("COURIER falsch: %s bei %s" % [p.data.id, p.global_position.snapped(Vector3.ONE * 0.1)])
	return bad


## Kisten vor die Schiebetür, während der Bote an der Haustür steht.
func _block(tour: CourierService.Tour) -> void:
	_blocked = true
	var pose := Transform3D(Basis.looking_at(tour.car.fwd), tour.car.pos)
	for i in 3:
		var at: Vector3 = pose * (CourierService.DOOR + Vector3(0.1, 0, (i - 1) * 0.9))
		world.spawn_prop(world.make_item(&"karton_gpu"), Transform3D(Basis(), at + Vector3.UP * 0.4))
	_before += 3


## Ring aus Kisten um den Boten, wenn er zurück will. Der Spieler steht daneben und schaut ihm zu.
func _trap(tour: CourierService.Tour, c: Courier) -> void:
	var me: Blob = world.local_blob
	if _trapped < 0.0:
		if tour == null or tour.step != CourierService.Step.DROP or not tour.loads.is_empty():
			return
		_trapped = _t
		for i in 10:
			var at := c.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 10.0) * 1.25
			world.spawn_prop(world.make_item(&"karton_gpu"), Transform3D(Basis(Vector3.UP, TAU * i / 10.0), at + Vector3.UP * 0.4))
		_before += 10
		me.global_position = c.global_position + Vector3(0, 0.1, 7.0)
		me.look_yaw = 0.0
	elif _t > _trapped + trap and me.look_yaw == 0.0:
		me.look_yaw = PI
		print("COURIER %5.1f s  der Spieler schaut weg, Bote %s" % [_t - _asked, c.global_position.snapped(Vector3.ONE * 0.1) if c else "ist weg"])


# --- Messen und Bilder ------------------------------------------------------------------

func _clock(phase: String, delta: float) -> void:
	if not _stats.has(phase):
		_stats[phase] = FrameStats.new()
	_stats[phase].add(delta * 1000.0)


func _film(c: Courier) -> void:
	if shots == "":
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 60.0
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
	if c == null:
		if _done >= 0.0 and not _snaps.has("ende"):
			_snaps.ende = true
			var door: Vector3 = world.parcel_place(Garage.SITE).origin
			_cam.global_position = door + Vector3(4.2, 3.4, 5.6)
			_cam.look_at(door + Vector3(-0.6, 0.2, 0.0))
			_cam.make_current()
			_shoot("%s/ende.png" % shots)
		return
	var key := "%s_%s" % [_last if _last != "" else "gast", "geht" if c.is_walking() else "steht"]
	var e: Dictionary = _snaps.get_or_add(key, {"n": 0, "t": _t})
	var side := c.global_basis.x * 3.4 - c.global_basis.z * 3.2 + Vector3.UP * 2.2
	_cam.global_position = c.global_position + side
	_cam.look_at(c.global_position + Vector3.UP * 0.8)
	_cam.make_current()
	if e.n < 3 and c.visible and _t > e.t + 0.8 + e.n * 1.6:
		e.n += 1
		_shoot("%s/%s_%d.png" % [shots, key.to_lower(), e.n])


func _shoot(path: String) -> void:
	_quiet = _t + 0.5
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


func _finish(ok: bool, text: String) -> void:
	set_process(false)
	for phase: String in _stats:
		print("COURIER PERF %-14s %s" % [phase, _stats[phase].text()])
	if not _cost.is_empty():
		_cost.sort()
		var sum := 0.0
		for v in _cost:
			sum += v
		print("COURIER PERF Zustellung je Schritt: %.2f ms im Mittel, 99 %% unter %.2f ms, längster %.1f ms (%d Schritte)" % [
			sum / _cost.size(), _cost[int(_cost.size() * 0.99)], _cost[-1], _cost.size()])
		print("COURIER PERF längster Schritt je Abschnitt (ms): %s" % _slow)
	print("COURIER %d Büsche und kleine Deko in der Nähe, engster Abstand %.2f m" % [_low.size(), _graze])
	print("COURIER %s: %s" % ["OK" if ok else "FEHLER", text])
	get_tree().quit(0 if ok else 1)
