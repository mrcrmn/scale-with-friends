class_name Rack
extends StaticBody3D
## 42-HE-Rack in der Welt. Die Belegung steckt im RackModel (ohne 3D testbar);
## dieser Node zeigt sie nur an und nimmt Einbauwünsche entgegen.
## Die Vorderseite zeigt nach +Z (lokal). Eingebaute Server sind reine Optik, keine Props.

signal install_requested(blob: Node, kind: StringName, target: int)
## E mit dem Rack-Bausatz in den Händen am leeren Platz: aufbauen
signal build_requested(blob: Node)
## E mit leeren Händen auf einen eingebauten Server: ausbauen (zum Umziehen)
signal uninstall_requested(blob: Node, server_uid: int)

const WIDTH := 0.62
const DEPTH := 1.0
const BASE := 0.09                       ## Sockel bis HE 1
const OPENING := 0.486                   ## lichte Weite zwischen den Schienen (19 Zoll)
const HEIGHT := BASE + RackModel.UNITS * RackModel.UNIT_HEIGHT + 0.07
const WORK_HEIGHT := 1.0                 ## bevorzugte Einbauhöhe über dem Boden (Brusthöhe)

var rack_id := 1
## Standort und Stromkreis, an dem das Rack hängt (vor add_child setzen)
var site := &"garage"
var circuit := 0
var model := RackModel.new()
var _devices: Node3D
var _ghost: MeshInstance3D
var _ghost_target := -1
## GPU-Leuchten: {"mesh", "server"}; blinken mit der Auslastung
var _gpu_leds: Array[Dictionary] = []
var _hum: AudioStreamPlayer3D
var _status_t := 0.0
var _blink := 0.0
## Steht das Rack schon? Die Garage beginnt mit einem leeren, abgeklebten Platz.
var built := true
var _frame: Node3D
var _col: CollisionShape3D
var _spot: Area3D


func _ready() -> void:
	add_to_group("racks")
	collision_layer = 1
	collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH, HEIGHT, DEPTH)
	col.shape = shape
	col.position.y = HEIGHT * 0.5
	add_child(col)
	_col = col
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	_build_frame()
	_devices = Node3D.new()
	_devices.name = "Geraete"
	add_child(_devices)
	_ghost = MeshInstance3D.new()
	_ghost.material_override = Palette.flat(Color(Palette.LED_GREEN, 0.35))
	_ghost.visible = false
	add_child(_ghost)
	_build_spot()
	model.changed.connect(_rebuild_devices)
	set_built(built)


## Leerer Platz: gelbes Klebeband auf dem Boden und ein Feld, auf das der Blick trifft.
func _build_spot() -> void:
	_spot = Area3D.new()
	_spot.name = "Spot"
	_spot.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH + 0.2, HEIGHT, DEPTH + 0.2)
	col.shape = shape
	col.position.y = HEIGHT * 0.5
	_spot.add_child(col)
	var tape := Vector3(WIDTH + 0.16, 0.02, DEPTH + 0.16)
	for s: float in [-1.0, 1.0]:
		_spot.add_child(Shapes.at(Shapes.box(Vector3(tape.x, tape.y, 0.08), Palette.TAPE, 0.0, 0.3), Vector3(0, 0.01, s * tape.z * 0.5)))
		_spot.add_child(Shapes.at(Shapes.box(Vector3(0.08, tape.y, tape.z), Palette.TAPE, 0.0, 0.3), Vector3(s * tape.x * 0.5, 0.01, 0)))
	var word := Shapes.label(tr("RACK"), 96, Palette.TAPE)
	word.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	word.rotation = Vector3(-PI * 0.5, 0, 0)
	word.position = Vector3(0, 0.03, 0.05)
	_spot.add_child(word)
	add_child(_spot)


## Rack aufgebaut oder (noch) nicht da. animate: wächst sichtbar aus dem Boden.
func set_built(on: bool, animate := false) -> void:
	built = on
	if _frame == null:
		return
	_frame.visible = on
	_devices.visible = on
	_col.disabled = not on
	_spot.visible = not on
	_spot.collision_layer = 0 if on else 1
	if on and animate and is_inside_tree():
		_frame.scale = Vector3(1, 0.05, 1)
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_frame, "scale", Vector3.ONE, 0.7)
		Sfx.play("clack", global_position + Vector3.UP, 0.0, 0.8)
		tw.tween_callback(func() -> void: Sfx.play("clack", global_position + Vector3.UP * 1.6, -2.0, 1.1))
	else:
		_frame.scale = Vector3.ONE


