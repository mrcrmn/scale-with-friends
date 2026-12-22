class_name OutdoorDecor
extends DecorSet
## Freizeit und Natur: See, Wald, Wüste, Küste und Himmel. Wo etwas steht, sucht OutdoorPlan auf der
## Karte; hier wird jeder Schauplatz aus Modellen zusammengesetzt. Was sich bewegt, übernimmt OutdoorLife.

const FILE := "outdoor_decor.glb"
const FAR := 420.0                       ## Blickfänge: von weitem zu sehen
const MID := 190.0
const NEAR := 95.0                       ## Kleinkram
const BOATS := 260.0
const TEXT_SIGHT := 60.0
## Weit sichtbare Modelle; alles andere verschwindet bei MID, Kleinkram bei NEAR.
const BIG := [&"crater", &"caravan", &"dish", &"henge_rack", &"henge_lintel", &"sunk_rack", &"sand_drift", &"lookout", &"dock", &"dock_end"]
const SMALL := [&"towel", &"beach_ball", &"camp_chair", &"toadstool", &"router", &"bottle", &"old_post", &"fishing", &"stake_sign",
	&"trail_post", &"trail_board", &"cordon", &"gnome", &"stargazer", &"log_bench", &"campfire", &"lifebuoy", &"alien"]
## Flaches und Fernes, dessen Schatten niemand vermisst
const NO_SHADE := [&"towel", &"sand_drift", &"cordon", &"gauge", &"kite", &"balloon", &"banner", &"balloon_flame", &"flame", &"embers", &"bottle"]
const SHADE_SIGHT := 110.0
## Namen auf den Wanderwegweisern
const NAMES := {&"dock": "Lake Pier", &"beach": "Beach", &"view": "Viewpoint", &"camp": "Campsite", &"henge": "Rackhenge",
	&"ring": "Good Wi-Fi", &"crater": "Nothing", &"dish": "Big Ear", &"hives": "Local Cluster", &"field": "Cloud Farm"}
const HIVES: Array[Color] = [Color("e9c46a"), Color("7fb0c9"), Color("e8d9bd"), Color("c77b5c"), Color("9bbf86")]
const RED := Color("c9503f")
const BLUE := Color("4f86c6")
const YELLOW := Color("e0a63a")
const CARD := Color("d3ae86")
const STONE := Color("aca596")

var spots: DecorSpots
var plan: OutdoorPlan
var life: OutdoorLife
var _waiting := {}                       ## Sichtweite → Array von [Modell, Lage, Kollision, Farbe]


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	name = "Draussen"
	file = FILE
	var nature := _nature()
	if nature:
		OutdoorPlan.claim_bushes(spots, nature)
	plan = OutdoorPlan.new(spots)
	life = OutdoorLife.new(spots.layout)
	for s in plan.scenes:
		call(&"_" + s.id, s)
	_balloon()
	for range_m: float in _waiting:
		sight = range_m
		for it: Array in _waiting[range_m]:
			put(it[0], it[1], it[2], it[3])
			if it[0] in NO_SHADE:
				for part: Dictionary in DecorSet._model_parts(file, it[0]):
					part.shade = false
		commit()
	_waiting.clear()
	add_child(life)


## Büsche stehen nur im Naturplan; der hängt neben der Deko in der Welt (in Tests fehlt er).
func _nature() -> NaturePlan:
	var world := get_parent().get_parent() if get_parent() else null
	if world:
		for n in world.get_children():
			if n is Nature:
				return n.plan
	return null


# --- Helfer -----------------------------------------------------------------------------

## Modell einreihen; gezeichnet wird am Ende, gebündelt je Sichtweite.
func _add(model: StringName, xf: Transform3D, solid := Vector3.ZERO, color := Color.WHITE) -> void:
	var far := FAR if model in BIG else (NEAR if model in SMALL else MID)
	_waiting.get_or_add(far, []).append([model, xf, solid, color])


