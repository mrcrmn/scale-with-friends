class_name LostVan
extends FindSpot
## Ein Postvan, der seit 2019 im Wald steht: Reifenspuren führen von der Straße zu ihm, unterwegs liegt ein
## Päckchen. Im Laderaum schneidet man mit dem Cuttermesser Paket für Paket auf, ganz hinten steht das
## eigene. −Z zeigt durch die Schneise zur Straße; der Wagen steht mit dem Heck dorthin.

const WORK_TIME := 0.8           ## s je Paket mit dem einfachen Cutter
const CAR := &"postvan"
const LOOK_SEED := 2019
const SINK := 0.09               ## so tief sind die Räder eingesunken (m)
const LEAN := 0.045              ## Schräglage (rad)
## So weit stehen die Hecktüren offen; negativ, weil ihr Gelenk im Modell nach innen aufgeht
const DOORS := Vector2(-1.12, -0.78)
const SHADOW_SIZE := 1.3         ## m: kleinere Teile des Wagens werfen keinen eigenen Schatten
const LOAD_SEEN := 60.0          ## m: so weit sieht man die Ladung
const FLOOR := 0.565             ## Ladefläche in Fahrzeugkoordinaten
const TRACK := 0.84              ## halbe Spurweite
const RUT := 0.17                ## halbe Breite einer Spur
const FAR := 70.0                ## m, weiter reicht keine Spur
const FLAP := 2.25               ## so weit klappen die Laschen auf (rad)
## Pakete in Fahrzeugkoordinaten: Platz, Drehung, Inhalt, Aufschrift, was man dazu sagt. Worauf sie stehen, gehört zu
## „fracht“ (CARGO in build_lost_finds.py).
const PARCELS := [
	{"at": Vector3(0.59, 0.819, 2.21), "yaw": 0.08, "inside": &"schwamm", "to": "To: Brenda B.\nURGENT!", "gag": "One sponge. Urgent since 2019."},
	{"at": Vector3(-0.625, 1.118, 1.97), "yaw": -0.05, "inside": &"stift_rot", "to": "To: Town Hall\nThis side down", "gag": "A single red pen. In a box for forty."},
	{"at": Vector3(0.64, 1.110, 1.77), "yaw": -0.10, "inside": &"cake", "to": "To: Kai\nPERISHABLE", "gag": "A birthday cake. It has grown a beard."},
	{"at": Vector3(-0.165, 0.738, 2.21), "yaw": -0.05, "inside": &"", "to": "To: Parcel Panda\nReturns", "gag": "A box with a smaller box in it. Classic."},
]
const OURS := Vector2(-0.16, 1.66)  ## hier steht das eigene Paket (x, z): am Ende des Gangs

var _hull := Node3D.new()        ## Fahrzeugkoordinaten: Bug nach −Z
var _boxes: Array[Node3D] = []
var _tapes: Array[Node3D] = []
var _flaps: Array[float] = []    ## wie weit offen
var _gifts: Array[Node3D] = []
var _ours: Node3D
var _twine: Node3D
var _bits := LooseBits.new()
var _shake := 0.0


