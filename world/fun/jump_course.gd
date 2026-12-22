class_name JumpCourse
extends Node3D
## Park & Fly Open: der Weitsprung mit dem Van über die Rampe am Hang. Stellt Leuchtpfeile, Licht-
## schranke, Anzeigetafel, Weitenschilder und Rekordfähnchen auf und misst jeden Sprung. Zu bedienen
## gibt es nichts, man fährt einfach. Messer und Pfeile laufen auf jedem Rechner mit (alle sehen die
## Weite steigen), gemeldet wird ein Sprung nur von dem, der den Van rechnet (FunSync.report_jump).

const FILE := "jump.glb"
const MID := Vector2(70.0, 128.0)              ## Mitte der Rampe in der Karte (x, z)
const RAMP := Rect2(64.0, 119.0, 12.0, 18.0)
const LANE := Vector2(0, -1)                   ## Richtung des Absprungs
const LIP := 117.3                             ## z der Van-Mitte beim letzten Bodenkontakt
const RISE := 2.51 / 15.0                      ## Steigung der Rampe
const START := Vector2(70.0, 168.0)            ## Stelle für den vollen Anlauf (--jump)
const BOARD := Vector2(58.5, 122.0)
const GATES: Array[Vector2] = [Vector2(63.4, 137.4), Vector2(76.6, 137.4)]
const SOCK := Vector2(77.4, 119.4)             ## oben neben der Rampe, die Stützmauer endet bei z = 118
const EDGE := 7.4                              ## m neben der Mitte stehen Schilder und Fähnchen
const MARKS: Array[int] = [10, 20, 25, 30, 40, 50]
const WATCH := 85.0                            ## m um die Rampe: Weiter weg ruht die Messung
const NEAR := 130.0                            ## m bis zum Van: So weit feiert man mit
const SEEN := 170.0                            ## m, ab denen die Tafel stillsteht
const JOLT := 5.0                              ## m in einem Schritt: Er wurde versetzt, nicht gesprungen
const SHOW_FOR := 5.0                          ## s, die das Ergebnis im Bild steht
const FLAPS := 20                              ## Klappen je Zeile
const BIG_FLAPS := 8
const SLIDE := 0.35                            ## Reibung der Karosserie beim Aufsetzen: Sie rutscht, statt zu kleben
const INK_ON := Color("ffe9b8")                ## Schrift auf den Klappen
const FLAT := 1.5                              ## Winkel, bei dem Umgefahrenes aufliegt

var world: Node
var board := JumpBoard.new()                   ## Rekorde; der Host entscheidet, Gäste spiegeln
var meter := JumpMeter.new(RAMP, LANE)
var arrows := JumpArrows.new(RAMP, LANE)
var pilot := 0                                 ## wer beim Absprung am Steuer saß (Peer-ID)

var _awake := false
var _seen := Vector3.INF
var _result := {}                              ## letztes Ergebnis fürs HUD
var _result_t := 0.0
var _party_t := 0.0                            ## so lange blinkt „RECORD!“ auf der Tafel
var _lines := {}                               ## Zeile → {"flap": FlapText, "labels": Array[Label3D]}
var _arrow_lamps: Array[MeshInstance3D] = []
var _arrow_on: Array[bool] = [false, false, false, false]
var _gate_lamps: Array[MeshInstance3D] = []
var _gate_state := -1
var _flag: Node3D
var _toys: Array[Dictionary] = []              ## {"node", "toy"}: Schilder und Fähnchen kippen um
var _sock: Node3D
var _hull := BoxShape3D.new()
var _touch := PhysicsShapeQueryParameters3D.new()
var _slick := PhysicsMaterial.new()
var _look := 0.0
var _t := 0.0
var _day := -1


func _init(w: Node) -> void:
	world = w
	name = "Jump"
	_hull.size = Vector3(2.0, 1.96, 4.8)
	_touch.shape = _hull
	_touch.collision_mask = SolidBuilder.LAYER
	_slick.friction = SLIDE


func _ready() -> void:
	_build_arrows()
	_build_gates()
	_build_board()
	_build_marks()
	_refresh(true)


