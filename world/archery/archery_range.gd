class_name ArcheryRange
extends Node3D
## „Moving Targets“ am See: Stand, Bögen, laufende Ziele, Boje, Fahne, Anzeigetafel und alles, was
## herumsteht. Der Knoten liegt in den Koordinaten des Schießstands (Schütze bei 0, geschossen wird nach
## −Z, rechts ist +X), in denen auch die Regeln rechnen. Zeigt nur; entschieden wird in ArcherySync.

const ROWS := 5
const FLAPS := 20                              ## Klappen je Zeile der Tafel
const SEEN := 230.0                            ## m, ab denen hier alles stillsteht
const LETTERS := 60.0                          ## so weit sind kleine Schilder zu lesen
const BOARD := Vector3(7.7, 0.0, -5.4)
const FLAG := Vector3(7.9, 0.0, -17.6)            ## neben allen Schusslinien
const SPOTS := [[-3.0, -9.4], [3.7, -17.2], [-4.8, -27.0], [0.8, -27.0]]   ## x, z der Strahler vor den Laufwegen
const RACK := Vector3(-2.75, 0.06, 1.35)
const GATE := 7.1                              ## z des Tors zwischen Parkplatz und Stand
const ROOF_SLOPE := 0.1178                     ## Neigung des Blechdachs (rad)
const STEP_T := 0.045                          ## s je Stück beim Abtasten der Flugbahn
const INK_ON := Color("ffe9b8")                ## Schrift auf den Klappen
## Was einen Pfeil aufhält: Bauten und Van, Mitspieler, Gegenstände
const BLOCKS := 1 | 2 | 4 | 8

static var _skin: TriangleMesh                   ## Körper der Blobs, für Pfeile an Freunden

var world: Node
var targets: Array[ArcheryTarget] = []
var _lines: Array[Dictionary] = []             ## {"flap", "label"}
var _cloth: Array[Node3D] = []
var _bows: Array[MeshInstance3D] = []
var _lamp: MeshInstance3D
var _arrows: Array[ArrowView] = []
var _look := 0.0
var _t := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Range"
	transform = frame()


## Lage des Schießstands in der Welt.
static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), TownPlan.ARCHERY)


func _ready() -> void:
	_build_stand()
	_build_field()
	_build_board()
	_build_scenery()
	for i in TargetWalk.count():
		var t := ArcheryTarget.new(i)
		add_child(t)
		targets.append(t)
	_lamp = targets[TargetWalk.BUOY].model.get_node("BuoyLamp")


# --- Bild für Bild --------------------------------------------------------------------------------

## Alles auf die Uhr des Spiels stellen.
func show_clock(play: ArcheryRound, dt: float) -> void:
	_t += dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.4
		var cam := get_viewport().get_camera_3d()
		visible = cam == null or cam.global_position.distance_to(global_position) < SEEN
	if not visible:
		return
	for t in targets:
		if t.show_at(play.salt, play.clock, dt) and _near(50.0):
			Sfx.play("flap", t.global_position, -13.0, 1.5)
			Sfx.play("squeak", t.global_position, -15.0, 1.3 - 0.15 * t.index)
	_wave(play.wind.at(play.clock))
	for line in _lines:
		if (line.flap as FlapText).step(dt):
			(line.label as Label3D).text = (line.flap as FlapText).text()
	_lamp.visible = fmod(_t, 1.6) < 0.8