func _ready() -> void:
	_hull.transform = _parked()
	add_child(_hull)
	var index := CarLooks.cars().find_custom(func(c: CarData) -> bool: return c.id == CAR)
	var car := CarModel.new(CarLooks.car(index), _worn(index))
	_hull.add_child(car)
	for part: MeshInstance3D in car.parts.values():
		part.visibility_range_end = SEEN
		if part.get_aabb().size.length() < SHADOW_SIZE:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.open_part(&"DoorBackL", DOORS.x)
	car.open_part(&"DoorBackR", DOORS.y)
	(car.parts[&"Parcels"] as Node3D).visible = false      # die Stapel eines Vans im Dienst, hier liegt anderes
	_take(&"vanbewuchs", MORE).reparent(_hull, false)
	var load_mesh := _take(&"fracht", MORE)
	load_mesh.reparent(_hull, false)
	for i in PARCELS.size():
		_boxes.append(_parcel(i))
	_ours = ItemVisual.build(ItemDB.get_item(FindPlan.loot(id)[0]))
	_hull.add_child(_ours)
	_ours.transform = Transform3D(Basis(Vector3.UP, PI - 0.08), Vector3(OURS.x, FLOOR + ItemDB.get_item(FindPlan.loot(id)[0]).size.y * 0.5, OURS.y))
	_twine = _take(&"schnur", MORE)
	_twine.reparent(_hull, false)
	_twine.transform = Transform3D(_ours.basis, Vector3(OURS.x, FLOOR, OURS.y))
	print_on(_twine, "tag", tr("To: The garage\nNo. 42. Sorry!"), Palette.INK)
	for box: Node3D in _boxes + [_ours, _twine, load_mesh]:
		for part in ModelLib.meshes(box):
			part.visibility_range_end = LOAD_SEEN
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # liegt ohnehin im Schatten des Wagens
	_solids()
	_tracks()
	_show_now()


func interaction_prompt(blob: Node) -> String:
	if taken or blob.get("carried"):
		return ""
	if done():
		return tr("E: Take your parcel")
	var inv: Inventory = blob.inventory
	if inv.best_tool(&"cutter", true):
		if stage == PARCELS.size():
			return tr("Hold LMB: Cut the string. This one is addressed to you!")
		return tr("Hold LMB: Cut open a parcel (%d/%d)") % [stage, FindLog.PARCELS]
	return tr("Select the box cutter") if inv.has_tool(&"cutter") else tr("Undelivered since 2019. You'll need a box cutter.")


func work_time() -> float:
	return WORK_TIME


func start_work() -> void:
	Sfx.play("cut", _current().global_position, -7.0, randf_range(0.9, 1.1))


func show_stage(n: int, from: Blob = null) -> void:
	var before := stage
	stage = n
	turning = 0.0
	if from == null or n <= before:
		_show_now()
		return
	for i in range(before, mini(n, FindLog.PARCELS)):
		if i < PARCELS.size():
			_open_up(i)
		else:
			_free_ours()


func _open_up(i: int) -> void:
	var box := _boxes[i]
	_tapes[i].visible = false
	Sfx.play("crate_open", box.global_position, -5.0, randf_range(1.05, 1.25))
	if Fx._on():
		Fx.stage.burst(FxParticles.Form.PUFF, 9, box.global_transform * Vector3(0, 0.3, 0), {"colors": [Color("cbb391"), Color("e6d6b8")], "dir": Vector3.UP,
			"spread": 0.7, "speed": Vector2(0.3, 1.0), "life": Vector2(0.5, 1.0), "size": Vector2(0.08, 0.2), "alpha": 0.6})
	var near: bool = world.local_blob != null and world.local_blob.global_position.distance_to(global_position) < 12.0
	if near and world.hud:
		world.hud.toast(tr(PARCELS[i].gag))


func _free_ours() -> void:
	_bits.toss(_twine, Vector3(0.5, 1.6, 1.6), Vector3(3.0, 2.0, 5.0), _under, "flap")
	Sfx.play("cut", _twine.global_position, -2.0, 0.8)
	Sfx.play("sparkle", _twine.global_position, -5.0)
	if Fx._on():
		Fx.stage.word(tr("DELIVERED!"), _ours.global_position + Vector3.UP * 0.75, UiKit.BUTTER, 0.18)


func show_taken(finder: Blob) -> void:
	taken = true
	stage = FindLog.steps(id)
	_ours.visible = false
	if finder == null:
		_show_now()
		return
	Sfx.play("set_light", _ours.global_position, -2.0)
	var blade := ItemVisual.build(ItemDB.get_item(FindPlan.loot(id).back()))
	add_child(blade)
	blade.position = _hull.transform * Vector3(0.0, FLOOR + 0.5, 2.2)
	launch(blade, Vector3(0, 0.35, -0.5), finder)


