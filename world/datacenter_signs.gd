class_name DatacenterSigns
extends Node3D
## Schrift und Firmenfarben am Rechenzentrum: Name und Logo über dem Tor und auf dem Stein an der
## Einfahrt, Bauschild mit Restzeit, Lagetafel in der Halle, Zettel im Leitstand. Alles übersetzbar,
## der Firmenname kommt aus Game.sim und baut sich neu, sobald er sich ändert.

const EVERY := 0.5
const TEXT_SIGHT := 75.0
const CREAM := Color("fbf6ea")
const PORTAL := Vector3(0.0, 5.06, 15.36)      ## Tafel über dem Tor, 6,9 × 0,98 m
const STONE := Vector3(9.5, 1.72, 33.665)      ## Vorderseite des Steins an der Einfahrt, 4,0 × 2,9 m
const PANEL := Vector3(0.0, 2.72, -13.745)     ## Bildfläche der Lagetafel, 6,2 × 2,48 m
const CORK := Vector3(-17.962, 1.75, 12.2)
const TICKER := ["Please do not pet the racks", "If this screen goes dark: run", "The cloud is right behind you",
	"Warm aisle yoga, daily at 6", "Coffee machine is on the UPS. Priorities.", "Lost: one 10 mm socket"]
const NOTES := [[Vector2(-0.52, 0.2), "Grid said\n\"maybe\""], [Vector2(-0.5, -0.24), "Door code:\nask Kevin"],
	[Vector2(0.02, 0.12), "Do NOT press\nthe big one.\nAgain."], [Vector2(0.55, 0.22), "PUE 1.08!\n(in January)"],
	[Vector2(0.52, -0.22), "Whose bike\nis in row 12?"]]

var center: Node3D                ## Datacenter
var _inside: Node3D
var _brand: Node3D                ## Name und Logo, wird bei neuem Markenauftritt neu gebaut
var _sig := 0
var _wait := 0.0
var _site: Node3D                 ## Schrift auf dem Bauschild
var _countdown: Label3D
var _bar: MeshInstance3D
var _panel: Node3D
var _values: Array[Label3D] = []
var _gauge: MeshInstance3D
var _ticker: Label3D
var _t := 0.0


func _init(building: Node3D, inside: Node3D) -> void:
	name = "Schilder"
	center = building
	_inside = inside


func _ready() -> void:
	_build_panel()
	_build_notes()
	var pads := _text("GENERATOR YARD\nBring your own megawatts", 60, Palette.INK)
	fit(pads, 4.1, 0.0036)
	pads.position = Vector3(18.3 + 0.125, 3.35, 0.0)
	pads.rotation.y = PI * 0.5
	(center.parts["Yard"] as Node3D).add_child(pads)
	var bye := _text("Thank you for\nnot unplugging", 44, CREAM)
	fit(bye, 1.15, 0.0034)
	bye.position = Vector3(29.4, 1.5, 32.9 - 0.045)
	bye.rotation.y = PI
	(center.parts["Extras"] as Node3D).add_child(bye)
	refresh()


## Schrift ohne Umriss, von hinten unsichtbar.
func _text(text: String, size: int, color: Color, translated := true) -> Label3D:
	var l := Shapes.label(tr(text) if translated else text, size, color)
	l.outline_size = 0
	l.double_sided = false
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.visibility_range_end = TEXT_SIGHT
	return l


## Schrift so klein machen, dass die längste Zeile in diese Breite passt.
static func fit(l: Label3D, width: float, largest: float) -> void:
	var font := l.font if l.font else ThemeDB.fallback_font
	var w := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	l.pixel_size = minf(largest, width / maxf(w, 1.0))


func stage_changed() -> void:
	refresh()


func _process(delta: float) -> void:
	_t += delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	refresh()