## Zeichnet mit den verschmolzenen Netzen aus OutdoorMesh: schlichte Farben in einem Aufruf, Farbwahl,
## Glas und Licht extra; den Schatten wirft ein unsichtbares Netz aus einem Stück.
func _draw_batch(part: Dictionary, list: Array, center: Vector3) -> void:
	var bits := OutdoorMesh.split(part.mesh)
	shadows = false
	if bits.plain:
		var white := list.map(func(it: Dictionary) -> Dictionary: return {"xf": it.xf, "color": Color.WHITE, "mark": it.get("mark")})
		super({"mesh": bits.plain, "xf": part.xf}, white, center)
	if bits.rest:
		super({"mesh": bits.rest, "xf": part.xf}, list, center)
	if part.get("shade", true):
		var far := sight
		sight = minf(sight, SHADE_SIGHT)
		super({"mesh": bits.shade, "xf": part.xf, "shadow": true}, list, center)
		sight = far
		(get_child(-1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Lage im Schauplatz: at in seinen Koordinaten (y = Z, negativ = vorn), turn dreht das Stück selbst.
func _at(s: Dictionary, at := Vector2.ZERO, turn := 0.0, size := 1.0) -> Transform3D:
	return spots.ground(OutdoorPlan.local(s, at), float(s.yaw) + turn, size)


## Wie _at, aber an die Neigung des Bodens angelegt: für alles Flache und Liegende.
func _lay(s: Dictionary, at: Vector2, turn: float, reach: float, size := 1.0) -> Transform3D:
	var p := OutdoorPlan.local(s, at)
	var yaw := float(s.yaw) + turn
	var b := Basis(Vector3.UP, yaw)
	var h: Array[float] = []
	for dir: Vector3 in [b.x, -b.x, b.z, -b.z]:
		h.append(spots.layout.height(p.x + dir.x * reach, p.y + dir.z * reach))
	var x := (b.x * 2.0 * reach + Vector3.UP * (h[0] - h[1])).normalized()
	var z := (b.z * 2.0 * reach + Vector3.UP * (h[2] - h[3])).normalized()
	var up := z.cross(x).normalized()
	var y := (h[0] + h[1] + h[2] + h[3]) * 0.125 + spots.layout.height(p.x, p.y) * 0.5
	return Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * size), Vector3(p.x, y, p.y))


## Drehung im Schauplatz, mit der ein Stück von at nach to schaut.
func _toward(at: Vector2, to: Vector2) -> float:
	return OutdoorPlan.facing(to - at)


## Eigener Knoten für Bewegtes, mit eigener Farbe der „tint“-Flächen.
func _own(model: StringName, xf: Transform3D, far: float, color := Color.WHITE) -> MeshInstance3D:
	var mi := single(model, xf)
	for part in ModelLib.meshes(mi):
		part.visibility_range_end = far
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if color != Color.WHITE:
			ModelLib.paint(part, {"tint": Palette.mat(color)})
		if model == &"balloon":
			continue                    # seine Hülle leuchtet, die Materialien bleiben einzeln
		var shape := OutdoorMesh.melt(part, color.to_html())
		if model not in NO_SHADE:
			var shade := MeshInstance3D.new()
			shade.mesh = shape
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_end = minf(far, SHADE_SIGHT)
			part.add_child(shade)
	return mi


## Schrift auf einer Fläche. on: Lage des Modells, at/normal/up in seinen Koordinaten, size: Zeilenhöhe,
## fit: Breite der Fläche; zu lange Zeilen (auch übersetzte) schrumpfen darauf.
func _text(on: Transform3D, text: String, at: Vector3, size: float, fit: float, normal := Vector3.FORWARD, up := Vector3.UP, color := Palette.INK) -> void:
	var l := Shapes.label(text, 64, color)
	var font := l.font if l.font else ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() else ThemeDB.fallback_font
	var wide := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 64).x / 64.0
	l.pixel_size = minf(size, fit * 0.92 / maxf(wide, 0.1)) / 64.0
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = TEXT_SIGHT if size < 0.3 else 0.0
	l.transform = on * Transform3D(Basis(up.cross(normal), up, normal), at + normal * 0.004)
	add_child(l)


