class_name PowerStationSigns
extends Node3D
## Schriften am und im Kraftwerk: Schilder, Aufschriften der Instrumente, Graffiti der Ruine, Firmenlogo.
## Alles Label3D über tr(); die Breiten lassen 30 % Luft für Übersetzungen.

const SEE := {&"far": 220.0, &"yard": 70.0, &"room": 26.0, &"near": 12.0}
const INK := Color("2b2a31")
const CREAM := Color("f1e7cd")
const EAST := PI * 0.5                      ## Schrift schaut nach +X
const NORTH := PI
const WEST := -PI * 0.5
const LOGO_ANGLE := -0.72                   ## dorthin schauen die Logos der Kühltürme (Tor und Straße)
const LOGO_Y := 23.0

var plates: Array[MeshInstance3D] = []      ## Tafeln, die PowerStation mit altern lässt; Meta „code“ = Farbname
var _groups := {}                           ## &"ruin" / &"site" / &"open" → Array[Node3D]
var _gate_board: Node3D
var _logos: Node3D
var _names: Array[Label3D] = []
var _brand := 0
var _wait := 0.0


func _init() -> void:
	name = "Schilder"


func _ready() -> void:
	_gate()
	_yard()
	_hall()
	_rooms()
	_graffiti()
	_logos = Node3D.new()
	add_child(_logos)
	_join(&"open", _logos)
	_refresh_brand()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_refresh_brand()


## Graffiti nur in der Ruine, Bautafel nur auf der Baustelle, Firmenname nach der Übergabe.
func show_state(state: StringName, amount: float) -> void:
	var on := {&"ruin": state == PowerStation.RUIN or state == PowerStation.BUILDING and amount < PowerStationLook.CLEARED,
		&"site": state == PowerStation.BUILDING, &"open": state != PowerStation.RUIN and state != PowerStation.BUILDING}
	on[&"closed"] = not on[&"open"]
	for id: StringName in _groups:
		for n: Node3D in _groups[id]:
			n.visible = on[id]
	_gate_board.rotation.x = 0.07 if on[&"ruin"] else 0.0       # hängt schief


## Namen der Zeiger auf dem Zifferblatt (Lage der Zeiger, von links nach rechts wie PowerStation.DIALS)
func label_dials(places: Array[Transform3D]) -> void:
	var words := [tr("HEAT"), tr("PRESSURE"), tr("WATER"), tr("POWER")]
	for i in mini(places.size(), words.size()):
		_write(words[i], Vector3.ZERO, 0.0, Vector2(0.30, 0.055), INK, &"near").transform = places[i] * Transform3D(Basis(), Vector3(0, -0.135, -0.002))


func _join(when: StringName, n: Node3D) -> void:
	(_groups.get_or_add(when, []) as Array).append(n)


## Eine Schrift: Mitte, Blickrichtung, größte Breite und Höhe in Metern.
func _write(text: String, at: Vector3, yaw: float, room: Vector2, color: Color, see: StringName, when := &"", lean := 0.0, shaded := true) -> Label3D:
	var l := Shapes.label(text, 72, color)
	l.font = UiKit.font(&"title")
	l.outline_size = 0
	l.double_sided = false
	l.shaded = shaded
	l.line_spacing = -8.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = at
	l.rotation = Vector3(lean, yaw, 0)
	l.visibility_range_end = SEE[see]
	SlotMachineVisual.fit(l, room.x, room.y)
	add_child(l)
	if when != &"":
		_join(when, l)
	return l


func _plate(size: Vector3, at: Vector3, yaw: float, code: String, to: Node3D = self) -> MeshInstance3D:
	var p := Shapes.box(size, Color.WHITE, 0.03)
	p.set_meta("code", code)
	plates.append(p)
	p.position = at
	p.rotation.y = yaw
	p.visibility_range_end = SEE[&"far"]
	to.add_child(p)
	return p


