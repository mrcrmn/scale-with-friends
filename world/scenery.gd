class_name Scenery
extends Node3D
## Kulisse von Valley County: baut jede Parzelle aus dem TownPlan mit Teilen aus dem Bausatz (Kit).
## Gleiche Teile einer Zone landen in einer MultiMesh (wenige Draw Calls, Farbe je Instanz).
## Jedes Gebäude bekommt eine einfache Kollision; betreten kann man die Kulisse nicht.

const M := TownPlan.MODULE
const FLOOR := 3.0
const HALL_H := 6.0
const AWNING := Color("ff9aa2")
const STACK := Color("e8e2d8")
const WIRE := Color("6b6f86")
## Wandteile, die im Erdgeschoss einen Sockel bekommen (Türen und Hallenteile haben ihren eigenen)
const PLINTH: Array[StringName] = [&"wall", &"wall_window", &"wall_double", &"wall_small", &"wall_shutter", &"wall_office", &"wall_shop"]

var plan: TownPlan
var stories: StoryPlan          ## Bewohner, Fassaden und Fenster (world/life)
var lamps: PorchLights          ## Lichter der Türlampen; null = keine (headless)
var _batches := {}              ## "zone|teil" → {"piece", "xf": Array, "color": Array, "custom": Array}
var _rng := RandomNumberGenerator.new()


func _init(town: TownPlan) -> void:
	plan = town
	stories = StoryPlan.of(town)
	name = "Kulisse"


func _ready() -> void:
	var pylons: Array[Dictionary] = []
	for lot in plan.lots:
		_rng.seed = int(lot.seed)
		var b := Transform3D(Basis(Vector3.UP, float(lot.yaw)), Vector3(lot.pos.x, float(lot.height), lot.pos.y))
		match lot.kind:
			&"house":
				_house(lot, b)
			&"cafe", &"diner":
				_cafe(lot, b)
			&"shack":
				_shack(lot, b)
			&"office":
				_office(lot, b)
			&"warehouse":
				_warehouse(lot, b, 1)
			&"factory":
				_warehouse(lot, b, 2)
			&"substation":
				_substation(lot, b)
			&"crane":
				_crane(lot, b)
			&"containers":
				_containers(lot, b)
			&"smokestack":
				_put(lot, &"smokestack", b, STACK)
				_collide(b, Vector3(3.6, 30.0, 3.6))
			&"water_tower":
				_put(lot, &"water_tower", b, lot.color)
				_collide(b, Vector3(4.4, 10.0, 4.4))
			&"pylon":
				var sunk := b.translated(Vector3(0, -0.4, 0))
				_put(lot, &"pylon", sunk, Color.WHITE)
				_collide(sunk, Vector3(3.2, 6.0, 3.2))
				pylons.append(lot)
	_wires(pylons)
	_quay()
	_commit()
	add_child(TownLife.new(plan, stories))


## Kaimauer rund um das Hafenbecken (Süd-, West- und Ostkante), oben Poller.
func _quay() -> void:
	var b: Dictionary = ValleyLayout.BASIN
	var c: Vector2 = b.center
	var half: Vector2 = b.half
	var e: float = b.edge
	var top := 1.3
	var bottom := float(b.depth) - 0.5
	var h := top - bottom
	var north := c.y - half.y + 15.0       # Seitenmauern reichen bis ins offene Wasser
	var south := c.y + half.y
	var walls := [
		[Vector3(c.x, bottom + h * 0.5, south + e * 0.5), Vector3(half.x * 2.0 + e * 2.0, h, e)],
		[Vector3(c.x - half.x - e * 0.5, bottom + h * 0.5, (north + south + e) * 0.5), Vector3(e, h, south + e - north)],
		[Vector3(c.x + half.x + e * 0.5, bottom + h * 0.5, (north + south + e) * 0.5), Vector3(e, h, south + e - north)],
	]
	for w: Array in walls:
		Shapes.static_box(self, w[1], w[0], Palette.CONCRETE.darkened(0.08), 0.15)
		# Kante oben heller abgesetzt
		add_child(Shapes.at(Shapes.box(Vector3(w[1].x + 0.1, 0.18, w[1].z + 0.1), Palette.CONCRETE.lightened(0.2), 0.06), Vector3(w[0].x, top + 0.05, w[0].z)))