func refresh() -> void:
	_refresh_brand()
	if _site and center.is_building():
		var left := maxf(float(center.site().ready_h) - Game.sim.time_h, 0.0)
		_countdown.text = tr("Opens in %s") % Fmt.duration(left)
		fit(_countdown, 2.6, 0.0032)
		_bar.scale.x = maxf(center.progress, 0.01)
		_bar.position.x = 0.1 + 1.28 * _bar.scale.x
	_refresh_panel()


# --- Markenauftritt ----------------------------------------------------------------------------------

func _refresh_brand() -> void:
	var b: Brand = Game.sim.brand if Game.sim else Brand.new()
	var d := b.to_dict()
	d.erase("rev")
	var sig := hash([d, center.progress >= 1.0, center.started()])
	if sig == _sig:
		return
	_sig = sig
	ModelLib.material("dc_brand").albedo_color = Palette.natural(b.primary_color())
	ModelLib.material("dc_brand2").albedo_color = Palette.natural(b.secondary_color())
	if _brand:
		_brand.queue_free()
	_brand = Node3D.new()
	_brand.name = "Marke"
	add_child(_brand)
	_site = null
	if center.started() and center.progress < 1.0:
		_build_site_board(b)
	if not center.is_open_for_business():
		return
	_company(b, PORTAL, 0.72, 6.5, CREAM, 0.0075)
	# Der Stein an der Einfahrt: Logo, darunter Name und was hier steht
	var mark := BrandSign.logo(b, 1.15)
	mark.position = STONE + Vector3(0, 0.55, 0)
	mark.scale.z = 0.6
	_brand.add_child(mark)
	var title := _text(b.company, 96, CREAM, false)
	fit(title, 3.5, 0.0052)
	title.position = STONE + Vector3(0, -0.45, 0.005)
	_brand.add_child(title)
	var what := _text("DATA CENTER 1", 64, b.secondary_color().lightened(0.2))
	fit(what, 3.0, 0.0034)
	what.position = STONE + Vector3(0, -0.92, 0.005)
	_brand.add_child(what)


## Logo und Firmenname nebeneinander, zusammen mittig auf der Tafel.
func _company(b: Brand, at: Vector3, size: float, room: float, color: Color, largest: float) -> void:
	var l := _text(b.company, 96, color, false)
	fit(l, room - size - 0.25, largest)
	l.visibility_range_end = 160.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var font := l.font if l.font else ThemeDB.fallback_font
	var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
	var from := at.x - (size + 0.25 + w) * 0.5
	var mark := BrandSign.logo(b, size)
	mark.position = Vector3(from + size * 0.5, at.y, at.z + 0.01)
	_brand.add_child(mark)
	l.position = Vector3(from + size + 0.25, at.y, at.z + 0.012)
	_brand.add_child(l)


## Bauschild: wer hier baut, was es wird und wie lange noch.
func _build_site_board(b: Brand) -> void:
	_site = Node3D.new()
	_site.position = DatacenterPlan.BOARD_SPOT + Vector3(0, 0, 0.03)
	_brand.add_child(_site)
	var head := _text(b.company, 96, b.ink_on_primary(), false)
	fit(head, 5.4, 0.0055)
	head.position = Vector3(0, 4.23, 0)
	_site.add_child(head)
	for line: Array in [["DATA CENTER 1", 64, Palette.INK, 3.45, 0.0046], ["24 rows of racks · up to 5 MW", 40, Palette.INK, 2.98, 0.0034]]:
		var l := _text(line[0], line[1], line[2])
		fit(l, 2.6, line[4])
		l.position = Vector3(1.4, line[3], 0)
		_site.add_child(l)
	_countdown = _text("", 48, Color("b8432f"), false)
	_countdown.position = Vector3(1.4, 2.42, 0)
	_site.add_child(_countdown)
	var rail := Shapes.box(Vector3(2.64, 0.2, 0.02), Palette.INK, 0.05)
	rail.position = Vector3(1.4, 2.05, 0)
	_site.add_child(rail)
	_bar = Shapes.box(Vector3(2.56, 0.13, 0.03), b.primary_color(), 0.03)
	_bar.position = Vector3(0.1, 2.05, 0.004)
	_site.add_child(_bar)
	var joke := _text("On time. On budget. Pick one.", 40, Palette.INK)
	fit(joke, 5.2, 0.0042)
	joke.position = Vector3(0, 1.38, 0)
	_site.add_child(joke)