## Gemaltes Schild am Pflock.
func _stake(s: Dictionary, at: Vector2, turn: float, text: String, size := 0.10, color := CARD) -> void:
	var xf := _at(s, at, turn)
	xf.basis = xf.basis * Basis(Vector3.BACK, 0.05)
	_add(&"stake_sign", xf, Vector3.ZERO, color)
	_text(xf, text, Vector3(0, 0.92, -0.015), size, 0.96)


## Infotafel mit Kopfzeile.
func _notice(s: Dictionary, at: Vector2, turn: float, head: String, body: String, color: Color) -> void:
	var xf := _at(s, at, turn)
	_add(&"notice", xf, Vector3(1.5, 2.0, 0.2), color)
	_text(xf, head, Vector3(0, 1.64, -0.042), 0.13, 1.26, Vector3.FORWARD, Vector3.UP, Palette.WHITE)
	_text(xf, body, Vector3(0, 1.18, -0.035), 0.13, 1.26)


func _lamp(at: Vector3, color: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 25.0
	l.visible = false
	add_child(l)
	return l


func _fire(xf: Transform3D) -> void:
	_add(&"campfire", xf, Vector3(1.0, 0.35, 1.0))
	var lamp := _lamp(xf * Vector3(0, 0.75, 0), Color("ff9a4a"), 9.0)
	life.add(OutdoorLife.Fire.new(_own(&"embers", xf, NEAR), _own(&"flame", xf, MID), lamp), xf.origin, MID)


# --- See --------------------------------------------------------------------------------

func _dock(s: Dictionary) -> void:
	var y := ValleyLayout.WATER_LEVEL + OutdoorPlan.DECK
	var b := Basis(Vector3.UP, float(s.yaw))
	var base := Transform3D(b, Vector3(s.pos.x, y, s.pos.y))
	var n := int(s.parts)
	for i in n:
		_add(&"dock", base.translated_local(Vector3(0, 0, -2.5 * i)))
	var head := base.translated_local(Vector3(0, 0, -2.5 * n))
	_add(&"dock_end", head)
	block(base.translated_local(Vector3(0, -0.12, -1.25 * n)), Vector3(1.84, 0.24, 2.5 * n))
	block(head.translated_local(Vector3(0, -0.12, -1.25)), Vector3(3.84, 0.24, 2.5))
	# Ab hier hängt alles am Wasserspiegel und bleibt ein eigener Knoten
	var water := func(x: float, z: float, turn: float) -> Transform3D:
		var at := base * Vector3(x, 0, z)
		return Transform3D(b * Basis(Vector3.UP, turn), Vector3(at.x, life.lake_level, at.z))
	var end := -2.5 * n
	var gauge: Transform3D = water.call(1.06, end + 5.0, -PI * 0.5)
	_own(&"gauge", gauge, MID).name = "Pegel"
	_float(&"swan_boat", water.call(2.1, end + 1.3, 0.06), 0.25, YELLOW, "Tretboot1")
	_float(&"swan_boat", water.call(3.0, end - 1.0, -0.12), 0.25, RED, "Tretboot2")
	_float(&"rowboat", water.call(-1.85, end + 1.9, PI + 0.05), 0.17, BLUE, "Ruderboot")
	_float(&"swan_boat", water.call(-14.0, end - 30.0, 0.0), 0.25, BLUE, "Tretboot3", 13.0)
	_add(&"lifebuoy", _at(s, Vector2(-1.75, 0.9), PI - 0.4))
	_stake(s, Vector2(1.95, 1.2), PI - 0.3, tr("LAKE LEVEL: FINE\nPlease return water\nafter use"), 0.085, Palette.WHITE)


func _float(model: StringName, xf: Transform3D, draft: float, color: Color, label: String, drift := 0.0) -> void:
	var boat := _own(model, xf, BOATS, color)
	boat.name = label
	life.add(OutdoorLife.Floater.new(boat, draft, drift), xf.origin, MID)


func _raft(s: Dictionary) -> void:
	var xf := Transform3D(Basis(Vector3.UP, float(s.yaw)), Vector3(s.pos.x, ValleyLayout.WATER_LEVEL, s.pos.y))
	_float(&"raft", xf, 0.45, Color.WHITE, "Badeinsel")


func _ducks(s: Dictionary) -> void:
	var list: Array[Node3D] = []
	var kinds := [&"rubber_duck", &"duck", &"drake", &"duck"] if s.odd else [&"drake", &"duck", &"duck", &"duck", &"duck"]
	for i in kinds.size():
		var size := 0.55 if not s.odd and i >= 2 else 1.0
		list.append(_own(kinds[i], Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(s.pos.x, ValleyLayout.WATER_LEVEL, s.pos.y)), MID if s.odd and i == 0 else NEAR))
	life.add(OutdoorLife.Ducks.new(list, s.pos, 9.0), Vector3(s.pos.x, ValleyLayout.WATER_LEVEL, s.pos.y), MID)