# --- Gebäude ----------------------------------------------------------------------------

## Fassade aus Wandteilen: pieces[i] für Modul i, Außenfläche bei z = d/2 im Gebäudesystem.
## f: Geschoss, damit die Fenster ihr Zimmer und die Wände ihren Anstrich finden (StoryPlan.custom).
func _facade(lot: Dictionary, b: Transform3D, side: int, y: float, pieces: Array, color: Color, f := 0) -> void:
	var w: float = lot.size.x
	var d: float = lot.size.y
	var length := w if side % 2 == 0 else d
	var out := d * 0.5 if side % 2 == 0 else w * 0.5
	var basis := Basis(Vector3.UP, side * PI * 0.5)
	var x := -length * 0.5
	var module := 0
	for p: StringName in pieces:
		var size := M * (2.0 if p == &"hall_door" else 1.0)
		var local := Transform3D(basis, basis * Vector3(x + size * 0.5, y, out))
		_put(lot, p, b * local, color, stories.custom(lot, side, f, module))
		if y == 0.0 and p in PLINTH:
			_put(lot, &"plinth", b * local, color)
		x += size
		module += roundi(size / M)


## Seiten: 0 vorn (+Z), 1 rechts (+X), 2 hinten (-Z), 3 links (-X). Vorn und hinten sind
## von außen gesehen gespiegelt, damit die Module links beginnen.
func _modules(n: int, fill: StringName, every: int, alt: StringName) -> Array:
	var out := []
	for i in n:
		out.append(alt if (i % every) == every / 2 else fill)
	return out


func _corners(lot: Dictionary, b: Transform3D, floors: int, height := FLOOR) -> void:
	var hw: float = lot.size.x * 0.5
	var hd: float = lot.size.y * 0.5
	for k in floors:
		for c: Vector2 in [Vector2(hw, hd), Vector2(-hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)]:
			var xf := Transform3D(Basis.from_scale(Vector3(1, height / FLOOR, 1)), Vector3(c.x, k * height, c.y))
			_put(lot, &"corner", b * xf, Color.WHITE)


## Wohnhaus: Was wo sitzt, bestimmt die Geschichte seiner Bewohner (FacadePlan).
func _house(lot: Dictionary, b: Transform3D) -> void:
	var home: Household = stories.homes[lot.id]
	var facade: FacadePlan = stories.facades[lot.id]
	var n := int(lot.size.x / M)
	var floors: int = lot.floors
	for f in floors:
		for side in 4:
			var pieces := []
			for i in int((lot.size.x if side % 2 == 0 else lot.size.y) / M):
				pieces.append(facade.walls[Vector3i(side, f, i)])
			_facade(lot, b, side, f * FLOOR, pieces, home.wall, f)
	_corners(lot, b, floors)
	var top := floors * FLOOR
	for i in n:
		_put(lot, &"roof_gable", b * Transform3D(Basis(), Vector3(facade.module_x(i), top, 0)), home.roof)
	for i in facade.dormers.size():
		var at := b * Transform3D(Basis(), Vector3(facade.dormers[i], top, 0))
		_put(lot, &"dormer", at, home.wall, stories.custom(lot, 6, 0, i))
		_put(lot, &"dormer_roof", at, home.roof)
	for s: float in [-1.0, 1.0]:
		var basis := Basis(Vector3.UP, s * PI * 0.5)
		var gable := b * Transform3D(basis, Vector3(s * lot.size.x * 0.5, top, 0))
		_put(lot, facade.gable, gable, home.wall, stories.custom(lot, 4 if s > 0.0 else 5, 0, 0))
		_put(lot, &"roof_verge", gable, home.roof)
		# Fallrohre neben den vorderen Ecken
		var pipe := Vector3(s * (lot.size.x * 0.5 - 0.28), 0, lot.size.y * 0.5)
		_put(lot, &"downpipe_foot", b.translated_local(pipe), Color.WHITE)
		_put(lot, &"downpipe", b.translated_local(pipe + Vector3(0, top, 0)), Color.WHITE)
		for f in range(1, floors):
			_put(lot, &"downpipe_ext", b.translated_local(pipe + Vector3(0, top - (f - 1) * FLOOR, 0)), Color.WHITE)
	if facade.chimney:
		_put(lot, &"chimney", b * Transform3D(Basis(), Vector3(lot.size.x * 0.25, top + 1.2, -1.5)), Color.WHITE)
	_collide(b, Vector3(lot.size.x, top + 1.4, lot.size.y))