func _near(distance: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_to(global_position) < distance


## Die Fahne dreht sich in den Wind, hängt bei Flaute und knattert bei Böen.
func _wave(wind: Vector2) -> void:
	var power := clampf(wind.length() / RangeWind.STRONG, 0.0, 1.0)
	_cloth[0].rotation.y = lerp_angle(_cloth[0].rotation.y, atan2(-wind.y, wind.x), 0.06)
	var sag := lerpf(0.36, 0.015, sqrt(power))
	for k in _cloth.size():
		var flutter := sin(_t * lerpf(2.2, 11.0, power) - k * 1.1) * lerpf(0.05, 0.24, power) * (0.3 + k * 0.2)
		if k == 0:
			_cloth[0].rotation.z = -sag * 1.6
		else:
			_cloth[k].rotation = Vector3(0.0, flutter, -sag)


# --- Tafel ----------------------------------------------------------------------------------------

func show_rows(rows: Array[String], instant := false) -> void:
	var turned := false
	for i in _lines.size():
		var flap: FlapText = _lines[i].flap
		flap.set_text(rows[i] if i < rows.size() else "", instant)
		turned = turned or flap.busy()
		if instant:
			(_lines[i].label as Label3D).text = flap.text()
	if turned and _near(60.0):
		Sfx.play("flap", to_global(BOARD + Vector3.UP * 2.4), -6.0, 1.25)


## Die fünf Zeilen der Tafel. who: Peer → Name.
static func rows(play: ArcheryRound, book: ArcheryBoard, who: Callable) -> Array[String]:
	var out: Array[String] = []
	var s := play.state
	match s.phase:
		MatchState.Phase.PLAY:
			out.append(_wide(Fmt.t("ROUND %d") % mini(s.round_no, ArcheryRound.ROUNDS), Fmt.t("WIND %.1f") % play.wind.base.length()))
			for p in s.players:
				out.append(_wide(("+" if s.is_turn(p) else " ") + _short(who.call(p)), str(s.score(p))))
		MatchState.Phase.OVER:
			out.append(Fmt.t("FINAL SCORE"))
			var order := s.players.duplicate()
			order.sort_custom(func(a: int, b: int) -> bool: return s.score(a) > s.score(b))
			for p: int in order:
				out.append(_wide(("+" if s.winners.has(p) else " ") + _short(who.call(p)), str(s.score(p))))
		_:
			if s.players.is_empty():
				out.append(Fmt.t("BEST QUARTERS"))
				for i in ROWS - 1:
					out.append(_wide("%d %s" % [i + 1, _short(book.best[i].name)], str(int(book.best[i].score))) if i < book.best.size() else "%d ------" % (i + 1))
			else:
				out.append(_wide(Fmt.t("PRACTICE"), Fmt.t("WIND %.1f") % play.wind.base.length()))
				for p in s.players:
					out.append(" " + _short(who.call(p)))
	return out


static func _short(who: String) -> String:
	return who.to_upper().left(12)


static func _wide(left: String, right: String) -> String:
	return left.left(FLAPS - right.length() - 1).rpad(FLAPS - right.length()) + right


## So viele Bögen hängen noch am Ständer.
func show_bows(left: int) -> void:
	for i in _bows.size():
		_bows[i].visible = i < left


# --- Pfeile ---------------------------------------------------------------------------------------

func launch(view: ArrowView) -> void:
	add_child(view)
	_arrows.append(view)
	view.tree_exiting.connect(func() -> void:
		if view.is_queued_for_deletion():
			_arrows.erase(view))


## Klebenden Pfeil dorthin hängen, wo der Host ihn sieht. false = die Stelle gibt es nicht mehr.
func hang(view: ArrowView, hit: Dictionary, fresh := true) -> bool:
	var dir: Vector3 = hit.get("dir", Vector3.FORWARD)
	match hit.on:
		&"target":
			var t := targets[int(hit.i)]
			var spin := Basis(Vector3.UP, -TargetWalk.yaw(t.index))
			view.stick(t.model, t.spot(hit.at), spin * dir, fresh)
		&"blob":
			var b: Variant = world.blobs.get(int(hit.to))
			if not is_instance_valid(b) or (b as Blob).visual == null or (b as Blob).visual.model == null:
				return false
			var blob := b as Blob
			var pivot := blob.visual.model.pivot
			var spot := (hit.at as Vector3) / BlobVisual.SIZE
			if fresh:                              # beim Zielen steht der Körper seitlich
				spot = pivot.global_transform.affine_inverse() * (blob.global_transform * (hit.at as Vector3))
				dir = (pivot.global_basis.inverse() * blob.global_basis * dir).normalized()
			view.stick(pivot, blob_skin(pivot, spot, dir), dir, fresh)
			blob.visual.model.set_shadow_only(blob.visual._first_person)
		&"van":
			view.stick(world.van, hit.at, dir, fresh)
		&"prop":
			var p: Prop = world.prop(int(hit.to))
			if p == null:
				return false
			view.stick(p, hit.at, dir, fresh)
		_:
			view.stick(self, hit.at, dir, fresh)
	_trim()
	return true


## Die Kollision ist weiter als der Körper: Stelle auf der Haut, die der Pfeil von at aus erreicht.
static func blob_skin(pivot: Node3D, at: Vector3, dir: Vector3) -> Vector3:
	var body := pivot.get_node_or_null(^"Body") as MeshInstance3D
	if body == null:
		return at
	if _skin == null:
		_skin = body.mesh.generate_triangle_mesh()
	var back := body.transform.affine_inverse()
	for aim: Vector3 in [dir, Vector3(-at.x, 0.0, -at.z)]:         # streift er vorbei, rückt er zur Mitte
		var way := (back.basis * aim).normalized()
		var hit := _skin.intersect_ray(back * at - way * 0.1, way)
		if not hit.is_empty():
			return body.transform * (hit.position as Vector3)
	return at

## Nur die letzten Pfeile bleiben, die ältesten fallen ab.
func _trim() -> void:
	_arrows = _arrows.filter(func(a: Variant) -> bool: return is_instance_valid(a))
	var stuck := _arrows.filter(func(a: ArrowView) -> bool: return a.mode == ArrowView.Mode.STUCK)
	for i in stuck.size() - ArcheryRound.KEEP:
		(stuck[i] as ArrowView).fall()


## Vor einer neuen Partie: Die Scheiben sind wieder leer.
func clear_targets() -> void:
	for a: Variant in _arrows:
		if is_instance_valid(a) and (a as ArrowView).mode == ArrowView.Mode.STUCK and (a as ArrowView).hit.on == &"target":
			(a as ArrowView).fall()


func stuck_count() -> int:
	var n := 0
	for a: Variant in _arrows:
		if is_instance_valid(a) and (a as ArrowView).mode == ArrowView.Mode.STUCK:
			n += 1
	return n


func clear_arrows() -> void:
	for a: Variant in _arrows:
		if is_instance_valid(a):
			(a as ArrowView).queue_free()
	_arrows.clear()


## Was dem Pfeil in den Weg kommt, Ziele ausgenommen: {} oder {"t", "on", "to", "at", "dir"}. Gelände und
## Wasser kommen aus der Karte, denn ihre Kollision gibt es nur in der Nähe der eigenen Kamera.
func obstacle(shot: Dictionary, shooter: Blob) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = BLOCKS
	if shooter:
		q.exclude = [shooter.get_rid()]
	var frame_now := global_transform
	var a := frame_now * ArrowFlight.at(shot, 0.0)
	var t := 0.0
	while t < ArrowFlight.MAX_TIME:
		var next := minf(t + STEP_T, ArrowFlight.MAX_TIME)
		var b := frame_now * ArrowFlight.at(shot, next)
		q.from = a
		q.to = b
		var hit := space.intersect_ray(q)
		var ground: float = world.valley.height(b.x, b.z)
		var floor_y := maxf(ground, ValleyLayout.WATER_LEVEL)
		if b.y < floor_y and (hit.is_empty() or (hit.position as Vector3).y < floor_y):
			var share := clampf((a.y - floor_y) / maxf(a.y - b.y, 0.001), 0.0, 1.0)
			var at := a.lerp(b, share)
			at.y = floor_y
			return {"t": t + (next - t) * share, "on": &"world" if ground > ValleyLayout.WATER_LEVEL else &"water",
				"at": frame_now.affine_inverse() * at, "dir": ArrowFlight.velocity(shot, next).normalized()}
		if not hit.is_empty():
			var share := a.distance_to(hit.position) / maxf(a.distance_to(b), 0.001)
			var out := {"t": t + (next - t) * share}
			out.merge(_landing(hit, (frame_now.basis * ArrowFlight.velocity(shot, next)).normalized()))
			return out
		a = b
		t = next
	return {}


## Treffer in der Welt → woran er klebt, in dessen Koordinaten.
func _landing(hit: Dictionary, dir: Vector3) -> Dictionary:
	var n: Node = hit.collider
	while n and not (n is Blob or n is Prop or n is Van):
		n = n.get_parent()
	var on := n as Node3D if n else self as Node3D
	var back := on.global_transform.affine_inverse()
	var out := {"on": &"world", "at": back * (hit.position as Vector3), "dir": (back.basis * dir).normalized()}
	if n is Blob:
		out.on = &"blob"
		out.to = (n as Blob).peer_id
	elif n is Prop:
		out.on = &"prop"
		out.to = (n as Prop).item.uid
	elif n is Van:
		out.on = &"van"
	return out


## Punkte steigen über dem Treffer auf.
func pop_points(at: Vector3, points: int, ring: int) -> void:
	var l := Shapes.label("+%d" % points, 96, UiKit.BUTTER if ring == TargetWalk.RINGS else UiKit.PAPER)
	l.font = UiKit.font(&"title")
	l.outline_size = 26
	l.outline_modulate = UiKit.INK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0009 if ring == TargetWalk.RINGS else 0.0007
	l.no_depth_test = true
	l.position = at
	add_child(l)
	var way := create_tween().set_parallel()
	way.tween_property(l, ^"position:y", at.y + 1.5, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	way.tween_property(l, ^"modulate:a", 0.0, 0.5).set_delay(1.0)
	way.tween_property(l, ^"outline_modulate:a", 0.0, 0.5).set_delay(1.0)
	way.chain().tween_callback(l.queue_free)


## Ringe auf dem Wasser, wo ein Pfeil eintaucht.
func splash(at: Vector3) -> void:
	Sfx.play("gulp", to_global(at), -6.0, 1.3)
	for k in 3:
		var ring := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.9
		mesh.outer_radius = 1.0
		mesh.rings = 24
		mesh.ring_segments = 6
		ring.mesh = mesh
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 1, 1, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = m
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.scale = Vector3(0.05, 0.05, 0.05)
		ring.position = at + Vector3.UP * 0.02
		add_child(ring)
		var big := 0.7 + 0.45 * k
		var way := create_tween().set_parallel()
		way.tween_property(ring, ^"scale", Vector3(big, 0.12, big), 1.3).set_delay(k * 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		way.tween_property(m, ^"albedo_color:a", 0.0, 1.0).set_delay(0.3 + k * 0.16)
		way.chain().tween_callback(ring.queue_free)


# --- Aufbauen -------------------------------------------------------------------------------------

func _put(id: StringName, at: Vector3, yaw := 0.0) -> MeshInstance3D:
	var m := ModelShelf.take(BowRig.FILE, id)
	m.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(m)
	return m


static func texts_of(m: MeshInstance3D) -> Dictionary:
	return (m.get_meta("extras", {}) as Dictionary).get("texts", {})


## Schrift an eine Stelle aus den Modelldaten: [x, y, z, Drehung, Neigung, Breite, Höhe]. text gibt die
## längste Fassung vor, nach der sich die Größe richtet.
static func lettering(on: Node3D, place: Array, text: String, kind: StringName, color: Color, far := LETTERS) -> Label3D:
	var l := Shapes.label(text, 64, color)
	l.font = UiKit.font(kind)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.position = Vector3(place[0], place[1], place[2])
	l.rotation = Vector3(place[4], place[3], 0)
	l.visibility_range_end = far
	SlotMachineVisual.fit(l, place[5], place[6])
	on.add_child(l)
	return l


## Kisten [Mitte, Größe, Drehung um x?] als ein fester Körper.
func _solid(parts: Array, at := Transform3D()) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = SolidBuilder.LAYER
	body.collision_mask = 0
	body.transform = at
	for box: Array in parts:
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		c.shape = shape
		c.position = box[0]
		if box.size() > 2:
			c.rotation.x = box[2]
		body.add_child(c)
	add_child(body)


func _build_stand() -> void:
	var stand := _put(&"Stand", Vector3.ZERO)
	var t := texts_of(stand)
	lettering(stand, t.name, Fmt.t("MISS FAST. LEARN FAST."), &"title", UiKit.CREAM, 160.0)
	lettering(stand, t.pivot, Fmt.t("DAYS SINCE LAST PIVOT"), &"bold", UiKit.CREAM)
	lettering(stand, t.days, "0", &"title", INK_ON)
	lettering(stand, t.cups, Fmt.t("PARTICIPATION"), &"bold", Palette.INK)
	_glass(stand.get_node("StandBulbs"))
	var parts := [[Vector3(0, 0.03, 1.92), Vector3(9.1, 0.06, 5.28)], [Vector3(-0.75, 0.41, -0.62), Vector3(7.0, 0.83, 0.3)],
		[Vector3(0, 2.9, 1.95), Vector3(10.1, 0.08, 5.7), ROOF_SLOPE], [Vector3(-3.0, 0.27, 4.05), Vector3(2.3, 0.52, 0.42)],
		[Vector3(0, 3.02, 4.86), Vector3(3.1, 0.74, 0.1)]]
	for s: float in [-1.0, 1.0]:
		parts.append([Vector3(s * 2.98, 1.22, 4.37), Vector3(2.86, 2.44, 0.14)])
		parts.append([Vector3(s * 4.35, 1.5, -0.45), Vector3(0.16, 3.0, 0.16)])
		parts.append([Vector3(s * 4.35, 1.3, 2.0), Vector3(0.14, 2.6, 0.14)])
		parts.append([Vector3(s * 4.35, 0.5, 3.18), Vector3(0.1, 1.0, 2.3)])
	_solid(parts)
	var rack := _put(&"BowRack", RACK, 0.42)
	lettering(rack, texts_of(rack).rack, Fmt.t("TAKE A BOW"), &"title", UiKit.CREAM)
	for spot: Array in ((rack.get_meta("extras") as Dictionary).bows as Dictionary).values():
		var bow := ModelShelf.take(BowRig.FILE, &"Bow")
		bow.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, 0.06), Vector3(spot[0], spot[1], spot[2]))
		rack.add_child(bow)
		_bows.append(bow)
	add_child(BowRackSpot.new(world, rack.transform))
	_put(&"Quiver", Vector3(0.95, 0.06, -0.28))
	_solid([[Vector3(0.95, 0.33, -0.28), Vector3(0.28, 0.6, 0.28)]])
	var quiver := Vector3(0.95, 0.06, -0.28)
	for k in 7:
		var a := TAU * k / 7.0
		var lean := Basis(Vector3(cos(a), 0, sin(a)), 0.13) * Basis(Vector3.RIGHT, -PI * 0.5)
		_loose_arrow(Transform3D(lean, quiver + Vector3(sin(a) * 0.05, 0.10 + 0.05 * (k % 3), -cos(a) * 0.05)))
	var lamps: Variant = world.get("lamps")
	if lamps:
		for x: float in [-2.6, 0.0, 2.6]:
			lamps.add(to_global(Vector3(x, 2.55, 0.4)), global_basis * Vector3.BACK, 0.5, PorchLights.ON, PorchLights.OFF)


## Birnen und Strahler leuchten nur nachts.
func _glass(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		if m.get_active_material(i) in [ModelLib.material("light"), ModelLib.material("home_bulb")]:
			m.set_surface_override_material(i, PorchLights.glass())


func _loose_arrow(xf: Transform3D) -> void:
	var a := ModelShelf.take(BowRig.FILE, &"Arrow")
	a.transform = xf
	add_child(a)


## Stege unter den Laufwegen, Strohballen an den Enden, die Fahne.
func _build_field() -> void:
	for i in TargetWalk.BUOY:
		var at := TargetWalk.HOMES[i]
		var model := ModelShelf.take(BowRig.FILE, StringName("Target%d" % i))
		at.y -= float((model.get_meta("extras") as Dictionary).feet)
		model.free()
		var walk := _put(StringName("Walk%d" % i), at)
		lettering(walk, texts_of(walk).distance, Fmt.t("%d m") % TargetWalk.DISTANCE[i], &"title", Palette.INK, 90.0)
		var box := walk.get_aabb()
		_solid([[at + Vector3(0, -0.06, 0), Vector3(box.size.x, 0.12, 0.9)]])
	for spot: Array in [[Vector3(-7.1, 0, -12.6), 0.3], [Vector3(-8.6, 0, -10.7), 1.2], [Vector3(8.9, 0, -20.6), -0.35]]:
		var at := _ground(spot[0])
		_put(&"Bales", at, spot[1])
		_solid([[Vector3(0, 0.22, 0), Vector3(2.0, 0.44, 0.52)], [Vector3(0.03, 0.66, 0), Vector3(0.95, 0.44, 0.5)]], Transform3D(Basis(Vector3.UP, spot[1]), at))
	var lamps: Variant = world.get("lamps")
	for spot: Array in SPOTS:
		var at := _ground(Vector3(spot[0], 0, spot[1]))
		_glass(_put(&"Spot", at))
		if lamps:
			lamps.add(to_global(at + Vector3(0, 0.75, -0.9)), global_basis * Vector3.FORWARD, 0.5, PorchLights.ON, PorchLights.OFF)
	var flag := _put(&"Flag", _ground(FLAG))
	var part: Node3D = flag
	for k in 5:
		part = part.get_node("Cloth%d" % k)
		_cloth.append(part)
	_solid([[_ground(FLAG) + Vector3(0, 1.8, 0), Vector3(0.09, 3.6, 0.09)]])


func _build_board() -> void:
	var yaw := -0.72
	var m := _put(&"Board", BOARD, yaw)
	var t := texts_of(m)
	lettering(m, t.head, Fmt.t("MOVING TARGETS"), &"title", UiKit.CREAM, 120.0)
	for i in ROWS:
		var place: Array = t["row%d" % i]
		var l := Shapes.label("", 96, INK_ON)
		l.outline_size = 0
		l.double_sided = false
		l.shaded = false
		l.position = Vector3(place[0], place[1], place[2])
		l.visibility_range_end = 120.0
		m.add_child(l)
		JumpCourse._print_on_flaps(l, float(place[5]) / FLAPS, float(place[6]))
		_lines.append({"flap": FlapText.new(FLAPS), "label": l})
	_glass(m)
	_solid([[Vector3(0, 2.4, 0), Vector3(4.9, 2.9, 0.3)], [Vector3(-2.42, 0.6, 0), Vector3(0.3, 1.2, 0.3)], [Vector3(2.42, 0.6, 0), Vector3(0.3, 1.2, 0.3)],
		[Vector3(0, 4.15, 0), Vector3(5.1, 0.6, 0.25)]], Transform3D(Basis(Vector3.UP, yaw), BOARD))
	var lamps: Variant = world.get("lamps")
	if lamps:
		for x: float in [-1.4, 1.4]:
			lamps.add(m.global_transform * Vector3(x, 4.5, 0.6), m.global_basis * Vector3.BACK, 0.5, PorchLights.ON, PorchLights.OFF)


## Tor, Zaun zum Parkplatz und das Ziel im Ruhestand.
func _build_scenery() -> void:
	var gate := _put(&"Arch", Vector3(0, 0, GATE))
	var t := texts_of(gate)
	lettering(gate, t.name, Fmt.t("MOVING TARGETS"), &"title", UiKit.CREAM, 200.0)
	lettering(gate, t.sub, Fmt.t("Archery · Est. last quarter"), &"bold", UiKit.CREAM, 90.0)
	_solid([[Vector3(-2.3, 1.7, GATE), Vector3(0.32, 3.4, 0.32)], [Vector3(2.3, 1.7, GATE), Vector3(0.32, 3.4, 0.32)], [Vector3(0, 3.36, GATE), Vector3(4.24, 0.92, 0.12)]])
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var x := s * (2.5 + k * 2.0) + (0.0 if s > 0.0 else -2.0)
			_put(&"Fence", Vector3(x, 0, GATE))
		_solid([[Vector3(s * 6.5, 0.45, GATE), Vector3(8.0, 0.9, 0.12)]])
	for k in 5:                                    # am Feldrand entlang zum Wasser, links bleibt es offen
		_put(&"Fence", Vector3(10.5, 0, GATE - k * 2.0), PI * 0.5)
	_solid([[Vector3(10.5, 0.45, GATE - 5.0), Vector3(0.12, 0.9, 10.0)]])
	var rest_at := _ground(Vector3(-7.4, 0, -5.6))
	var rest := _put(&"Retired", rest_at, 0.75)
	t = texts_of(rest)
	lettering(rest, t.kpi, Fmt.t("PAGE VIEWS"), &"title", Palette.INK)
	lettering(rest, t.note, Fmt.t("Retired. Please aim elsewhere."), &"bold", Palette.INK)
	_solid([[Vector3(0, 0.5, 0.1), Vector3(1.15, 1.0, 1.5)]], Transform3D(Basis(Vector3.UP, 0.75), rest_at))
	# Verirrte Pfeile: auf dem Dach, am Tor und im Schild des Ruheständlers
	for a: Array in [[Vector3(-3.4, 2.96, 1.2), Vector3(0.25, -1, 0.2)], [Vector3(1.9, 2.86, 2.9), Vector3(-0.2, -1, 0.35)],
			[Vector3(-1.1, 3.52, GATE + 0.075), Vector3(0.12, 0.1, -1)]]:
		_loose_arrow(Transform3D(Basis.looking_at((a[1] as Vector3).normalized(), Vector3.UP), a[0]))


## Stelle auf dem Gelände (Koordinaten des Schießstands).
func _ground(at: Vector3) -> Vector3:
	var p := frame() * at
	return Vector3(at.x, world.valley.height(p.x, p.z) - TownPlan.ARCHERY.y, at.z)