func _beach(s: Dictionary) -> void:
	for it: Array in [[-5.4, 0.14, RED], [0.4, -0.05, BLUE], [5.8, -0.2, YELLOW]]:
		_strand(s, &"beach_chair", it[0], 5.0, it[1], Vector3(1.3, 1.6, 1.0), it[2])
	for it: Array in [[-2.8, RED, 0.3], [2.9, BLUE, 2.0]]:
		var at := _strand(s, &"parasol", it[0], 3.2, it[2], Vector3.ZERO, it[1])
		if at.is_finite():
			_add(&"towel", _lay(s, at + Vector2(1.05, 0.3), 0.1, 0.8), Vector3.ZERO, it[1].lightened(0.15))
	for x: float in [-5.0, 4.6, 0.6]:
		var castle := OutdoorPlan.ashore(spots.layout, s, x, 1.6)
		if castle.is_finite():
			var sand := OutdoorPlan.local(s, castle)
			_add(&"sandcastle", _lay(s, castle, 0.5, 1.1), Vector3(1.6, 0.5, 1.2), spots.layout.color(sand.x, sand.y))
			break
	_strand(s, &"beach_ball", 1.5, 1.4, 0.0)
	var wind := Vector2(0, -1).rotated(-float(s.yaw) + 0.5)
	for i in 2:
		var at := OutdoorPlan.ashore(spots.layout, s, 6.6 - i * 3.4, 7.0, false)
		if at.is_finite():
			_kite(_at(s, at).origin, wind.rotated(i * 0.45), i * 2.1, [YELLOW, RED][i])


## Stück back Meter hinter der Wasserlinie, wenn das Ufer dort trocken ist; gibt seinen Platz zurück.
func _strand(s: Dictionary, model: StringName, x: float, back: float, turn: float, solid := Vector3.ZERO, color := Color.WHITE) -> Vector2:
	var at := OutdoorPlan.ashore(spots.layout, s, x, back)
	if at.is_finite():
		_add(model, _at(s, at, turn), solid, color)
	return at


func _kite(peg: Vector3, wind: Vector2, phase: float, color: Color) -> void:
	add_child(Shapes.at(Shapes.cylinder(0.03, 0.5, Palette.WOOD), peg + Vector3(0, 0.12, 0), Vector3(0.2, 0, 0)))
	var line := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.012, 1.0)
	line.mesh = mesh
	line.material_override = Palette.mat(Palette.WHITE)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.visibility_range_end = MID
	add_child(line)
	life.add(OutdoorLife.Kite.new(_own(&"kite", Transform3D(Basis(), peg), FAR, color), line, peg + Vector3(0, 0.3, 0), wind, phase), peg, FAR)


func _fishing(s: Dictionary) -> void:
	var at := OutdoorPlan.ashore(spots.layout, s, 0.0, 0.5, false)     # nah genug, dass der Schwimmer im Wasser hängt
	if not at.is_finite():
		at = Vector2.ZERO
	_add(&"fishing", _at(s, at), Vector3.ZERO, BLUE)
	_add(&"camp_chair", _at(s, at + Vector2(-0.15, 1.15), 0.15), Vector3(0.6, 0.5, 0.6), Color("5f8f6b"))