func _cafe(lot: Dictionary, b: Transform3D) -> void:
	var n := int(lot.size.x / M)
	var nd := int(lot.size.y / M)
	var front := _modules(n, &"wall_shop", 1, &"wall_shop")
	front[n / 2] = &"wall_door"
	_facade(lot, b, 0, 0.0, front, lot.color)
	_facade(lot, b, 2, 0.0, _modules(n, &"wall", 2, &"wall_window"), lot.color)
	_facade(lot, b, 1, 0.0, _modules(nd, &"wall_window", 1, &"wall_window"), lot.color)
	_facade(lot, b, 3, 0.0, _modules(nd, &"wall", 3, &"wall_window"), lot.color)
	_corners(lot, b, 1)
	for i in n:
		if front[i] != &"wall_door":
			_put(lot, &"awning", b * Transform3D(Basis(), Vector3(-lot.size.x * 0.5 + M * (i + 0.5), 0, lot.size.y * 0.5)), AWNING)
	_flat_roof(lot, b, FLOOR)
	var title := "Bean There" if lot.kind == &"cafe" else "Mesa Diner"
	var sub := "Coffee · Cake · Wi-Fi" if lot.kind == &"cafe" else "Pie · Coffee · Open 24/7"
	_sign(lot, b, Vector3(0, FLOOR + 0.75, lot.size.y * 0.5 + 0.45), tr(title), tr(sub), AWNING)
	# Zwei Tische mit Sonnenschirm vor der Tür
	for s: float in [-1.0, 1.0]:
		_put(lot, &"table_set", b * Transform3D(Basis(), Vector3(s * 3.6, 0, lot.size.y * 0.5 + 2.6)), AWNING)
	_collide(b, Vector3(lot.size.x, FLOOR + 0.6, lot.size.y))


func _shack(lot: Dictionary, b: Transform3D) -> void:
	var n := int(lot.size.x / M)
	var nd := int(lot.size.y / M)
	var front := _modules(n, &"wall_window", 1, &"wall_window")
	front[n / 2] = &"wall_door"
	_facade(lot, b, 0, 0.0, front, lot.color)
	_facade(lot, b, 2, 0.0, _modules(n, &"wall", 1, &"wall"), lot.color)
	_facade(lot, b, 1, 0.0, _modules(nd, &"wall_window", 1, &"wall_window"), lot.color)
	_facade(lot, b, 3, 0.0, _modules(nd, &"wall", 1, &"wall"), lot.color)
	_corners(lot, b, 1)
	_flat_roof(lot, b, FLOOR, lot.roof)
	_collide(b, Vector3(lot.size.x, FLOOR + 0.4, lot.size.y))


