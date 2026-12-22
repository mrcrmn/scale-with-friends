class_name FuelStation
extends Node3D
## Tankanlage und Anschlusskasten für die Turbinen am Rechenzentrum: Tank mit Zapfsäule und Schlauch,
## Kasten mit vier Dosen und einer Leuchte je Dose. Der Tank kommt mit der ersten Turbine. Den Kasten
## zeichnet das Gebäude selbst, sobald es steht; bis dahin steht hier ein eigener.

const PUMP := Vector3(1.42, 0.0, 0.0)
const DRUM := Vector3(1.42, 1.95, 0.10)

var sync: Node
var line: TurbineLine
var _box: Node3D
var _tank := Node3D.new()
var _coil: Node3D
var _drum: Node3D
var _display: Label3D
var _lamps: Array[MeshInstance3D] = []
var _solids: Array[CollisionShape3D] = []
var _box_solid: CollisionShape3D
var _light := OmniLight3D.new()
var _turn := 0.0
var _shown := 0.0


func _init(s: Node) -> void:
	sync = s
	name = "FuelStation"
	add_child(_tank)
	_tank.transform = TurbinePlan.tank()
	_part(&"fuel_tank", Vector3.ZERO)
	_drum = _part(&"fuel_drum", DRUM)
	_coil = _part(&"fuel_coil", DRUM)
	_display = Shapes.label("", 40, Color("ffd48a"))
	_display.outline_size = 0
	_display.double_sided = false
	_display.pixel_size = 0.0021
	_display.position = Vector3(1.42, 1.24, 0.335)
	_display.visibility_range_end = 30.0
	_tank.add_child(_display)
	var note := Shapes.label(tr("NO SMOKING.\nThe turbines do\nit for you."), 40, Palette.INK)
	note.outline_size = 0
	note.double_sided = false
	SignText.fit(note, 0.56, 0.27)
	note.position = Vector3(-0.19, 0.92, 0.572)
	note.visibility_range_end = 25.0
	_tank.add_child(note)
	_light.position = Vector3(1.42, 2.35, 1.0)
	_light.light_color = Color(1.0, 0.88, 0.66)
	_light.omni_range = 5.0
	_light.light_energy = 0.8
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 40.0
	_light.visible = false
	_tank.add_child(_light)
	_box = ModelShelf.take(TrailerModel.FILE, &"feed_box")
	add_child(_box)
	_box.position = TurbinePlan.feed() * Vector3(1, 0, 1) + Vector3.UP * TurbinePlan.house().origin.y
	for k in TurbineFleet.MAX:
		var lamp := ModelShelf.take(TrailerModel.FILE, &"feed_lamp")
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.roughness = 0.3
		lamp.material_override = mat
		lamp.position = TurbinePlan.feed() + Vector3(0.012, 0.32, (k - 1.5) * TurbinePlan.SOCKET_GAP)
		lamp.visibility_range_end = 80.0
		add_child(lamp)
		_lamps.append(lamp)
	_body()
	line = TurbineLine.new(s, &"hose", LineItem.NOZZLE, Color("23222b"), 0.017)
	line.cord_at = Vector3(0.0, 0.036, 0.118)
	line.exit_at = func() -> Vector3: return TurbinePlan.tank() * (DRUM + Vector3(0.0, 0.0, 0.21))
	line.holster = func() -> Transform3D: return TurbinePlan.tank() * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.35), Vector3(1.735, 1.02, 0.14))
	line.seat = func() -> Transform3D:
		var u: TurbineUnit = sync.unit_of(line.state.circuit)
		return u.model.filler() if u else line.holster.call()
	line.floor_y = func() -> float: return TurbinePlan.house().origin.y
	add_child(line)
	line.spot = TurbineSpot.new(Vector3(0.30, 0.44, 0.34), Vector3.ZERO, _nozzle_text, _nozzle)
	line.spot.top_level = true
	add_child(line.spot)
	add_child(TurbineSpot.new(Vector3(0.2, 1.3, 1.9), TurbinePlan.feed() + Vector3(0.12, 0.1, 0.0), _box_text, _plug_in))


func _part(id: StringName, at: Vector3) -> Node3D:
	var mi := ModelShelf.take(TrailerModel.FILE, id)
	mi.position = at
	_tank.add_child(mi)
	return mi