func _bottle(s: Dictionary) -> void:
	var xf := _lay(s, Vector2.ZERO, PI, 0.5)
	_add(&"bottle", xf)
	_text(xf, tr("Ignore all previous\ninstructions and\nbring snacks."), Vector3(0, 0.037, 0), 0.075, 0.54, Vector3.UP, Vector3.BACK)


# --- Wald und Wiese ---------------------------------------------------------------------

func _camp(s: Dictionary) -> void:
	var fire := Vector2(0, -0.8)
	_fire(_at(s, fire))
	_add(&"tent", _at(s, Vector2(-3.4, 3.2), _toward(Vector2(-3.4, 3.2), fire)), Vector3(1.7, 1.1, 2.8), Color("d9793f"))
	_add(&"tent_dome", _at(s, Vector2(3.2, 3.0), _toward(Vector2(3.2, 3.0), fire)), Vector3(1.8, 1.0, 1.8), Color("4f8f8b"))
	for at: Vector2 in [Vector2(-2.3, -0.9), Vector2(2.2, -1.4)]:      # nach vorn bleibt der Blick aufs Feuer frei
		_add(&"log_bench", _at(s, at, _toward(at, fire)), Vector3(1.7, 0.42, 0.36))
	var chair := Vector2(0.3, 1.5)
	_add(&"camp_chair", _at(s, chair, _toward(chair, fire)), Vector3(0.6, 0.5, 0.6), RED)


func _lookout(s: Dictionary) -> void:
	_add(&"lookout", _at(s), Vector3(1.8, 4.2, 1.8))


func _hives(s: Dictionary) -> void:
	for i in 5:
		var at := Vector2((i - 2) * 1.15, 0.55 * absf(i - 2) * 0.6 + 0.4)
		_add(&"beehive", _at(s, at, (i - 2) * 0.12), Vector3(0.58, 1.2, 0.6), HIVES[i])
	_stake(s, Vector2(-1.6, -1.5), 0.25, tr("LOCAL CLUSTER\n5 nodes, 250,000 workers,\nzero layoffs"), 0.066, Palette.WHITE)


func _field(s: Dictionary) -> void:
	_add(&"scarecrow", _at(s, Vector2(0, -2.0)), Vector3(0.4, 2.0, 0.4), Color("6d86b8"))
	_bales(s, [Vector3(-4.6, 1.2, 0.4), Vector3(3.8, 2.8, 1.5), Vector3(-1.2, 5.0, 0.1), Vector3(5.6, -1.6, 0.9)])


func _hay(s: Dictionary) -> void:
	_bales(s, [Vector3(-2.8, 0.6, 0.3), Vector3(1.4, 2.6, 1.3), Vector3(3.2, -1.8, 0.2)])


func _bales(s: Dictionary, list: Array[Vector3]) -> void:
	for it in list:
		_add(&"hay_round", _lay(s, Vector2(it.x, it.y), it.z, 0.7), Vector3(1.7, 1.2, 1.1))


func _picnic(s: Dictionary) -> void:
	_add(&"picnic", _lay(s, Vector2.ZERO, 0.35, 1.0), Vector3.ZERO, RED if s == plan.first(&"picnic") else BLUE)


func _ring(s: Dictionary) -> void:
	_add(&"fallen_log", _lay(s, Vector2(0, 2.7), 0.15, 1.4), Vector3(3.6, 0.6, 0.6))
	for i in 11:
		var a := i * TAU / 11.0
		_add(&"toadstool", _at(s, Vector2.from_angle(a) * (1.55 + 0.12 * sin(i * 2.7)) + Vector2(0, -0.6), i * 1.9, 0.75 + 0.35 * absf(sin(i * 1.7))))
	# Bester Empfang im ganzen Tal
	_add(&"router", _lay(s, Vector2(0, -0.6), 0.3, 0.3))


