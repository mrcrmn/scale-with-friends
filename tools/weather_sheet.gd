extends Node
## Macht die Bilder für tools/weather_review.gd: stellt Wetter, Uhr und Kamera ein, wartet, bis
## Himmel und Dachkarten stehen, und speichert.

## Kameraplätze: Standort, Blickziel (Weltkoordinaten; Höhe über dem Gelände), „van“: Koordinaten des Vans
const PLACES := {
	"street": [Vector3(7, 1.7, 19), Vector3(-3, 1.2, 8)],
	"road": [Vector3(-14, 1.65, 17.5), Vector3(-60, 1.0, 15.5)],
	"road_low": [Vector3(-14, 0.7, 17.5), Vector3(-24, 0.0, 15.0)],
	"yard": [Vector3(3.2, 1.6, 12.5), Vector3(-2, 0.0, 8.0)],
	"door": [Vector3(0.6, 1.6, 1.0), Vector3(0.2, 1.0, 9.0)],
	"garage": [Vector3(-2.6, 1.6, 3.2), Vector3(2.2, 0.9, -3.5)],
	"sill": [Vector3(1.4, 1.5, 6.8), Vector3(-0.8, 0.0, 3.6)],
	"hall_front": [Vector3(-338, 1.7, 17), Vector3(-346, 2.5, 0)],
	"hall_in": [Vector3(-349, 1.7, -3), Vector3(-344, 1.4, 12)],
	"hall_deep": [Vector3(-338, 1.7, 5), Vector3(-352, 1.2, -4)],
	"town": [Vector3(20, 60, 90), Vector3(-120, 0, -30)],
	"sky": [Vector3(7, 1.7, 19), Vector3(-30, 25, 30)],
	"driver": [Vector3(-0.42, 1.55, -0.45), Vector3(-0.3, 1.35, -3.0), "van"],
	"cabin": [Vector3(0.45, 1.6, 0.3), Vector3(-0.5, 1.2, -2.0), "van"],
	"screen": [Vector3(0.6, 1.7, -3.2), Vector3(0, 1.35, -1.2), "van"],
	"van_side": [Vector3(3.6, 1.6, -2.4), Vector3(0, 0.9, 0), "van"],
}
const SETTLE := 1.6           ## s je Bild
const FLASH := 0.1            ## s zwischen Blitz und Bild

var _out := ""
var _shots: Array[PackedStringArray] = []
var _columns := 0
var _images: Array[Image] = []
var _cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--out":
				_out = a[i + 1]
			"--sheet":
				_columns = int(a[i + 1])
			"--shots":
				for s in a[i + 1].split(","):
					var part := s.split(":")
					for id: String in (_all() if part[0] == "all" else [part[0]]):
						_shots.append(PackedStringArray([id, part[1], part[2]]))
	if _out == "" or _shots.is_empty():
		printerr("--out <ordner> und --shots <lage:stunde:ort,…> fehlen")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


static func _all() -> Array:
	return SimConfig.WEATHER.map(func(p: String) -> String: return p.get_file().get_basename())


func _run() -> void:
	var world := await _open()
	for s in _shots:
		await _shoot(world, s)
	if _columns > 0:
		_montage()
	get_tree().quit()


## Wartet auf die Welt und stellt die eigene Kamera hinein.
func _open() -> Node:
	var world: Node = null
	while world == null or world.get("local_blob") == null:
		await get_tree().process_frame
		world = get_tree().root.find_child("World", true, false)
	await get_tree().create_timer(3.0).timeout
	world.add_child(_cam)
	_cam.fov = 75.0
	world.hud.visible = false
	world.local_blob.visible = false
	return world


func _shoot(world: Node, s: PackedStringArray) -> void:
	var id := s[0].trim_suffix("!")
	var sim := Game.sim
	if PLACES[s[2]].size() > 2 and world.van.seats.driver() == 0:
		world.sync.request_seat(0)
		await get_tree().create_timer(0.5).timeout
	_set_weather(id, float(s[1]))
	_aim(world, s[2])
	await get_tree().create_timer(SETTLE).timeout
	if s[0].ends_with("!"):
		var away := _cam.global_position - _cam.global_basis.z * 500.0
		world.get_node("Weather").strike({"power": 1.0, "at": Vector2(away.x, away.z), "seed": 3}, _cam.global_position)
		await get_tree().create_timer(FLASH).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if _columns > 0:
		_images.append(img)
	else:
		img.save_png(_out.path_join("%s_%s_%s.png" % [s[0].replace("!", "_blitz"), s[2], s[1]]))
	print("WETTERBILD ", ":".join(s), " Regen %.2f nass %.2f" % [float(sim.weather.at(sim.clock.total_hours()).rain), sim.weather.wet])


func _set_weather(id: String, hour: float) -> void:
	Game.sim.clock.hours = hour
	Game.sim.weather.set_hold(StringName(id), Game.sim.clock.total_hours())


func _aim(world: Node, at: String) -> void:
	var place: Array = PLACES[at]
	if place.size() > 2:
		_cam.global_position = world.van.global_transform * (place[0] as Vector3)
		_cam.look_at(world.van.global_transform * (place[1] as Vector3))
	else:
		_cam.global_position = _over_ground(world, place[0])
		_cam.look_at(_over_ground(world, place[1]))
	_cam.make_current()
	_cam.reset_physics_interpolation()


static func _over_ground(world: Node, p: Vector3) -> Vector3:
	return p + Vector3.UP * world.valley.height(p.x, p.z)


## Alle Bilder verkleinert in ein Raster, in der Reihenfolge von --shots.
func _montage() -> void:
	var w := 1920 / _columns
	var h := w * 9 / 16
	var rows := ceili(float(_images.size()) / _columns)
	var sheet := Image.create_empty(w * _columns, h * rows, false, Image.FORMAT_RGB8)
	for i in _images.size():
		var img := _images[i]
		img.convert(Image.FORMAT_RGB8)
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(i % _columns * w, i / _columns * h))
	sheet.save_png(_out.path_join("sheet.png"))
	print("WETTERBILD ", _out.path_join("sheet.png"))