func _show_now() -> void:
	_bits.clear()
	for i in _boxes.size():
		_tapes[i].visible = i >= stage
		_flaps[i] = 0.0 if i >= stage else 1.0
		_fold(i)
	_twine.visible = not done()
	_ours.visible = not taken


func _live(dt: float) -> void:
	_bits.step(dt)
	for i in _boxes.size():
		var want := 1.0 if i < stage else 0.0
		if not is_equal_approx(_flaps[i], want):
			_flaps[i] = move_toward(_flaps[i], want, dt * 3.0)
			_fold(i)
	# Das Paket unter dem Messer ruckelt
	if turning > 0.0 and not done():
		_shake += dt * 40.0
		_current().rotation.z = sin(_shake) * 0.02
	elif _shake > 0.0:
		_shake = 0.0
		for b in _boxes:
			b.rotation.z = 0.0
		_ours.rotation.z = 0.0


func _current() -> Node3D:
	return _boxes[stage] if stage < _boxes.size() else _ours


func _fold(i: int) -> void:
	var t := ease(_flaps[i], 0.45)
	(_boxes[i].get_node("Paket%dL" % (i + 1)) as Node3D).rotation.z = t * FLAP
	(_boxes[i].get_node("Paket%dR" % (i + 1)) as Node3D).rotation.z = -t * FLAP * 0.92
	if _gifts[i]:
		_gifts[i].visible = _flaps[i] > 0.15
		_gifts[i].position.y = _point(_boxes[i], "slot").y + 0.12 * t


# --- Aufbau ---------------------------------------------------------------------------------------

## Alle vier Räder auf dem Gelände, etwas eingesunken und zu einer Seite gekippt.
func _parked() -> Transform3D:
	var mid := FindPlan.VAN_BACK
	var h := func(x: float, z: float) -> float: return _ground(Vector2(x, mid + z)).y
	var rear: float = (h.call(-0.84, -1.56) + h.call(0.84, -1.56)) * 0.5
	var front: float = (h.call(-0.84, 1.42) + h.call(0.84, 1.42)) * 0.5
	var left: float = (h.call(-0.84, -1.56) + h.call(-0.84, 1.42)) * 0.5
	var right: float = (h.call(0.84, -1.56) + h.call(0.84, 1.42)) * 0.5
	var up := Vector3((left - right) / 1.68, 1.0, (rear - front) / 2.98).normalized()
	var stand := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, LEAN)
	return Transform3D(stand, Vector3(0, (rear + front) * 0.5 - SINK, mid))


## Sechs Jahre Regen: schmutzig, verbeult, ohne neuen Lack. Kopie, die Vorlage teilen sich alle Autos.
static func _worn(index: int) -> CarLook:
	var from := CarLooks.look(index, LOOK_SEED)
	var l := CarLook.new()
	for p in l.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			l.set(p.name, from.get(p.name))
	l.dirt = 1.0
	l.dent = 1.0
	l.gloss = 0.05
	return l


func _box_model(n: int, parent: Node3D) -> Node3D:
	var box := _take(StringName("paket%d" % n), MORE)
	box.reparent(parent, false)
	return box


func _parcel(i: int) -> Node3D:
	var p: Dictionary = PARCELS[i]
	var box := _box_model(i + 1, _hull)
	box.transform = Transform3D(Basis(Vector3.UP, PI + float(p.yaw)), p.at)
	print_on(box, "label", tr(p.to), Palette.INK)
	_tapes.append(box.get_node("Paket%dBand" % (i + 1)))
	_flaps.append(0.0)
	var gift: Node3D
	if p.inside != &"":
		gift = ItemVisual.build(ItemDB.get_item(p.inside))
	else:
		gift = ModelShelf.take(MORE, &"paket3")
		gift.scale = Vector3.ONE * 0.5
	box.add_child(gift)
	gift.position = _point(box, "slot")
	gift.rotation = Vector3(0.0, 0.5, 0.25)
	_gifts.append(gift)
	return box