func _office(lot: Dictionary, b: Transform3D) -> void:
	var n := int(lot.size.x / M)
	var nd := int(lot.size.y / M)
	var floors: int = lot.floors
	for f in floors:
		var front := _modules(n, &"wall_office", 1, &"wall_office")
		if f == 0:
			front[n / 2] = &"wall_door"
		_facade(lot, b, 0, f * FLOOR, front, lot.color, f)
		_facade(lot, b, 2, f * FLOOR, _modules(n, &"wall_office", 1, &"wall_office"), lot.color, f)
		_facade(lot, b, 1, f * FLOOR, _modules(nd, &"wall_office", 1, &"wall_office"), lot.color, f)
		_facade(lot, b, 3, f * FLOOR, _modules(nd, &"wall_office", 1, &"wall_office"), lot.color, f)
	_corners(lot, b, floors)
	_flat_roof(lot, b, floors * FLOOR)
	_put(lot, &"roof_unit", b * Transform3D(Basis(), Vector3(lot.size.x * 0.2, floors * FLOOR + 0.2, -1.0)), Color.WHITE)
	_collide(b, Vector3(lot.size.x, floors * FLOOR + 0.4, lot.size.y))


## Halle (rows = 1) oder Fabrik (rows = 2, oben Fensterband).
func _warehouse(lot: Dictionary, b: Transform3D, rows: int) -> void:
	var n := int(lot.size.x / M)
	var nd := int(lot.size.y / M)
	for r in rows:
		var y := r * HALL_H
		var front: Array = []
		if r == 0:
			var door := maxi(0, n / 2 - 1)
			var i := 0
			while i < n:
				if i == door and i + 1 < n:
					front.append(&"hall_door")
					i += 2
				else:
					front.append(&"hall_window" if i % 3 == 1 else &"hall_wall")
					i += 1
		else:
			front = _modules(n, &"hall_window", 1, &"hall_window")
		var upper := &"hall_window" if r > 0 else &"hall_wall"
		_facade(lot, b, 0, y, front, lot.color, r)
		_facade(lot, b, 2, y, _modules(n, upper, 1, upper), lot.color, r)
		_facade(lot, b, 1, y, _modules(nd, upper, 3, &"hall_window"), lot.color, r)
		_facade(lot, b, 3, y, _modules(nd, upper, 3, &"hall_window"), lot.color, r)
	_corners(lot, b, rows, HALL_H)
	_flat_roof(lot, b, rows * HALL_H, lot.roof)
	_collide(b, Vector3(lot.size.x, rows * HALL_H + 0.4, lot.size.y))


## Flachdach: Attika aus dem Bausatz rundherum, dazwischen die Dachfläche.
func _flat_roof(lot: Dictionary, b: Transform3D, y: float, color := Palette.WHITE) -> void:
	var hw: float = lot.size.x * 0.5
	var hd: float = lot.size.y * 0.5
	for side in 4:
		var length := (hw if side % 2 == 0 else hd) * 2.0
		var out := hd if side % 2 == 0 else hw
		var basis := Basis(Vector3.UP, side * PI * 0.5)
		for i in roundi(length / M):
			_put(lot, &"parapet", b * Transform3D(basis, basis * Vector3(-length * 0.5 + M * (i + 0.5), 0, out) + Vector3(0, y, 0)), color)
	for c: Vector2 in [Vector2(hw, hd), Vector2(-hw, hd), Vector2(hw, -hd), Vector2(-hw, -hd)]:
		_put(lot, &"parapet_corner", b * Transform3D(Basis(), Vector3(c.x, y, c.y)), color)
	var deck := Shapes.box(Vector3(lot.size.x - 0.1, 0.24, lot.size.y - 0.1), color, 0.02)
	deck.transform = b * Transform3D(Basis(), Vector3(0, y + 0.08, 0))
	add_child(deck)


func _sign(lot: Dictionary, b: Transform3D, at: Vector3, title: String, sub: String, color: Color) -> void:
	_put(lot, &"signboard", b * Transform3D(Basis(), at), color, stories.custom(lot, 0, 0, 0))
	var t := Shapes.label(title, 150, color.darkened(0.35))
	t.outline_modulate = Palette.WHITE
	t.double_sided = false
	t.transform = b * Transform3D(Basis(), at + Vector3(0, 0.15, 0.12))
	add_child(t)
	var s := Shapes.label(sub, 48, Palette.INK)
	s.outline_size = 0
	s.double_sided = false
	s.transform = b * Transform3D(Basis(), at + Vector3(0, -0.36, 0.12))
	add_child(s)