func _gate() -> void:
	_gate_board = Node3D.new()
	_gate_board.position = Vector3(44.0, 6.35, 20.0)
	_gate_board.rotation.y = EAST
	add_child(_gate_board)
	_plate(Vector3(7.6, 1.25, 0.12), Vector3(0, 0.55, 0), 0.0, "steel", _gate_board)
	for side: float in [1.0, -1.0]:
		for row: Array in [[&"ruin", tr("VALL Y  AT MIC"), 0.62, 0.62, CREAM], [&"site", tr("VALLEY ATOMIC"), 0.70, 0.60, CREAM], [&"open", tr("VALLEY ATOMIC"), 0.70, 0.60, Color("ffd98a")],
				[&"site", tr("Opening soon. Define soon."), 0.22, 0.24, CREAM], [&"open", tr("Too cheap to meter. We meter anyway."), 0.22, 0.24, CREAM]]:
			var l := _write(row[1], Vector3(0, row[2], side * 0.075), 0.0 if side > 0.0 else PI, Vector2(6.8, row[3]), row[4], &"far", row[0], 0.0, row[0] != &"open")
			l.reparent(_gate_board, false)
	_write(tr("ALL VISITORS MUST\nACCEPT COOKIES"), Vector3(38.6, 0.56, 26.27), NORTH, Vector2(3.4, 0.62), CREAM, &"yard")
	for z: float in [3.0, 10.5]:
		_plate(Vector3(1.15, 0.72, 0.04), Vector3(44.12, 1.45, z), EAST, "line")
		_write(tr("DANGER\nLEGACY SYSTEM"), Vector3(44.15, 1.45, z), EAST, Vector2(0.98, 0.5), INK, &"yard")
	_write(tr("UNDER RECONSTRUCTION"), Vector3(42.965, 3.45, 10.9), EAST, Vector2(5.2, 0.62), CREAM, &"yard", &"site")
	_write(tr("Powered by pitch decks.\nCompletion: 90 % done,\n90 % to go."), Vector3(42.965, 2.45, 10.9), EAST, Vector2(4.6, 0.95), Color("ffd98a"), &"yard", &"site")


func _yard() -> void:
	_write(tr("HYPE"), Vector3(31, 5.36, 7.13), 0.0, Vector2(1.7, 0.5), CREAM, &"yard")
	_write(tr("contents under pressure"), Vector3(31, 5.0, 7.13), 0.0, Vector2(1.7, 0.16), CREAM, &"yard")
	for i in 4:
		_write(tr("SPENT TOKENS"), Vector3(24.4 + i * 3.1, 2.35, -9.43), 0.0, Vector2(1.25, 0.26), INK, &"yard")
		_write(tr("Cool for 10,000 years.\nThen retrain."), Vector3(24.4 + i * 3.1, 1.95, -9.43), 0.0, Vector2(1.1, 0.3), INK, &"yard")
	_write(tr("CORE MODEL\nHandle with context"), Vector3(-32, 6.25, 16.74), NORTH, Vector2(4.6, 0.75), INK, &"yard")
	_write(tr("TURBINE HALL"), Vector3(22.59, 5.64, 30.0), EAST, Vector2(6.0, 0.5), CREAM, &"yard")


func _hall() -> void:
	var words := [tr("STEAM"), tr("FEED WATER"), tr("HYPE RELIEF"), tr("COOLING")]
	for i in words.size():
		var x: float = PowerStation.VALVES[i].origin.x
		_write(words[i], Vector3(x, 2.5, 28.28), NORTH, Vector2(1.02, 0.24), INK, &"room")
	_write(tr("LOSS CURVE\nMUST GO DOWN"), Vector3(-17.58, 4.7, 30.0), EAST, Vector2(5.6, 1.5), Color("356f70"), &"yard")
	_write(tr("DAYS WITHOUT HALLUCINATIONS: 0"), Vector3(-11.6, 2.62, 20.43), 0.0, Vector2(4.0, 0.32), INK, &"room", &"closed")
	_write(tr("DAYS WITHOUT HALLUCINATIONS: 3"), Vector3(-11.6, 2.62, 20.43), 0.0, Vector2(4.0, 0.32), INK, &"room", &"open")
	_write(tr("GENERATOR\nPlease do not pet"), Vector3(9.6, 1.25, 30.48), NORTH, Vector2(3.0, 0.5), CREAM, &"room")