# --- Messen ---------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	var van: Van = world.van
	if van == null or not van.is_inside_tree():
		return
	var xf := van.global_transform
	if not meter.flying() and Vector2(xf.origin.x, xf.origin.z).distance_to(MID) > WATCH:
		if _awake:
			_awake = false
			meter.reset()
			arrows.reset()
			_grease(van, false)
			van.free_roll = false
		return
	_awake = true
	if xf.origin.distance_to(_seen) > JOLT:
		meter.reset()
		arrows.reset()
	_seen = xf.origin
	var wheels := van.wheels_down()
	var push := arrows.step(dt, xf.origin, van.speed, wheels)
	if arrows.fresh >= 0:
		Sfx.play("zap", _arrow_lamps[arrows.fresh].global_position, -8.0, 0.8 + 0.14 * arrows.hits)
	if push > 0.0 and van.simulating:
		van.apply_central_force(-van.global_basis.z * van.mass * push)
	if meter.flying() and wheels == 0 and _scrapes(van, xf):
		meter.touch(xf)
	var before := meter.phase
	var done := meter.step(dt, xf, wheels, riders())
	if meter.phase in [JumpMeter.Phase.READY, JumpMeter.Phase.AIR] and van.seats.driver() != 0:
		pilot = van.seats.driver()
	elif before == JumpMeter.Phase.IDLE:
		pilot = 0
	if before != JumpMeter.Phase.AIR and meter.flying():
		_result = {}
		Sfx.play("whoosh", xf.origin, -4.0, 0.9)
	_grease(van, meter.phase >= JumpMeter.Phase.AIR)
	van.free_roll = lets_roll(meter.phase, xf, van.speed)
	if done and van.simulating:
		world.fun.report_jump(meter.result)
	_tip_over(van, dt)


## Ohne Fahrer bremst der Van von selbst. Wer im Anlauf, auf der Rampe oder in der Luft abspringt, soll
## trotzdem seinen Sprung bekommen: Bis er gewertet ist, rollt der Van frei. Zu langsam zählt nicht.
static func lets_roll(phase: int, xf: Transform3D, speed: float) -> bool:
	return phase >= JumpMeter.Phase.AIR or speed > JumpMeter.MIN_SPEED and (phase == JumpMeter.Phase.READY or _comes(xf))


## Fährt der Van gerade auf die Rampe zu?
static func _comes(xf: Transform3D) -> bool:
	var p := xf.origin
	return absf(p.x - MID.x) < 6.0 and p.z > RAMP.position.y and p.z < START.y + 6.0 and -xf.basis.z.z < -0.6


## Glatte Karosserie nur während des Sprungs; sonst bleibt der Van beim Umkippen liegen wie gewohnt.
func _grease(van: Van, on: bool) -> void:
	var want: PhysicsMaterial = _slick if on else null
	if van.physics_material_override != want:
		van.physics_material_override = want


## Leute im Van: auf den Sitzen und hinten im Laderaum.
func riders() -> int:
	var van: Van = world.van
	var n := 0
	for b: Blob in world.blobs.values():
		if b.vehicle == van or b.is_inside_tree() and van.in_cargo(b.global_position):
			n += 1
	return n