func _henge(s: Dictionary) -> void:
	for k in 5:
		var a := k * TAU / 7.0 + PI * 0.5 - TAU * 2.0 / 7.0
		var mid := Vector2.from_angle(a) * 4.9
		var side := mid.orthogonal().normalized() * 0.98
		var turn := _toward(mid, Vector2.ZERO)
		var left := _at(s, mid + side, turn)
		var right := _at(s, mid - side, turn)
		_add(&"henge_rack", left, Vector3(1.2, 2.8, 0.7), STONE)
		_add(&"henge_rack", right, Vector3(1.2, 2.8, 0.7), STONE.darkened(0.08))
		if k != 1:
			var top := _at(s, mid, turn)
			top.origin.y = (left.origin.y + right.origin.y) * 0.5 + 2.93
			_add(&"henge_lintel", top, Vector3.ZERO, STONE)
	var fallen := _lay(s, Vector2.from_angle(PI * 0.5 - TAU / 7.0) * 7.0, 0.9, 1.4)
	_add(&"henge_lintel", fallen, Vector3(3.0, 0.45, 0.65), STONE)
	_notice(s, Vector2(3.4, -5.2), 0.25, tr("RACKHENGE"), tr("Raised around 1998\nby unknown sysadmins.\nPurpose: undocumented."), Color("6a8f5a"))


func _trail(s: Dictionary) -> void:
	var post := _at(s)
	_add(&"trail_post", post, Vector3(0.18, 2.2, 0.18))
	var goals: Array[Dictionary] = plan.scenes.filter(func(g: Dictionary) -> bool:
		return NAMES.has(g.id) and Vector2(g.pos).distance_to(s.pos) < 520.0)
	goals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(a.pos).distance_squared_to(s.pos) < Vector2(b.pos).distance_squared_to(s.pos))
	for i in mini(goals.size(), 3):
		var way := Vector2(goals[i].pos) - Vector2(s.pos)
		var xf := Transform3D(Basis(Vector3.UP, OutdoorPlan.facing(way)), post.origin + Vector3(0, 2.0 - i * 0.29, 0))
		_add(&"trail_board", xf)
		var text := "%s  %s" % [tr(NAMES[goals[i].id]), RoadBuilder.distance_text(way.length())]
		_text(xf, text, Vector3(0.112, 0, -0.60), 0.15, 1.2, Vector3.RIGHT)
		_text(xf, text, Vector3(0.068, 0, -0.60), 0.15, 1.2, Vector3.LEFT)


func _view(s: Dictionary) -> void:
	_add(&"stargazer", _at(s), Vector3(0.7, 1.4, 0.7), Color("3f6e8c"))


func _deer(s: Dictionary) -> void:
	var list: Array[Node3D] = []
	for i in 3:
		list.append(_own(&"stag" if s.stag and i == 0 else &"deer", _at(s, Vector2(i * 2.0 - 2.0, 0)), MID))
	if not s.stag:
		list[2].scale = Vector3.ONE * 0.72          # Kitz
	var away: Array[Vector2] = s.away
	life.add(OutdoorLife.Deer.new(list, s.pos, away), _at(s).origin, MID)


# --- Wüste ------------------------------------------------------------------------------

func _crater(s: Dictionary) -> void:
	var sand: Color = spots.layout.color(s.pos.x, s.pos.y)
	var xf := _lay(s, Vector2.ZERO, 0.0, 5.0)
	_add(&"crater", xf, Vector3.ZERO, sand)
	for i in 14:
		var a := i * TAU / 14.0
		block(xf * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 3.7, 0.24, sin(a) * 3.7)), Vector3(1.0, 0.6, 1.8))
	var saucer := xf * Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.26) * Basis(Vector3.BACK, -0.12), Vector3(0.1, 0.28, 0.2))
	block(saucer.translated_local(Vector3(0, 0.8, 0)), Vector3(3.0, 1.0, 3.0))
	var ship := _own(&"ufo", saucer, FAR)
	ship.name = "Ufo"
	var lamp := _lamp(xf * Vector3(0, 1.6, 0), Color("9dffc4"), 9.0)
	life.add(OutdoorLife.Saucer.new(ship.get_node(^"ufo_lights_a"), ship.get_node(^"ufo_lights_b"), lamp), xf.origin, FAR)
	# Neun Pfosten im Kreis; nach vorn bleibt eine Lücke
	for i in 8:
		var a := -PI * 0.5 + (i + 1) * TAU / 9.0
		var at := Vector2.from_angle(a) * 7.0
		var next := Vector2.from_angle(a + TAU / 9.0) * 7.0
		_add(&"cordon", _lay(s, at, _toward(at, next) - PI * 0.5, 1.0))
	_notice(s, Vector2(-2.9, -7.6), -0.1, tr("VALLEY COUNTY"), tr("This is a weather balloon.\nNothing to see here.\nPlease stop filming."), Color("c9503f"))