# --- Industrie und Hafen ----------------------------------------------------------------

func _substation(lot: Dictionary, b: Transform3D) -> void:
	var hw: float = lot.size.x * 0.5
	var hd: float = lot.size.y * 0.5
	var gravel := Shapes.box(Vector3(lot.size.x, 0.1, lot.size.y), Color("d6d0c6"), 0.03)
	gravel.transform = b * Transform3D(Basis(), Vector3(0, 0.05, 0))
	add_child(gravel)
	# Zaun rundherum, vorn mit Tor-Lücke
	for side in 4:
		var length: float = lot.size.x if side % 2 == 0 else lot.size.y
		var out: float = hd if side % 2 == 0 else hw
		var basis := Basis(Vector3.UP, side * PI * 0.5)
		var segs := int(length / M)
		for i in segs:
			if side == 0 and (i == segs / 2 or i == segs / 2 - 1):
				continue
			var x := -length * 0.5 + M * (i + 0.5)
			_put(lot, &"fence", b * Transform3D(basis, basis * Vector3(x, 0.05, out)), Color.WHITE)
			_collide(b * Transform3D(basis, basis * Vector3(x, 0, out)), Vector3(M, 2.0, 0.1))
	# Transformatoren in zwei Reihen, dahinter Portale für die Leitungen
	for row in 2:
		for col in 3:
			var at := Vector3(-hw + 10.0 + col * 12.0, 0.1, -4.0 + row * 12.0)
			_put(lot, &"transformer", b * Transform3D(Basis(), at), Color.WHITE)
			_collide(b * Transform3D(Basis(), at), Vector3(3.6, 3.0, 2.8))
	for col in 3:
		var portal := Transform3D(Basis.from_scale(Vector3(0.6, 0.45, 0.6)), Vector3(-hw + 10.0 + col * 12.0, 0.1, -hd + 5.0))
		_put(lot, &"pylon", b * portal, Color.WHITE)
	# Schalthaus
	var house := {"size": Vector2(9, 6), "zone": lot.zone, "floors": 1, "color": Color("e5f0da"), "roof": Palette.WHITE}
	var hb := b * Transform3D(Basis(), Vector3(hw - 7.0, 0.1, -hd + 5.0))
	_shack(house, hb)
	var warn := Shapes.label(tr("DANGER · HIGH VOLTAGE"), 64, Color("c2453f"))
	warn.outline_modulate = Palette.WHITE
	warn.transform = b * Transform3D(Basis(), Vector3(-6.5, 1.3, hd + 0.08))
	add_child(warn)


func _crane(lot: Dictionary, b: Transform3D) -> void:
	_put(lot, &"crane", b, lot.color)
	for c: Vector2 in [Vector2(8, 6), Vector2(-8, 6), Vector2(8, -6), Vector2(-8, -6)]:
		_collide(b * Transform3D(Basis(), Vector3(c.x, 0, c.y)), Vector3(1.6, 22.0, 2.4))


func _containers(lot: Dictionary, b: Transform3D) -> void:
	for col in 2:
		for row in 2:
			var high := _rng.randi_range(1, 3)
			var at := Vector3(-3.25 + col * 6.5, 0, -1.4 + row * 2.8)
			for k in high:
				var c: Color = TownPlan.CONTAINERS[_rng.randi() % TownPlan.CONTAINERS.size()]
				var turn := Basis(Vector3.UP, PI if _rng.randf() < 0.5 else 0.0)
				_put(lot, &"container", b * Transform3D(turn, at + Vector3(0, k * 2.6, 0)), c)
			_collide(b * Transform3D(Basis(), at), Vector3(6.1, high * 2.6, 2.45))