func _carried_kit(blob: Node) -> bool:
	var c: Variant = blob.get("carried")
	if not is_instance_valid(c):
		return false
	var p := c as Prop
	return p != null and p.data is RackKitData


func _build_prompt(blob: Node) -> String:
	if not _carried_kit(blob):
		return tr("The rack goes here. Order one on the laptop.")
	if not (blob.get("inventory") as Inventory).has_tool(&"screwdriver"):
		return tr("You need the cordless drill to build it")
	return tr("E: Build the rack")


func _build_frame() -> void:
	var h := HEIGHT
	var post := Vector3(0.05, h, 0.05)
	var hx := WIDTH * 0.5 - 0.025
	var hz := DEPTH * 0.5 - 0.025
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_frame.add_child(Shapes.at(Shapes.box(post, Palette.RACK, 0.02), Vector3(sx * hx, h * 0.5, sz * hz)))
		# Seitenwand, leicht zurückgesetzt, damit die Pfosten weich hervorstehen
		_frame.add_child(Shapes.at(Shapes.box(Vector3(0.02, h - 0.1, DEPTH - 0.08), Palette.RACK, 0.008), Vector3(sx * (WIDTH * 0.5 - 0.02), h * 0.5, 0)))
		# Schiene vorn mit HE-Raster
		var rail_x := sx * (OPENING * 0.5 + 0.012)
		_frame.add_child(Shapes.at(Shapes.box(Vector3(0.022, h - BASE - 0.05, 0.02), Palette.RACK_RAIL, 0.006), Vector3(rail_x, BASE + (h - BASE - 0.05) * 0.5, DEPTH * 0.5 - 0.06)))
		for u in range(1, RackModel.UNITS + 1, 1):
			var y := BASE + RackModel.unit_y(u)
			var big := (u - 1) % 5 == 0
			_frame.add_child(Shapes.at(Shapes.box(Vector3(0.008 if big else 0.005, 0.004, 0.004), Palette.WHITE, 0.0), Vector3(rail_x - sx * 0.016, y, DEPTH * 0.5 - 0.048)))
	# Sockel, Deckel, Rückwand
	_frame.add_child(Shapes.at(Shapes.box(Vector3(WIDTH, BASE, DEPTH), Palette.RACK, 0.03), Vector3(0, BASE * 0.5, 0)))
	_frame.add_child(Shapes.at(Shapes.box(Vector3(WIDTH, 0.06, DEPTH), Palette.RACK, 0.03), Vector3(0, h - 0.03, 0)))
	_frame.add_child(Shapes.at(Shapes.box(Vector3(WIDTH - 0.06, h - 0.1, 0.02), Palette.RACK.darkened(0.25), 0.008), Vector3(0, h * 0.5, -DEPTH * 0.5 + 0.03)))
	# Kleine Füße und ein Typenschild
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_frame.add_child(Shapes.at(Shapes.cylinder(0.025, 0.02, Palette.INK), Vector3(sx * 0.24, 0.0, sz * 0.4)))
	var tag := Shapes.label("RACK %d" % rack_id, 40, Palette.WHITE)
	tag.outline_modulate = Palette.RACK
	tag.position = Vector3(0, h - 0.03, DEPTH * 0.5 + 0.005)
	_frame.add_child(tag)
	# Status-LED oben: grün, sobald etwas eingebaut ist
	var led := Shapes.sphere(0.012, Palette.LED_YELLOW, 2.0)
	led.name = "StatusLed"
	led.position = Vector3(WIDTH * 0.5 - 0.06, h - 0.03, DEPTH * 0.5 + 0.005)
	_frame.add_child(led)


## Höhe der Unterkante einer HE in lokalen Koordinaten
static func unit_local_y(unit: int) -> float:
	return BASE + RackModel.unit_y(unit)


## HE, die zu einer Weltposition passt (z. B. Treffpunkt des Fadenkreuzes)
func unit_at(world_pos: Vector3) -> int:
	return RackModel.unit_at_height(to_local(world_pos).y - BASE)