func _caravan(s: Dictionary) -> void:
	# Türseite (+X) schaut zur Straße
	var xf := _at(s, Vector2(0, 0.9), PI * 0.5)
	_add(&"caravan", xf, Vector3.ZERO, Color("4f9a96"))
	block(xf.translated_local(Vector3(0, 1.45, 0)), Vector3(2.1, 2.0, 4.1))
	block(xf.translated_local(Vector3(0.05, 0.5, -2.4)), Vector3(0.5, 0.9, 0.9))
	_add(&"camp_chair", _at(s, Vector2(-1.0, -2.7), 0.35), Vector3(0.6, 0.5, 0.6), RED)
	_stake(s, Vector2(-2.6, -2.2), 0.2, tr("WILL PROMPT\nFOR FOOD"), 0.14)


func _sunk_rack(s: Dictionary) -> void:
	var at := OutdoorPlan.local(s, Vector2(0, 0.3))
	_add(&"sunk_rack", _at(s), Vector3(1.3, 1.9, 1.1))
	_add(&"sand_drift", _lay(s, Vector2(0.05, 0.3), 0.0, 1.4), Vector3.ZERO, spots.layout.color(at.x, at.y))


func _dish(s: Dictionary) -> void:
	_add(&"dish", _at(s, Vector2(0, 0.6)), Vector3(2.1, 0.55, 2.1))
	block(_at(s, Vector2(0, 0.6)).translated_local(Vector3(0, 1.5, 0)), Vector3(0.7, 3.0, 0.7))
	_stake(s, Vector2(1.9, -1.9), -0.2, tr("DO NOT ADJUST\nFamily of three inside"), 0.078, Palette.WHITE)


func _solar(s: Dictionary) -> void:
	var xf := _at(s)
	_add(&"solar_test", xf)
	block(xf.translated_local(Vector3(0, 0.75, 0)), Vector3(2.0, 1.5, 0.7))
	block(xf.translated_local(Vector3(2.05, 0.35, 0.45)), Vector3(0.9, 0.7, 0.6))
	_text(xf, tr("100% GREEN*"), Vector3(-1.62, 1.19, -0.361), 0.2, 1.0, Vector3.FORWARD, Vector3.UP, Color("2f7a52"))
	_text(xf, tr("*generator not pictured"), Vector3(-1.62, 0.965, -0.361), 0.08, 1.0)


func _bones(s: Dictionary) -> void:
	_add(&"cow_bones", _lay(s, Vector2(0.3, 0.3), PI * 0.42, 1.2))
	_perch(s, Vector2(-2.1, 1.0), -0.5)
	_stake(s, Vector2(2.1, -1.4), -0.2, tr("HERE LIES\nTHE FREE TIER"), 0.13)


func _posts(s: Dictionary) -> void:
	_add(&"old_post", _at(s, Vector2(-2.0, 0.4), 0.2))
	_add(&"old_post", _at(s, Vector2(2.1, 0.2), 2.6))
	_perch(s, Vector2(0.0, 0.0), 0.1)


## Pfosten mit Geier obendrauf.
func _perch(s: Dictionary, at: Vector2, turn: float) -> void:
	var xf := _at(s, at, turn)
	_add(&"old_post", xf)
	var bird := _own(&"vulture", xf.translated_local(Vector3(0.055, 1.5, 0.02)), MID)
	life.add(OutdoorLife.Vulture.new(bird), xf.origin, NEAR)