# --- Lagetafel ---------------------------------------------------------------------------------------------

## Vier Kacheln, darunter ein Balken für den Netzanschluss und eine Laufzeile.
func _build_panel() -> void:
	_panel = Node3D.new()
	_panel.name = "Lagetafel"
	_panel.position = PANEL
	_inside.add_child(_panel)
	var titles := ["COMPUTE", "ROWS ONLINE", "HALL", "GRID"]
	for i in 4:
		var x := -2.28 + i * 1.52
		var t := _text(titles[i], 40, Color("8fb0bd"))
		fit(t, 1.35, 0.0034)
		t.position = Vector3(x, 0.95, 0)
		_panel.add_child(t)
		var v := _text("", 96, Color("ffd9a0"), false)
		v.position = Vector3(x, 0.45, 0)
		_panel.add_child(v)
		_values.append(v)
	var rail := Shapes.box(Vector3(5.7, 0.3, 0.01), Color("2c3340"), 0.0)
	rail.position = Vector3(0, -0.25, 0)
	_panel.add_child(rail)
	_gauge = Shapes.box(Vector3(5.6, 0.2, 0.012), Color("6fd08c"), 0.0, 0.9)
	_gauge.material_override = _gauge.material_override.duplicate() if _gauge.material_override else null
	_gauge.position = Vector3(0, -0.25, 0.004)
	_panel.add_child(_gauge)
	_ticker = _text("", 56, Color("b7c4cc"), false)
	_ticker.position = Vector3(0, -0.85, 0)
	_panel.add_child(_ticker)


func _refresh_panel() -> void:
	var open: bool = center.is_open_for_business()
	_panel.visible = open
	if not open or not _inside.visible:
		return
	var g: PowerGrid = center.grid()
	var s: Dictionary = center.site()
	var rows := 0
	for i: int in center.turnkey.plan.spots():
		rows += 1 if Game.sim.floor_racks.state(i) == TurnkeyFloor.ON else 0
	var texts := ["%s CE" % Fmt.count(float(s.ce)), "%d / %d" % [rows, center.turnkey.plan.spots().size()],
		Fmt.temp((s.cooling as Cooling).temp), Fmt.kw(g.total_kw)]
	for i in 4:
		if _values[i].text != texts[i]:
			_values[i].text = texts[i]
			fit(_values[i], 1.36, 0.0058)
	var load: float = center.life.load_factor()
	_gauge.scale.x = maxf(load, 0.005)
	_gauge.position.x = -2.8 * (1.0 - _gauge.scale.x)
	var m := Palette.mat(Color("6fd08c") if load < 0.75 else Color("f0b64a") if load < 0.95 else Color("ee5a48"), 0.9)
	if _gauge.material_override != m:
		_gauge.material_override = m
	var line := tr("Grid connection: %s of %s in use") % [Fmt.kw(g.total_kw), Fmt.kw(g.site_kw)]
	var turn := int(_t / 7.0) % (TICKER.size() + 1)
	if g.main_tripped:
		line = tr("GRID LOST. Reset the breakers by the gate.")
	elif turn > 0:
		line = tr(TICKER[turn - 1])
	if _ticker.text != line:
		_ticker.text = line
		fit(_ticker, 5.7, 0.0045)


## Zettel an der Pinnwand im Leitstand.
func _build_notes() -> void:
	for n: Array in NOTES:
		var l := _text(n[1], 28, Palette.INK)
		fit(l, 0.27, 0.0014)
		var at: Vector2 = n[0]
		l.position = CORK + Vector3(0.012, at.y, -at.x)
		l.rotation.y = PI * 0.5
		l.visibility_range_end = 14.0
		_inside.add_child(l)