## Wohin ein Server dieser Höhe käme: nahe der Blickhöhe, sonst nahe Brusthöhe.
func target_unit(height_units: int, aim_world := Vector3.INF) -> int:
	var preferred := RackModel.unit_at_height(WORK_HEIGHT - BASE)
	if aim_world != Vector3.INF:
		preferred = clampi(unit_at(aim_world) - height_units / 2, 1, RackModel.UNITS)
	return model.first_free(height_units, preferred)


func _carried_server(blob: Node) -> HardwareData:
	var c: Variant = blob.get("carried")
	if not is_instance_valid(c):
		return null
	var p := c as Prop
	if p and p.data is HardwareData and (p.data as HardwareData).hardware_kind == &"server":
		return p.data
	return null


func _selected_gpu(blob: Node) -> ItemInstance:
	var it: ItemInstance = blob.inventory.selected_item()
	if it and it.data is HardwareData and (it.data as HardwareData).hardware_kind == &"gpu":
		return it
	return null


## Racks in ungemieteten Standorten nehmen nichts an.
func available() -> bool:
	return built and (Game.sim == null or not Game.sim.sites.has_site(site) or Game.sim.sites.is_rented(site))


func interaction_prompt(blob: Node) -> String:
	if not built:
		return _build_prompt(blob)
	if not available():
		return tr("Not rented yet")
	var aim: Vector3 = blob.get("focus_point") if blob.get("focus_point") != null else Vector3.INF
	var hw := _carried_server(blob)
	if hw:
		var unit := target_unit(hw.height_units, aim)
		if unit < 0:
			return tr("Rack full")
		return tr("E: Install server (U%d–%d)") % [unit, unit + hw.height_units - 1]
	var server_uid := model.device_at(unit_at(aim)) if aim != Vector3.INF else 0
	if _selected_gpu(blob):
		if server_uid == 0:
			return tr("Aim at an installed server")
		var free := model.free_gpu_slots(server_uid)
		if free <= 0:
			return tr("No free GPU slots")
		return tr("E: Insert GPU (%d free)") % free
	if server_uid != 0:
		var d: Dictionary = model.devices[server_uid]
		var info := tr("%s · quality %d %% · GPUs %d/%d") % [_hw_name(d.hw), roundi(d.quality * 100.0), d.gpus.size(), d.gpu_slots]
		if _hands_free(blob):
			return tr("E: Remove %s") % info
		return info
	return tr("Rack: %d of %d U used") % [model.used_units(), RackModel.UNITS]


func interact(blob: Node) -> void:
	if not built:
		if _carried_kit(blob) and (blob.get("inventory") as Inventory).has_tool(&"screwdriver"):
			build_requested.emit(blob)
		return
	if not available():
		return
	var aim: Vector3 = blob.get("focus_point") if blob.get("focus_point") != null else Vector3.INF
	var hw := _carried_server(blob)
	if hw:
		var unit := target_unit(hw.height_units, aim)
		if unit > 0:
			install_requested.emit(blob, &"server", unit)
		return
	if _selected_gpu(blob) and aim != Vector3.INF:
		var server_uid := model.device_at(unit_at(aim))
		if server_uid != 0 and model.free_gpu_slots(server_uid) > 0:
			install_requested.emit(blob, &"gpu", server_uid)
		return
	if _hands_free(blob) and aim != Vector3.INF:
		var uid := model.device_at(unit_at(aim))
		if uid != 0:
			uninstall_requested.emit(blob, uid)


## Nichts getragen und keine GPU gewählt: dann baut E einen Server aus.
func _hands_free(blob: Node) -> bool:
	return blob.get("carried") == null and _selected_gpu(blob) == null


func _hw_name(id: StringName) -> String:
	var d := ItemDB.get_item(id)
	return d.display_name if d else String(id)


## Vorschau, wo der getragene Server landen würde (nur für den lokalen Blob).
func _process(delta: float) -> void:
	_update_status(delta)
	var target := -1
	var height := 0
	var w := get_tree().get_first_node_in_group("world")
	var blob: Node = w.get("local_blob") if w else null
	if blob and is_instance_valid(blob) and blob.get("focus") == self:
		var hw := _carried_server(blob)
		if hw:
			height = hw.height_units
			target = target_unit(height, blob.focus_point)
	if target != _ghost_target:
		_ghost_target = target
		_ghost.visible = target > 0
		if target > 0:
			var size := Vector3(OPENING - 0.01, height * RackModel.UNIT_HEIGHT - 0.004, DEPTH - 0.12)
			_ghost.mesh = Shapes.rounded_box_mesh(size, 0.01, 2)
			_ghost.position = Vector3(0, unit_local_y(target) + size.y * 0.5 + 0.002, 0.02)


