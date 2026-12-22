class_name CarLineup
extends Node3D
## --cars: alle Fahrzeugtypen vor der Garage aufstellen (für Bilder und zum Ansehen), die großen
## hinten. --cars <typ> zeigt acht Lackierungen dieses Typs. --explode und --open all wirken mit,
## --spawn verlegt die Aufstellung (yaw = wohin die Autos schauen; freie Sicht für Bilder: -190,0.1,19,0).

const GAP := 1.0
const TURN := 0.42             ## leicht gedreht, dann sieht man Front und Seite
const VARIANTS := 8
const ROWS := 6.4              ## Abstand der beiden Reihen
const LONG := 5.0              ## ab dieser Länge in die hintere Reihe
const HOME := Vector3(-19.0, 0.0, 18.0)


func _init(which: String, height: Callable) -> void:
	name = "CarLineup"
	position = HOME
	if Args.spawn.x != INF:
		position = Vector3(Args.spawn.x, 0.0, Args.spawn.z)
		rotation.y = deg_to_rad(Args.spawn.w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rows := [[], []]                   # vorn, hinten: Vector2i(Typ, Seed)
	var recent := []
	for i in CarLooks.cars().size():
		var car := CarLooks.car(i)
		for k in VARIANTS if String(car.id) == which else (1 if which == "all" else 0):
			var pick := Vector2i(i, CarLooks.pick_seed(rng, i, recent))
			recent.append(CarLooks.look(pick.x, pick.y).key())
			rows[k % 2 if which != "all" else int(car.length() > LONG)].append(pick)
	var widest := 0.0
	for r in 2:
		widest = maxf(widest, _row(rows[r], -float(r) * (ROWS + Args.explode * 5.0), height))
	if Args.screenshot_path != "":
		_camera(widest)


func _row(row: Array, z: float, height: Callable) -> float:
	var span := -GAP
	for e: Vector2i in row:
		span += _pitch(CarLooks.car(e.x))
	var x := -span * 0.5
	for e: Vector2i in row:
		var w := _pitch(CarLooks.car(e.x))
		var m: Node3D = CarModel.new(CarLooks.car(e.x), CarLooks.look(e.x, e.y)) if Args.damage <= 0.0 else _wreck(e)
		m.position = Vector3(x + w * 0.5 - GAP * 0.5, 0.0, -z)
		var at := position + basis * m.position
		m.position.y = float(height.call(at.x, at.z)) + RoadBuilder.LIFT
		m.rotation.y = TURN
		if m is CarModel:
			m.explosion = Args.explode
			if Args.open == "all":
				for p: StringName in m.hinged():
					m.open_part(p, 1.0)
		add_child(m)
		x += w
	return span


## --damage: das Auto, wie es im Verkehr fährt, mit Unfallschäden.
static func _wreck(e: Vector2i) -> Node3D:
	var v := TrafficVisual.new(TrafficCar.new(e.x, e.y))
	v.place_wheels()
	v.show_damage(DamageSync.demo_car(v.car.data, Args.damage, e.x * 31 + e.y))
	return v


static func _pitch(car: CarData) -> float:
	return car.width * cos(TURN) + car.length() * sin(TURN) * 0.5 + GAP + Args.explode * 3.0


## Fürs Bild eine eigene Kamera: ohne Hände, die ganze Aufstellung im Blick.
func _camera(widest: float) -> void:
	var cam := Camera3D.new()
	cam.fov = 38.0
	var dist := widest * 0.5 / (tan(deg_to_rad(cam.fov * 0.5)) * 16.0 / 9.0) + 3.0
	cam.position = Vector3(-dist * 0.05, dist * 0.27, -dist)
	cam.basis = Basis.looking_at(Vector3(0.0, 0.6 + Args.explode * 1.5, ROWS * 0.4) - cam.position)
	add_child(cam)
	cam.ready.connect(func() -> void: get_tree().create_timer(1.0).timeout.connect(func() -> void:
		cam.make_current()
		var world := get_tree().get_first_node_in_group("world")
		world.street.hide()                # die Straßenbäume stünden davor
		if world.local_blob:
			world.local_blob.hide()
		if world.hud:
			world.hud.hide()))
