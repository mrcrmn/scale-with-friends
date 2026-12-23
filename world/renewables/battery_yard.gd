class_name BatteryYard
extends Node3D
## Batterie-Container am Solarfeld, längs zur Straße: Die Ladeanzeige liest man im Vorbeifahren. Daneben steht
## eine Mignonzelle so hoch wie ein Haus, die den Stand aller Container zusammen zeigt.
## Dieselben Container stehen in einer Reihe vor dem Zaun des Rechenzentrums (DcBatteryPlan), sobald es fertig ist.

const GAUGE := Vector2(4.5, 1.25)            ## Aussparung im Modell rn_container …
const GAUGE_AT := Vector3(0, 1.62, 1.255)    ## … und ihre Mitte
const TOWER_GAUGE := Vector2(0.9, 3.3)
const LOOK_EVERY := 0.25

var plan: RenewablesPlan
var place: StringName                        ## Ort aus Renewables.BATTERIES
var _spots: Array[Transform3D] = []
var _boxes: Array[BatteryBox] = []
var _pads: Array[Node3D] = []
var _big: Node3D
var _big_text: Label3D
var _tints: Array[MeshInstance3D] = []
var _gauge: ShaderMaterial
var _tall: ShaderMaterial
var _hum: AudioStreamPlayer3D
var _units := -1
var _t := INF


func _init(p: RenewablesPlan, where := Renewables.BATTERY) -> void:
	plan = p
	place = where
	var d := RenewablesData.current()
	for i in d.units if place == Renewables.BATTERY else d.dc_units:
		_spots.append(Transform3D(RenewablesPlan.to_road(), plan.pad(i)) if place == Renewables.BATTERY else DcBatteryPlan.pad(i))
	name = "Batterien" if place == Renewables.BATTERY else "BatterienRechenzentrum"


static func source(where := Renewables.BATTERY) -> BatterySource:
	return Renewables.battery(Game.sim.sources, where) if Game.sim != null else null


func _ready() -> void:
	_gauge = _gauge_material(12.0, false)
	_tall = _gauge_material(10.0, true)
	for i in _spots.size():
		var at := _spots[i]
		_pads.append(_make_pad(at))
		var box := BatteryBox.new(i, place)
		box.transform = at
		add_child(box)
		var body := ModelShelf.take(SolarFarm.FILE, &"rn_container")
		box.add_child(body)
		_tints.append(body)
		box.add_child(_panel(GAUGE, GAUGE_AT, _gauge))
		var nr := Shapes.label(str(box.number()), 160)
		nr.outline_size = 0
		nr.double_sided = false
		nr.position = Vector3(-2.72, 2.42, 1.235)
		box.add_child(nr)
		_boxes.append(box)
	if place == Renewables.BATTERY:
		_build_big()
	else:
		_build_strip()
	var colors := LogoPlate.new(0.0)
	colors.changed.connect(_paint)
	add_child(colors)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sfx.loop("hum")
	_hum.position = _spots[mini(1, _spots.size() - 1)].origin + Vector3.UP
	_hum.unit_size = 5.0
	_hum.max_distance = 60.0
	_hum.volume_db = -8.0
	add_child(_hum)
	refresh()