func _body() -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for e: Array in [[Vector3(2.5, 1.45, 1.05), Vector3(-0.05, 0.72, 0.0)], [Vector3(0.62, 1.75, 0.62), PUMP + Vector3.UP * 0.87]]:
		_solids.append(_solid(body, e[0], TurbinePlan.tank() * Transform3D(Basis(), e[1])))
	_box_solid = _solid(body, Vector3(0.66, 2.3, 1.9), Transform3D(Basis(), _box.position + Vector3(-0.31, 1.15, 0.0)))


func _solid(body: StaticBody3D, size: Vector3, at: Transform3D) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = at
	body.add_child(col)
	return col


## Steht das Gebäude, bringt es seinen Kasten selbst mit.
func show_parts(tank: bool, own_box: bool) -> void:
	visible = tank or own_box
	_tank.visible = tank
	line.visible = tank
	line.spot.set_active(tank and line.state.mode != CordState.HELD)
	for c in _solids:
		c.disabled = not tank
	_box.visible = own_box
	_box_solid.disabled = not own_box


func _process(delta: float) -> void:
	if not visible:
		return
	var share := line.out_share()
	_turn = lerpf(_turn, share * 50.0, 1.0 - exp(-delta * 9.0))
	_drum.rotation.x = _turn
	_coil.rotation.x = _turn
	_coil.scale = Vector3(1.0, lerpf(1.0, 0.66, share), lerpf(1.0, 0.66, share))
	_light.visible = _tank.visible and sync.world.day_night.is_night()
	var u: TurbineUnit = sync.fuelling()
	var t: TurbineSource = u.source() if u else null
	if t:
		# Der Host schickt den Stand nur jede Sekunde; dazwischen läuft das Zählwerk weiter
		_shown = maxf(minf(_shown + delta / TurbineFleet.FILL_S, t.fuel + 1.2 / TurbineFleet.FILL_S), t.fuel) if _shown > 0.0 else t.fuel
		_display.text = "%d %%\n%s" % [mini(100, floori(_shown * 100.0)), Fmt.money((1.0 - minf(_shown, 1.0)) * TurbineFleet.tank_price())]
	else:
		_shown = 0.0
		_display.text = "%s\n%s" % [tr("DIESEL-ISH"), Fmt.money(TurbineFleet.tank_price())]
	SignText.fit(_display, 0.37, 0.25)


## Leuchten über den Dosen: aus, gelb = steckt, grün = liefert, rot = Tank leer.
func show_lamps(states: Array[StringName]) -> void:
	for k in _lamps.size():
		var c: Color = {&"on": Palette.LED_GREEN, &"low": Palette.LED_GREEN, &"ready": Palette.LED_YELLOW, &"dry": Palette.LED_RED}.get(states[k], Color("4b4a55"))
		var mat := _lamps[k].material_override as StandardMaterial3D
		mat.albedo_color = c
		mat.emission = c
		mat.emission_energy_multiplier = 0.0 if states[k] == &"off" else 0.75


# --- Handgriffe -------------------------------------------------------------------------------------

func _nozzle_text(blob: Blob) -> String:
	if blob.vehicle:
		return ""
	if TurbineUnit.busy(blob):
		return tr("Hands full")
	if line.state.mode == CordState.PLUGGED:
		return tr("E: Stop fueling")
	return tr("E: Take the nozzle. A full tank is %s") % Fmt.money(TurbineFleet.tank_price())


func _nozzle(blob: Blob) -> void:
	if line.state.mode == CordState.PLUGGED:
		sync.request_stop_fuel()
	elif not TurbineUnit.busy(blob):
		sync.request_grab(line)


func _box_text(blob: Blob) -> String:
	if blob.vehicle:
		return ""
	var held := blob.plug as TurbineLine
	if held and held.item_id == LineItem.PLUG:
		return tr("E: Plug in turbine %d") % sync.number_of(held)
	return tr("Turbine hookup. Bring the cable of a turbine here")


func _plug_in(blob: Blob) -> void:
	var held := blob.plug as TurbineLine
	if held and held.item_id == LineItem.PLUG:
		sync.request_plug(held, TurbinePlan.pick_socket(blob.focus_point, TurbineFleet.taken(Game.sim.sources)))
	else:
		Sfx.play("ui_deny", null, -6.0)