## Leitungen zwischen aufeinanderfolgenden Strommasten (je Seite zwei Seile, leicht durchhängend).
func _wires(pylons: Array[Dictionary]) -> void:
	if pylons.size() < 2:
		return
	var mm_xf: Array = []
	var tips := [Vector3(-4.2, 26.0 - 6.0 - 1.3, 0), Vector3(4.2, 26.0 - 6.0 - 1.3, 0), Vector3(-2.7, 26.0 - 1.5 - 1.3, 0), Vector3(2.7, 26.0 - 1.5 - 1.3, 0)]
	for i in pylons.size() - 1:
		var a: Dictionary = pylons[i]
		var c: Dictionary = pylons[i + 1]
		var ba := Transform3D(Basis(Vector3.UP, float(a.yaw)), Vector3(a.pos.x, float(a.height) - 0.4, a.pos.y))
		var bc := Transform3D(Basis(Vector3.UP, float(c.yaw)), Vector3(c.pos.x, float(c.height) - 0.4, c.pos.y))
		for t: Vector3 in tips:
			var p0 := ba * t
			var p2 := bc * t
			var p1 := (p0 + p2) * 0.5 + Vector3(0, -2.2, 0)
			for seg: Array in [[p0, p1], [p1, p2]]:
				mm_xf.append(_stretch(seg[0], seg[1]))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, 1.0)
	box.material = Palette.mat(WIRE)
	mm.mesh = box
	mm.instance_count = mm_xf.size()
	for i in mm_xf.size():
		mm.set_instance_transform(i, mm_xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Leitungen"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Einheits-Klotz (Länge 1 entlang Z) von a nach b strecken.
static func _stretch(a: Vector3, b: Vector3) -> Transform3D:
	var d := b - a
	var z := d.normalized()
	var x := Vector3.UP.cross(z).normalized()
	if x.length() < 0.5:
		x = Vector3.RIGHT
	var y := z.cross(x)
	return Transform3D(Basis(x, y, z * d.length()), (a + b) * 0.5)


# --- Sammeln und Zeichnen ---------------------------------------------------------------

func _put(lot: Dictionary, piece: StringName, xf: Transform3D, color: Color, custom := Color(0, 0, 0, 0)) -> void:
	var key := "%s|%s" % [lot.zone, piece]
	if not _batches.has(key):
		_batches[key] = {"piece": piece, "xf": [], "color": [], "custom": []}
	_batches[key].xf.append(xf)
	_batches[key].color.append(color)
	_batches[key].custom.append(custom)


func _collide(xf: Transform3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y * 0.5
	body.add_child(col)
	body.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	add_child(body)


## Lichter zu den Lampengläsern der Bauteile, geschaltet wie das Glas selbst.
func _light_up(piece: StringName, batch: Dictionary) -> void:
	for bulb in PorchLights.bulbs(piece):
		for i in batch.xf.size():
			var xf: Transform3D = batch.xf[i]
			var times := stories.windows.cell(roundi((batch.custom[i] as Color).r), 7)
			lamps.add(xf * bulb, xf.basis.z, bulb.z, times.x, times.y)


func _commit() -> void:
	for key: String in _batches:
		var batch: Dictionary = _batches[key]
		var mesh := Kit.mesh(batch.piece)
		if mesh == null:
			push_warning("Bauteil fehlt im Bausatz: %s" % batch.piece)
			continue
		if lamps:
			_light_up(batch.piece, batch)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = Kit.is_lived_in(batch.piece)
		mm.mesh = mesh
		mm.instance_count = batch.xf.size()
		for i in batch.xf.size():
			mm.set_instance_transform(i, batch.xf[i])
			mm.set_instance_color(i, Palette.natural(batch.color[i]))
			if mm.use_custom_data:
				mm.set_instance_custom_data(i, batch.custom[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.replace("|", "_")
		mmi.multimesh = mm
		add_child(mmi)
	_batches.clear()