static func _gauge_material(bars: float, upright: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://world/renewables/gauge.gdshader")
	m.set_shader_parameter("bars", bars)
	m.set_shader_parameter("upright", upright)
	return m


func _panel(size: Vector2, at: Vector3, mat: Material, yaw := 0.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Leerer Stellplatz: Platte mit Leitungsenden, solange noch nichts darauf steht
func _make_pad(at: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.transform = at
	add_child(n)
	var slab := Shapes.box(Vector3(6.56, 0.22, 3.04), Color("d8d4cc"), 0.04)
	slab.position.y = 0.11
	n.add_child(slab)
	for x: float in [-2.7, 2.7]:
		var c := ModelShelf.take(SolarFarm.FILE, &"rn_cone")
		c.position = Vector3(x, 0.22, 1.1)
		n.add_child(c)
	return n


## Kies und Kabelkanal vor dem Rechenzentrum: hinter den Containern entlang bis zum Schacht am Zaun
func _build_strip() -> void:
	var r := DcBatteryPlan.strip()
	var y := _spots[0].origin.y
	var gravel := Shapes.box(Vector3(r.size.x, 0.1, r.size.y), Color("d6d0c6"), 0.03)
	gravel.position = Vector3(r.get_center().x, y + 0.03, r.get_center().y)
	add_child(gravel)
	var pit := DcBatteryPlan.pit()
	var back := r.position.y + 0.35
	var duct := Shapes.box(Vector3(r.size.x - 1.6, 0.16, 0.4), Color("b9b5ad"), 0.03)
	duct.position = Vector3(r.get_center().x, y + 0.13, back)
	add_child(duct)
	var branch := Shapes.box(Vector3(0.4, 0.16, back - pit.z), Color("b9b5ad"), 0.03)
	branch.position = Vector3(pit.x, y + 0.08, (back + pit.z) * 0.5)
	add_child(branch)
	var lid := Shapes.box(Vector3(1.1, 0.3, 0.9), Color("a5a19a"), 0.05)
	lid.position = pit + Vector3.UP * 0.12
	add_child(lid)


func _build_big() -> void:
	_big = StaticBody3D.new()
	_big.name = "Riesenbatterie"
	(_big as StaticBody3D).collision_layer = SolidBuilder.LAYER
	(_big as StaticBody3D).collision_mask = 0
	_big.transform = Transform3D(RenewablesPlan.to_road(), plan.big_battery())
	add_child(_big)
	var body := ModelShelf.take(SolarFarm.FILE, &"rn_big_battery")
	_big.add_child(body)
	_tints.append(body)
	for s: float in [1.0, -1.0]:
		_big.add_child(_panel(TOWER_GAUGE, Vector3(0, 2.42, 1.087 * s), _tall, 0.0 if s > 0.0 else PI))
	_big_text = Shapes.label("", 96, Palette.WHITE)
	_big_text.outline_size = 0
	_big_text.double_sided = false
	_big_text.pixel_size = 0.0032
	_big_text.position = Vector3(0, 0.62, 1.07)
	_big.add_child(_big_text)
	var c := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.3
	cyl.height = 6.0
	c.shape = cyl
	c.position.y = 3.0
	_big.add_child(c)


## Rahmen der Anzeigen und Kappe der Riesenbatterie in der Farbe der Firma
func _paint(b: Brand) -> void:
	for mi in _tints:
		ItemVisual.tint(mi, b.primary_color())


func _process(delta: float) -> void:
	_t += delta
	if _t >= LOOK_EVERY:
		_t = 0.0
		refresh()


func refresh() -> void:
	var b := source(place)
	if place == Renewables.BATTERY_DC:
		visible = b != null or (Game.sim != null and Renewables.has_datacenter(Game.sim))
	var units := b.units if b else 0
	var coming := b.queue if b else 0
	for i in _boxes.size():
		_boxes[i].set_there(i < units)
		_pads[i].visible = i >= units
	if _units >= 0 and units > _units:            # neuer Container setzt auf
		var at := _spots[units - 1].origin
		Sfx.play("thud", at, 4.0, 0.6)
		if Fx._on():
			Fx.stage.burst(FxParticles.Form.PUFF, 30, at + Vector3.UP * 0.1, {"colors": Fx.DUST_SAND, "box": Vector3(1.6, 0.05, 3.3), "dir": Vector3.UP * 0.1,
				"spread": 0.95, "speed": Vector2(1.5, 4.0), "life": Vector2(0.7, 1.4), "size": Vector2(0.4, 0.9), "ground": at.y})
			Fx.stage.shake(0.5, at)
	_units = units
	var there := units > 0 or coming > 0
	if _big and _big.visible != there:
		_big.visible = there
		for c: Node in _big.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", not there)
	var level := b.level() if b else 0.0
	var flow := flow_of(b)
	for m: ShaderMaterial in [_gauge, _tall]:
		m.set_shader_parameter("level", level)
		m.set_shader_parameter("flow", flow)
	if _big_text:
		_big_text.text = Fmt.percent(level)
	if _hum.stream:
		if absf(flow) > 0.0 and not _hum.playing:
			_hum.play()
		elif flow == 0.0 and _hum.playing:
			_hum.stop()


## −1 liefert mit voller Leistung … 1 lädt mit voller Leistung
static func flow_of(b: BatterySource) -> float:
	if b == null or b.units == 0 or absf(b.output_kw) < 0.5:
		return 0.0
	return clampf(-b.output_kw / b.capacity_kw(), -1.0, 1.0)