func _solids() -> void:
	var body := _body()
	_hull.add_child(body)
	_box(body, Vector3(1.94, 0.46, 5.0), Transform3D(Basis(), Vector3(0, 0.33, 0.05)))
	_box(body, Vector3(1.94, 0.10, 3.3), Transform3D(Basis(), Vector3(0, 2.38, 0.95)))
	_box(body, Vector3(1.94, 1.75, 1.6), Transform3D(Basis(), Vector3(0, 1.4, -1.55)))
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(0.08, 1.85, 3.3), Transform3D(Basis(), Vector3(s * 0.95, 1.46, 0.95)))
	# Pakete zum Anvisieren, zugleich eine Wand vor dem Laderaum
	_box(body, Vector3(1.7, 1.30, 1.6), Transform3D(Basis(), Vector3(0, FLOOR + 0.65, 1.65)))


## Bodenhöhe unter einem Teil im Laderaum, in Fahrzeugkoordinaten.
func _under(p: Vector3) -> float:
	var here := _hull.transform * p
	if p.z < 2.55:
		return FLOOR + 0.02
	return (_hull.transform.affine_inverse() * _ground(Vector2(here.x, here.z))).y + 0.02


## Zwei Spuren von den Hinterrädern durch die Schneise bis an die Straße, unterwegs ein verlorenes Päckchen.
func _tracks() -> void:
	if not is_inside_tree():
		return
	var probe := GroundProbe.new(world.valley, world.get("terrain"))
	var into_world := global_transform
	var valley: ValleyLayout = world.valley
	var length := 0.0
	while length < FAR:
		var q := into_world * Vector3(0, 0, -length)
		if valley.roads.on_road(q.x, q.z, 0.3):
			break
		length += 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		_rut(st, s * TRACK, length, probe)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = ModelLib.material("land_soil").albedo_color.darkened(0.15)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN
	add_child(mi)
	var lost := _box_model(1, self)
	lost.name = "Unterwegs"
	var at := _ground(Vector2(1.75, -maxf(length - 3.2, length * 0.6)))
	lost.transform = Transform3D(Basis.from_euler(Vector3(0.10, -0.35, 0.14)), at + Vector3.DOWN * 0.03)
	print_on(lost, "label", tr("Out for delivery"), Palette.INK)


func _rut(st: SurfaceTool, x: float, length: float, probe: GroundProbe) -> void:
	var before := PackedVector3Array()
	var faded := 0.0
	var z := 0.1
	while z > -length:
		var here := PackedVector3Array()
		var mid := x + 0.10 * sin(z * 0.35) + 0.05 * sin(z * 1.1 + x)
		var width := RUT * (1.0 + 0.22 * sin(z * 2.3 + x * 5.0))
		for side: float in [-1.0, -0.55, 0.55, 1.0]:
			var p := to_global(Vector3(mid + side * width, 0, z))
			p.y = probe.height(p.x, p.z) + 0.03
			here.append(to_local(p))
		# am Anfang tief, unterwegs setzt sie manchmal aus
		var strong := clampf(0.80 + 0.35 * sin(z * 0.8 + x * 2.0), 0.35, 0.95)
		if not before.is_empty():
			for i in 3:
				var a := [0.0, 1.0, 1.0, 0.0]
				for k: Array in [[before, i, faded], [here, i, strong], [here, i + 1, strong], [before, i, faded], [here, i + 1, strong], [before, i + 1, faded]]:
					st.set_normal(Vector3.UP)
					st.set_color(Color(1, 1, 1, a[k[1]] * k[2]))
					st.add_vertex(k[0][k[1]])
		before = here
		faded = strong
		z -= 0.45