func _rebuild_devices() -> void:
	for c in _devices.get_children():
		c.queue_free()
	_gpu_leds.clear()
	for uid: int in model.devices:
		var d: Dictionary = model.devices[uid]
		var data := ItemDB.get_item(d.hw)
		if data == null:
			continue
		var v := ItemVisual.build(data)
		# Front des Servers zeigt lokal nach -Z, das Rack nach +Z
		v.rotation.y = PI
		v.position = Vector3(0, unit_local_y(int(d.unit)) + data.size.y * 0.5 + 0.001, DEPTH * 0.5 - 0.04 - data.size.z * 0.5)
		_devices.add_child(v)
		# Eine kleine Leuchte pro eingesetzter GPU an der Front
		for i in int(d.gpu_slots):
			var on: bool = i < d.gpus.size()
			var c := Palette.LED_GREEN if on else Palette.RACK_RAIL
			var led := Shapes.sphere(0.006, c, 2.5 if on else 0.0)
			led.position = Vector3(-0.2 + i * 0.018, unit_local_y(int(d.unit)) + 0.012, DEPTH * 0.5 - 0.03)
			_devices.add_child(led)
			if on:
				_gpu_leds.append({"mesh": led, "server": uid, "phase": randf() * TAU})
	_status_t = 0.0


## Leuchten und Brummen aus der Simulation: aus ohne Strom, grün im Normalbetrieb,
## gelb beim Drosseln, rot blinkend bei Überhitzung. Lüfter werden mit Last und Hitze lauter.
func _update_status(delta: float) -> void:
	var sim: GameSim = Game.sim
	if sim == null:
		return
	_blink += delta
	var util := sim.pool.utilization
	for l: Dictionary in _gpu_leds:
		var srv: Dictionary = sim.pool.servers.get(l.server, {})
		var on := bool(srv.get("powered", false))
		var flick := on and fmod(_blink * (3.0 + util * 14.0) + l.phase, 1.0) < 0.35 + util * 0.5
		(l.mesh as MeshInstance3D).visible = flick or (on and util < 0.05)
	_status_t -= delta
	var cooling := sim.sites.cooling_of(site)
	if cooling == null:
		cooling = sim.cooling
	var crit := cooling.critical
	var status := get_node_or_null("Frame/StatusLed") as MeshInstance3D
	if status and (_status_t <= 0.0 or crit):
		_status_t = 0.25
		var any_on := false
		for uid: int in model.devices:
			any_on = any_on or bool((sim.pool.servers.get(uid, {}) as Dictionary).get("powered", false))
		var c := Palette.LED_GREEN
		if not any_on:
			c = Palette.RACK_RAIL if model.used_units() > 0 else Palette.LED_YELLOW
		elif crit:
			c = Palette.LED_RED
		elif cooling.throttle_factor() < 0.999:
			c = Palette.LED_YELLOW
		status.material_override = Palette.mat(c, 2.0 if c != Palette.RACK_RAIL else 0.0)
		if crit:
			status.visible = fmod(_blink, 0.5) < 0.3
		else:
			status.visible = true
		_update_hum(any_on, util, cooling.temp)


func _update_hum(on: bool, util: float, temp: float) -> void:
	if _hum == null:
		_hum = AudioStreamPlayer3D.new()
		_hum.stream = Sfx.streams.get("hum")
		_hum.position = Vector3(0, 1.0, 0)
		_hum.unit_size = 2.5
		_hum.max_distance = 30.0
		_hum.bus = &"Master"
		add_child(_hum)
	if not on or _hum.stream == null:
		if _hum.playing:
			_hum.stop()
		return
	var heat := clampf((temp - 25.0) / 30.0, 0.0, 1.0)
	_hum.volume_db = lerpf(-24.0, -6.0, clampf(util * 0.6 + heat * 0.6, 0.0, 1.0))
	_hum.pitch_scale = 0.85 + util * 0.25 + heat * 0.3
	if not _hum.playing:
		_hum.play()