func _rooms() -> void:
	# Pausenecke: der Aushang der letzten Schicht
	_write(tr("LAST SHIFT\nMon  watch the needle\nTue  watch the needle\nWed  meeting about the needle\nThu  gone to train models"), Vector3(-4.0, 1.95, 10.33), 0.0, Vector2(2.6, 1.15), INK, &"near")
	_write(tr("VC COLA"), Vector3(-6.86, 1.82, 16.0), EAST, Vector2(0.72, 0.12), CREAM, &"near")
	_write(tr("Whoever finishes the coffee\nrestarts the reactor."), Vector3(1.4, 1.75, 10.33), 0.0, Vector2(2.0, 0.3), INK, &"near")
	_write(tr("MEGAWATTS IN. VIBES OUT."), Vector3(-7.62, 7.06, 15.4), EAST, Vector2(5.4, 0.2), INK, &"room")
	var button := _write(tr("TOUCH GRASS"), Vector3(0.2, 4.376, 19.12), 0.0, Vector2(0.5, 0.075), INK, &"near")
	button.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5)
	# Reaktorhalle
	_write(tr("GUARDRAILS"), Vector3(-30.24, 8.92, 30.0), EAST, Vector2(2.3, 0.5), CREAM, &"room")
	_write(tr("NO DIVING. NO DEPLOYING ON FRIDAYS."), Vector3(-25.78, 0.79, 30.0), EAST, Vector2(2.3, 0.18), INK, &"room")


func _graffiti() -> void:
	_write(tr("MORE LAYERS"), Vector3(14.5, 1.25, 40.03), 0.0, Vector2(3.6, 1.0), Color("ffc62e"), &"yard", &"ruin")
	_write(tr("ATTENTION IS\nALL U NEED"), Vector3(22.04, 5.1, 36.4), EAST, Vector2(4.6, 1.6), Color("c03a62"), &"yard", &"ruin")
	_write(tr("this used to be\nthe cloud"), Vector3(22.04, 1.25, 25.0), EAST, Vector2(2.0, 0.8), CREAM, &"yard", &"ruin")
	var r := PowerStationPlan.tower_radius(12.4)
	var at := PowerStationPlan.TOWERS[1] + Vector3(cos(LOGO_ANGLE) * (r + 0.24), 12.4, -sin(LOGO_ANGLE) * (r + 0.24))
	_write(tr("LINE GOES UP"), at, LOGO_ANGLE + PI * 0.5, Vector2(5.4, 1.2), INK, &"far", &"ruin", -0.25)
	_write(tr("HAVE YOU TRIED\nTURNING IT OFF\nAND LEAVING?"), Vector3(-7.62, 4.95, 18.6), EAST, Vector2(1.3, 0.7), Color("c03a62"), &"room", &"ruin")


# --- Firma --------------------------------------------------------------------------------------------

## Logo an beiden Kühltürmen und am Tor, Firmenname über dem Hallentor. Neu, sobald sich die Marke ändert.
func _refresh_brand() -> void:
	var b: Brand = Game.sim.brand if Game.sim != null else Brand.new()
	var d := b.to_dict()
	d.erase("rev")
	var sig := hash(d) | 1
	if sig == _brand:
		return
	_brand = sig
	for c in _logos.get_children():
		c.queue_free()
	var out := LOGO_ANGLE + PI * 0.5
	for t in PowerStationPlan.TOWERS:
		var r := PowerStationPlan.tower_radius(LOGO_Y) + 0.55
		_logo(b, 6.4, t + Vector3(cos(LOGO_ANGLE) * r, LOGO_Y, -sin(LOGO_ANGLE) * r), out)
	_logo(b, 1.5, Vector3(44.7, 3.9, 24.7), EAST)
	_logo(b, 1.5, Vector3(44.7, 3.9, 15.3), EAST)
	var l := _write(b.company, Vector3(22.05, 11.3, 30.0), EAST, Vector2(9.6, 1.4), b.primary_color().darkened(0.4), &"far")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED       # Name der Spieler
	l.reparent(_logos, false)


func _logo(b: Brand, size: float, at: Vector3, yaw: float) -> void:
	var n := BrandSign.logo(b, size)
	n.position = at
	n.rotation.y = yaw
	_logos.add_child(n)
	if size > 3.0:                              # Gestänge zur Turmschale
		for s: Vector2 in [Vector2(-0.3, 0.3), Vector2(0.3, 0.3), Vector2(-0.3, -0.3), Vector2(0.3, -0.3)]:
			var bar := Shapes.box(Vector3(0.16, 0.16, 1.5), Palette.INK, 0.02)
			bar.position = Vector3(s.x * size, s.y * size, -0.78)
			n.add_child(bar)