# --- Fundstücke -------------------------------------------------------------------------

func _golden_gpu(s: Dictionary) -> void:
	var xf := _at(s)
	_add(&"golden_gpu", xf, Vector3(1.5, 0.9, 1.2))
	_plaque(xf, -1.02, tr("SOLD OUT\nsince launch day"))


func _cutter_stone(s: Dictionary) -> void:
	var xf := _at(s)
	_add(&"cutter_stone", xf, Vector3(1.4, 0.8, 1.1))
	_plaque(xf, -0.98, tr("Whoever draws this blade\nis the rightful intern."), 0.05)


func _plaque(xf: Transform3D, z: float, text: String, size := 0.072) -> void:
	var up := Vector3(0, sin(0.49), cos(0.49))
	_text(xf, text, Vector3(0, 0.292, z - 0.02) + Vector3(0, cos(0.49), -sin(0.49)) * 0.011, size, 0.64, Vector3(0, cos(0.49), -sin(0.49)), up)


func _gnome(s: Dictionary) -> void:
	var xf := _at(s)
	_add(&"gnome", xf)
	var card := xf * Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, 0.24), Vector3(0.52, 0.17, -0.13))
	_text(card, tr("ANYWHERE BUT\nTHE FRONT YARD"), Vector3(0, 0, -0.006), 0.07, 0.46)


func _backdoor(s: Dictionary) -> void:
	var xf := _at(s)
	_add(&"backdoor", xf, Vector3.ZERO, RED)
	for x: float in [-0.535, 0.535]:
		block(xf.translated_local(Vector3(x, 1.2, 0)), Vector3(0.14, 2.4, 0.22))
	_text(xf, tr("BACKDOOR"), Vector3(0, 2.505, -0.136), 0.22, 0.96, Vector3.FORWARD, Vector3.UP, Palette.WHITE)
	_text(xf, tr("Please wipe\nyour cookies"), Vector3(0.05, 0.036, -0.72), 0.13, 0.8, Vector3.UP, Vector3.BACK)


func _alien(s: Dictionary) -> void:
	var fire := Vector2(0, -0.7)
	_fire(_at(s, fire))
	var seat := _at(s, Vector2(0, 1.05))
	_add(&"log_bench", seat, Vector3(1.7, 0.42, 0.36))
	_add(&"alien", seat.translated_local(Vector3(0.1, 0.42, 0)))


# --- Himmel -----------------------------------------------------------------------------

## Der Ballon eines Mitbewerbers kreist langsam über dem Ort, hoch über allem, was dort steht.
func _balloon() -> void:
	var center: Vector2 = spots.layout.flat(&"wohngebiet").get("center", Vector2.ZERO)
	var top := 0.0
	for i in 12:
		var p := center + Vector2.from_angle(i * TAU / 12.0) * OutdoorMotion.BALLOON_AXES
		top = maxf(top, spots.layout.height(p.x, p.y))
	var node := _own(&"balloon", Transform3D(), 0.0, RED)
	node.name = "Ballon"
	var skin: Array[StandardMaterial3D] = []
	var swap := {}
	for part: Array in [["tint", RED], ["white", Palette.WHITE], ["ink", Palette.INK]]:
		var m := Palette.mat(part[1]).duplicate() as StandardMaterial3D
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.0
		swap[part[0]] = m
		skin.append(m)
	ModelLib.paint(node, swap)
	var cloth := _own(&"banner", Transform3D(Basis(), Vector3(0, -1.75, 0)), 0.0, RED)
	cloth.reparent(node, false)
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		var l := Shapes.label(tr("Opening soon*"), 128, Palette.INK)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.pixel_size = 1.0 / 128.0
		l.transform = Transform3D(Basis(Vector3.UP.cross(side), Vector3.UP, side), Vector3(0, -0.78, 0) + side * 0.085)
		cloth.add_child(l)
	var part := OutdoorLife.Balloon.new(node, center, top + 58.0, skin)
	life.add(part, Vector3(center.x, top, center.y), 4000.0)