## Dach, Seite oder Stoßstange berührt etwas Festes.
func _scrapes(van: Van, xf: Transform3D) -> bool:
	_touch.transform = xf * Transform3D(Basis(), Vector3(0, 1.05, 0))
	_touch.exclude = [van.get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(_touch, 1).is_empty()


## Passt eine gemeldete Weite zu dem, was der Host sieht? Der Van ist nie kürzer gekommen als sein Sprung.
static func believable(meters: Variant, van_at: Vector3) -> bool:
	return typeof(meters) in [TYPE_FLOAT, TYPE_INT] and absf(van_at.x - MID.x) < 40.0 and float(meters) <= LIP - van_at.z + 12.0


## Der Van fährt Schilder und Fähnchen um; sie stehen von selbst wieder auf. Jeder sieht nur seine eigenen.
func _tip_over(van: Van, dt: float) -> void:
	var v := van.linear_velocity if van.simulating else -van.global_basis.z * van.speed
	for t in _toys:
		var toy: TipToy = t.toy
		if toy.state == TipToy.STANDING and v.length() > 1.0:
			var lp := van.to_local(toy.base.origin)
			if absf(lp.x) < 1.15 and absf(lp.z) < 2.7 and absf(lp.y) < 1.5 and toy.hit(Vector2(v.x, v.z), v.length()):
				Sfx.play("boing", toy.base.origin, -8.0, 1.1)
		if toy.step(dt):
			(t.node as Node3D).transform = toy.pose()


# --- Ergebnis -------------------------------------------------------------------------------------

## Der Host hat einen Sprung gewertet: Tafel, Fähnchen und Jubel auf jedem Rechner.
func show_jump(kind: StringName, state: Dictionary) -> void:
	board.load_dict(state)
	_refresh()
	var e := board.last
	if e.is_empty():
		return
	_party_t = 7.0 if kind == &"record" else 0.0
	var van: Van = world.van
	var blob: Blob = world.local_blob
	var distance := blob.global_position.distance_to(van.global_position) if blob and van else INF
	var text := Fmt.t("%s: %.1f m") % [e.name, float(e.score)]
	if distance > NEAR:
		if kind == &"record" and world.hud:
			world.hud.toast(Fmt.t("Park & Fly record – %s") % text, UiKit.BUTTER)
		return
	_result = e.merged({"kind": kind})
	_result_t = SHOW_FOR
	match kind:
		&"record":
			Sfx.play("fanfare_big", null, -6.0)
			_banner(Fmt.t("NEW RECORD · PARK & FLY OPEN"), text, UiKit.CORAL, Milestones.Tier.HUGE)
			Fx.party([van.global_position] as Array[Vector3], 150, true)
		&"day":
			Sfx.play("fanfare", null, -7.0)
			_banner(Fmt.t("BEST OF THE DAY · PARK & FLY OPEN"), text, UiKit.MINT, Milestones.Tier.BIG)
			Fx.party([van.global_position] as Array[Vector3], 80, false)
		_:
			Sfx.play("success", null, -8.0)


func _banner(kicker: String, headline: String, color: Color, tier: int) -> void:
	if Fx.stage and is_instance_valid(Fx.stage):
		Fx.stage.overlay.banner(kicker, headline, color, tier)


## Stand aus Spielstand oder Beitritt.
func apply_board(d: Variant) -> void:
	board.load_dict(d)
	_refresh(true)


## Was das HUD zeigt: {} oder {"meters", "live", "bonus", "kind"}.
func readout() -> Dictionary:
	var van: Van = world.van
	var blob: Blob = world.local_blob
	if van == null or blob == null or blob.global_position.distance_to(van.global_position) > NEAR:
		return {}
	if meter.phase == JumpMeter.Phase.AIR and meter.airtime() > JumpMeter.MIN_AIR or meter.phase == JumpMeter.Phase.DONE:
		return {"meters": meter.distance(), "live": meter.flying(), "bonus": "", "kind": &""}
	if _result_t > 0.0 and not _result.is_empty():
		return {"meters": float(_result.score), "live": false, "bonus": bonus_text(_result), "kind": _result.kind}
	return {}


## „24.3 m + 1 flip + 1 lost colleague“, leer ohne Zugaben.
static func bonus_text(e: Dictionary) -> String:
	var parts: Array[String] = []
	var flips := int(e.get("flips", 0))
	var lost := int(e.get("lost", 0))
	if flips > 0:
		parts.append(Fmt.t("1 flip") if flips == 1 else Fmt.t("%d flips") % flips)
	if lost > 0:
		parts.append(Fmt.t("1 lost colleague") if lost == 1 else Fmt.t("%d lost colleagues") % lost)
	return "" if parts.is_empty() else Fmt.t("%.1f m") % float(e.meters) + " + " + " + ".join(parts)


# --- Anzeige --------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	_t += dt
	_result_t = maxf(_result_t - dt, 0.0)
	_party_t = maxf(_party_t - dt, 0.0)
	_look -= dt
	if _look <= 0.0:
		_look = 0.5
		var cam := get_viewport().get_camera_3d()
		visible = cam == null or cam.global_position.distance_to(_at(MID)) < SEEN
		var dn: Variant = world.get("day_night")
		if dn and int(dn.clock.day) != _day:
			_refresh()
	if not visible:
		return
	_show_big()
	for id: StringName in _lines:
		var line: Dictionary = _lines[id]
		if (line.flap as FlapText).step(dt):
			_write(id)
	_show_lamps()
	if _sock:
		_sock.rotation = Vector3(0.0, 0.5 + sin(_t * 0.5) * 0.35, -0.18 + sin(_t * 2.3) * 0.07)
	if _flag:
		(_flag.get_node("FlagCloth") as Node3D).rotation.y = 0.5 + sin(_t * 1.7) * 0.22


func _show_big() -> void:
	var flap: FlapText = _lines.big.flap
	if meter.phase >= JumpMeter.Phase.AIR:
		var live := _big(meter.distance())
		if flap.text() != live:
			flap.set_text(live, true)
			_write(&"big")
	elif _party_t > 0.0 and int(_party_t * 1.4) % 2 == 0:
		flap.set_text(Fmt.t("RECORD!"))
	else:
		flap.set_text(_big(float(board.last.score)) if not board.last.is_empty() else Fmt.t("FLY VAN!"))


static func _big(meters: float) -> String:
	return "%6.1f M" % meters


## Zeile der Tafel mit genau FLAPS Zeichen: „RECORD MARCO   34.3M“.
static func board_line(title: String, e: Dictionary) -> String:
	if e.is_empty():
		return title.left(6).rpad(7) + "-".repeat(5)
	return title.left(6).rpad(7) + String(e.name).to_upper().left(7).rpad(7) + ("%5.1fM" % float(e.score)).right(6)


func _refresh(instant := false) -> void:
	if _lines.is_empty():
		return
	var dn: Variant = world.get("day_night")
	_day = int(dn.clock.day) if dn else 0
	var today := board.today if int(board.today.get("day", -1)) == _day else {}
	var top: Dictionary = board.best[0] if not board.best.is_empty() else {}
	var texts := {&"last": board_line(Fmt.t("LAST"), board.last), &"today": board_line(Fmt.t("TODAY"), today), &"record": board_line(Fmt.t("RECORD"), top)}
	var turned := false
	for id: StringName in texts:
		var flap: FlapText = _lines[id].flap
		flap.set_text(texts[id], instant)
		turned = turned or flap.busy()
		_write(id)
	if turned:
		Sfx.play("flap", _at(BOARD) + Vector3.UP * 4.5, -4.0, 1.3)
	_place_flag(float(top.get("meters", 0.0)))


func _write(id: StringName) -> void:
	var line: Dictionary = _lines[id]
	for l: Label3D in line.labels:
		l.text = (line.flap as FlapText).text()


## Pfeile laufen als Lauflicht, solange der Van anfährt; gezündete bleiben hell. Die Schranke wird grün.
func _show_lamps() -> void:
	var van: Van = world.van
	var coming := _awake and van != null and _comes(van.global_transform)
	for i in _arrow_lamps.size():
		var on := arrows.lit[i] or coming and arrows.hits == 0 and int(_t * 7.0) % 4 == i
		if on != _arrow_on[i]:
			_arrow_on[i] = on
			_arrow_lamps[i].material_override = _glow(UiKit.BUTTER, 3.2) if on else null
	var state := 1 if coming or meter.phase != JumpMeter.Phase.IDLE else 0
	if state != _gate_state:
		_gate_state = state
		for lamp in _gate_lamps:
			lamp.material_override = _glow(UiKit.MINT if state == 1 else UiKit.CORAL, 2.4)


static var _glows := {}

static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	if not _glows.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = Palette.natural(color)
		m.emission_enabled = true
		m.emission = Palette.natural(color)
		m.emission_energy_multiplier = energy
		m.roughness = 0.4
		_glows[color] = m
	return _glows[color]


# --- Aufstellen -----------------------------------------------------------------------------------

func _at(p: Vector2) -> Vector3:
	return Vector3(p.x, world.valley.height(p.x, p.y), p.y)


func _model(id: StringName, xf: Transform3D) -> MeshInstance3D:
	var m := ModelShelf.take(FILE, id)
	m.transform = xf
	add_child(m)
	return m


func _solid(parts: Array) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = SolidBuilder.LAYER
	body.collision_mask = 0
	for box: Array in parts:
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		c.shape = shape
		c.position = box[0]
		body.add_child(c)
	add_child(body)


## Vier Leuchtpfeile auf der Rampe.
func _build_arrows() -> void:
	var foot := _at(MID)
	for s in JumpArrows.SPOTS:
		var z := RAMP.end.y - s
		var at := Vector3(MID.x, foot.y + 0.04 + (9.0 - (z - MID.y)) * RISE, z)
		var arrow := _model(&"JumpArrow", Transform3D(Basis(Vector3.RIGHT, atan(RISE)), at))
		_arrow_lamps.append(arrow.get_node("ArrowLamp"))


func _build_gates() -> void:
	var boxes := []
	for p in GATES:
		var at := _at(p)
		_gate_lamps.append(_model(&"JumpGate", Transform3D(Basis(), at)).get_node("GateLamp"))
		boxes.append([at + Vector3(0, 0.7, 0), Vector3(0.3, 1.4, 0.3)])
	_solid(boxes)


func _build_board() -> void:
	var at := _at(BOARD)
	var m := _model(&"JumpBoard", Transform3D(Basis(), at))
	var places: Dictionary = (m.get_meta("extras", {}) as Dictionary).get("texts", {})
	for side: float in [0.0, PI]:
		var back := Node3D.new()
		back.rotation.y = side
		m.add_child(back)
		for id: String in places:
			var p: Array = places[id]
			var l := Shapes.label("", 96, INK_ON)
			l.outline_size = 0
			l.double_sided = false
			l.shaded = false
			l.position = Vector3(p[0], p[1], p[2])
			l.rotation = Vector3(p[4], p[3], 0)
			l.visibility_range_end = SEEN
			back.add_child(l)
			if id == "head":
				l.font = UiKit.font(&"title")
				l.text = Fmt.t("PARK & FLY OPEN")
				l.modulate = UiKit.CREAM
				SlotMachineVisual.fit(l, p[5], p[6])
				continue
			var count := BIG_FLAPS if id == "big" else FLAPS
			_print_on_flaps(l, float(p[5]) / count, float(p[6]))
			if not _lines.has(StringName(id)):
				_lines[StringName(id)] = {"flap": FlapText.new(count), "labels": []}
			_lines[StringName(id)].labels.append(l)
	_solid([[at + Vector3(-2.55, 1.7, 0), Vector3(0.4, 3.4, 0.4)], [at + Vector3(2.55, 1.7, 0), Vector3(0.4, 3.4, 0.4)],
		[at + Vector3(0, 5.1, 0), Vector3(7.0, 3.6, 0.45)]])
	var lamps: Variant = world.get("lamps")
	if lamps:
		for z: float in [1.0, -1.0]:
			lamps.add(at + Vector3(0, 3.4, z * 1.2), Vector3(0, 0, z), 0.5, PorchLights.ON, PorchLights.OFF)


## Schriftgröße nach der Klappenhöhe, Abstand der Zeichen genau eine Klappe.
static func _print_on_flaps(l: Label3D, flap_width: float, flap_height: float) -> void:
	var mono: FontVariation = (UiKit.font(&"mono") as FontVariation).duplicate()
	l.pixel_size = flap_height * 0.92 / l.font_size
	var advance := mono.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	mono.spacing_glyph = roundi(flap_width / l.pixel_size - advance)
	l.font = mono


## Weitenschilder links und rechts der Landebahn, der Windsack und das Rekordfähnchen.
func _build_marks() -> void:
	for m in MARKS:
		for side: float in [-1.0, 1.0]:
			var p := Vector2(MID.x + side * EDGE, LIP - m)
			if _on_road(p):
				continue
			var sign_post := _model(&"JumpMark", Transform3D(Basis(), _at(p)))
			_can_tip(sign_post)
			var place: Array = (sign_post.get_meta("extras", {}) as Dictionary).texts.meters
			for turn: float in [0.0, PI]:
				var l := Shapes.label(Fmt.t("%d m") % m, 64, Palette.INK)
				l.font = UiKit.font(&"title")
				l.outline_size = 0
				l.double_sided = false
				l.shaded = true
				l.basis = Basis(Vector3.UP, turn)
				l.position = l.basis * Vector3(place[0], place[1], place[2])
				l.visibility_range_end = 70.0
				SlotMachineVisual.fit(l, place[5], place[6])
				sign_post.add_child(l)
	_sock = _model(&"JumpSock", Transform3D(Basis(), _at(SOCK))).get_node("SockCloth")
	_solid([[_at(SOCK) + Vector3(0, 2.2, 0), Vector3(0.2, 4.4, 0.2)]])


func _on_road(p: Vector2) -> bool:
	return world.valley.roads.on_patch(p, 0.8)


func _can_tip(node: MeshInstance3D) -> void:
	_toys.append({"node": node, "toy": TipToy.new(node.transform, 0.1, FLAT)})


## Fähnchen dorthin, wo der beste Sprung aufkam; auf der Querstraße weicht es an deren Rand aus.
func _place_flag(meters: float) -> void:
	if meters <= 0.0:
		return
	var p := Vector2(MID.x - EDGE + 0.7, LIP - meters)
	for i in 24:
		var off := (i + 1) / 2 * (0.5 if i % 2 == 1 else -0.5)
		if not _on_road(p + Vector2(0, off)):
			p.y += off
			break
	if _flag == null:
		_flag = _model(&"JumpFlag", Transform3D(Basis(), _at(p)))
		_can_tip(_flag)
	else:
		for t in _toys:
			if t.node == _flag:
				t.toy = TipToy.new(Transform3D(Basis(), _at(p)), 0.1, FLAT)
		_flag.transform = Transform3D(Basis(), _at(p))
