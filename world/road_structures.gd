class_name RoadStructures
extends Node3D
## Alles, was Straßen und Terrassen in die Höhe bringt: Brücken, Viadukt, Staumauer, Tunnel,
## Stützmauern, Freitreppen. Die Bauwerke entstehen aus denselben Höhen wie Gelände und
## Fahrbahn (ValleyLayout, RoadNetwork) und passen deshalb nach jeder Änderung der Karte.
## Die Fahrbahn selbst zeichnet RoadBuilder; hier kommt die Kollision darunter dazu.

const STONE := Color("e2d3bd")
const STONE_DARK := Color("cbb9a4")
const COPING := Color("f3ebdf")
const CREST_WALK := 0.07         ## Höhe des Gehstreifens auf der Staumauer über der Fahrbahn
const CONCRETE := Color("d5d3dc")
const CONCRETE_DARK := Color("bab8c8")
const RAIL := Color("7f86a8")
const TILE := Color("e9eef0")       ## Tunnelwand
const LAMP := Color("ffe9b8")
const CORAL := Color("f08f7f")      ## Hafenbrücke
const PATH := Color("e6dac6")

const DECK := 0.7                   ## Dicke der Fahrbahnplatte
const KERB := 0.12
const WALK := 0.55                  ## schmaler Gehstreifen neben der Fahrbahn
const PARAPET := Vector2(0.35, 0.85)   ## Brüstung: Dicke, Höhe
const STATION := 2.0
const OVERLAP := 3.0                ## so weit greift eine Brücke über ihre Widerlager hinaus
const TUNNEL_CLEAR := 0.7           ## Platz zwischen Fahrbahnrand und Tunnelwand
const TUNNEL_WALL := 3.4            ## senkrechte Wand, darüber das Gewölbe
const TUNNEL_TOP := 5.6
const PORTAL_DEPTH := 5.0

## Aussehen je Brücke: Bögen (Zahl), Stützen oder Schrägseile
const STYLES := {
	&"main": {"arches": 3, "color": STONE},
	&"birch": {"piers": 2, "color": CONCRETE},
	&"lakeshore": {"piers": 3, "color": CONCRETE},
	&"viaduct": {"arches": 6, "color": STONE},
	&"sunrise": {"cables": true, "color": CONCRETE},
}

## Stützmauern an den Terrassen: Linie von x0 bis x1, unterer und oberer Rand (z). Genau eine
## Zelle Gelände liegt dazwischen und verschwindet in der Mauer. gaps = Durchlässe (Treppen).
const WALLS := [
	{"x0": -96.0, "x1": 140.0, "low": 58.0, "high": 60.0, "gaps": [[-0.5, 4.5]]},
	{"x0": -96.0, "x1": 140.0, "low": 116.0, "high": 118.0, "gaps": [[-0.5, 4.5]]},
	{"x0": -96.0, "x1": 146.0, "low": 174.0, "high": 176.0, "gaps": [[-0.5, 4.5]]},
	{"x0": -96.0, "x1": 146.0, "low": 264.0, "high": 262.0, "gaps": []},
	# Flügel neben den Tunnelmündern
	{"x0": 160.0, "x1": 178.0, "low": 128.0, "high": 130.0, "gaps": []},
	{"x0": 190.0, "x1": 208.0, "low": 128.0, "high": 130.0, "gaps": []},
	{"x0": 160.0, "x1": 178.0, "low": 216.0, "high": 214.0, "gaps": []},
	{"x0": 190.0, "x1": 208.0, "low": 216.0, "high": 214.0, "gaps": []},
]
const WALL_MIN := 0.9               ## niedrigere Stufen bleiben Böschung
const WALL_CAP := 0.1               ## Mauerkrone über dem oberen Gelände

## Freitreppen „Hundred Steps“: Achse x, von z0 (unten) bis z1 (oben); die Wege dazwischen plant WayPlan
const STEPS_X := 2.0
const STEPS_WIDTH := 3.6
const STEPS := [Vector2(45, 60), Vector2(103, 118), Vector2(161, 176)]

var layout: ValleyLayout
var net: RoadNetwork
var _air: TunnelAir               ## ein Hall für alle Tunnel


func _init(valley: ValleyLayout) -> void:
	layout = valley
	net = valley.roads
	name = "Bauwerke"


func _ready() -> void:
	for ri in net.roads.size():
		for sp: Dictionary in net.roads[ri].spans:
			match sp.kind:
				RoadNetwork.BRIDGE:
					_bridge(ri, sp)
				RoadNetwork.DAM:
					_dam()
				RoadNetwork.TUNNEL:
					_tunnel(ri, sp)
				RoadNetwork.PIER:
					_pier_wall(ri, sp)
	for i in WALLS.size():
		_retaining_wall(WALLS[i], i)
	_steps()


# --- Hilfen -----------------------------------------------------------------------------------

static func _stations(from: float, to: float, step := STATION) -> PackedFloat32Array:
	var n := maxi(1, ceili((to - from) / step))
	var out := PackedFloat32Array()
	for i in n + 1:
		out.append(lerpf(from, to, float(i) / n))
	return out


## Punkt neben der Straßenmitte: side > 0 = rechts in Straßenrichtung, y = absolute Höhe.
func _at(ri: int, s: float, side: float, y: float) -> Vector3:
	var p := net.point_at(ri, s)
	var d := net.direction_at(ri, s)
	return Vector3(p.x - d.y * side, y, p.y + d.x * side)


## Rechteckiger Querschnitt von side0 bis side1, y0 bis y1.
func _section(ri: int, s: float, side0: float, side1: float, y0: float, y1: float) -> PackedVector3Array:
	return PackedVector3Array([_at(ri, s, side0, y0), _at(ri, s, side1, y0), _at(ri, s, side1, y1), _at(ri, s, side0, y1)])


# --- Brücken ----------------------------------------------------------------------------------

## Bogenlängen, an denen Pfeiler oder Pylone einer Brücke stehen.
static func supports(road: StringName, sp: Dictionary) -> PackedFloat32Array:
	var style: Dictionary = STYLES.get(road, {"piers": 2})
	var from: float = sp.from - OVERLAP
	var length: float = sp.to + OVERLAP - from
	var out := PackedFloat32Array()
	if style.has("cables"):
		out.append_array([from + length * 0.24, from + length * 0.76])
	for i in range(1, int(style.get("arches", 0))):
		out.append(from + length * i / int(style.arches))
	for i in int(style.get("piers", 0)):
		out.append(from + length * (i + 1) / (int(style.piers) + 1))
	return out


func _bridge(ri: int, sp: Dictionary) -> void:
	var r: Dictionary = net.roads[ri]
	var style: Dictionary = STYLES.get(r.id, {"piers": 2, "color": CONCRETE})
	var b := SolidBuilder.new()
	var from: float = sp.from - OVERLAP
	var to: float = sp.to + OVERLAP
	var half: float = r.half
	var outer := half + WALK + PARAPET.x
	var stops := _stations(from, to)
	var posts := supports(r.id, sp)
	var deck: Array[PackedVector3Array] = []
	for s in stops:
		var y := net.height_on(ri, s)
		deck.append(_section(ri, s, -outer, outer, y - DECK, y))
	b.loft(deck, style.color)
	for side: float in [-1.0, 1.0]:
		var walk: Array[PackedVector3Array] = []
		var wall: Array[PackedVector3Array] = []
		var cap: Array[PackedVector3Array] = []
		var skirt: Array[PackedVector3Array] = []
		for s in stops:
			var y := net.height_on(ri, s)
			walk.append(_section(ri, s, side * (half + 0.05), side * (half + WALK), y - 0.05, y + KERB))
			wall.append(_section(ri, s, side * (half + WALK), side * outer, y - 0.05, y + PARAPET.y))
			cap.append(_section(ri, s, side * (half + WALK - 0.06), side * (outer + 0.1), y + PARAPET.y, y + PARAPET.y + 0.14))
			skirt.append(_section(ri, s, side * (outer - 0.02), side * (outer + 0.14), y - 0.34, y - 0.06))
		b.loft(walk, CONCRETE_DARK)
		b.loft(wall, style.color)
		b.loft(cap, COPING, false)
		b.loft(skirt, COPING, false)
	if style.has("arches"):
		_arches(b, ri, from, to, outer - 0.25, int(style.arches), style.color)
	if style.has("piers"):
		_piers(b, ri, posts, outer)
	if style.has("cables"):
		_cables(b, ri, from, to, posts, outer)
	add_child(b.build("Bruecke_%s" % r.id))


## Gemauerte Bögen: Zwischen den Pfeilern läuft die Unterkante als Halbellipse.
func _arches(b: SolidBuilder, ri: int, from: float, to: float, half: float, count: int, color: Color) -> void:
	var length := to - from
	var bay := length / count
	var pier := clampf(bay * 0.16, 1.4, 2.6)
	for i in count:
		var a := from + bay * i + (0.0 if i == 0 else pier * 0.5)
		var c := from + bay * (i + 1) - (0.0 if i == count - 1 else pier * 0.5)
		var rings: Array[PackedVector3Array] = []
		var trim: Array[PackedVector3Array] = []
		var steps := 16
		for k in steps + 1:
			var t := -cos(PI * k / steps)             # dichter an den Pfeilern
			var s := lerpf(a, c, (t + 1.0) * 0.5)
			var top := net.height_on(ri, s) - DECK + 0.02
			var ground := _ground_under(ri, s, half)
			var rise := clampf(top - 0.9 - maxf(ground, ValleyLayout.WATER_LEVEL), 0.5, (c - a) * 0.55)
			var under := top - 0.9 - rise * (1.0 - sqrt(maxf(0.0, 1.0 - t * t)))
			rings.append(_section(ri, s, -half, half, under, top))
			trim.append(_section(ri, s, -half - 0.12, half + 0.12, under - 0.02, minf(under + 0.42, top)))
		b.loft(rings, color)
		b.loft(trim, COPING, false)
		if i > 0:
			_pier(b, ri, from + bay * i, pier, half, color)


func _pier(b: SolidBuilder, ri: int, s: float, width: float, half: float, color: Color) -> void:
	var top := net.height_on(ri, s) - DECK + 0.02
	var foot := _ground_under(ri, s, half) - 1.5
	var rings: Array[PackedVector3Array] = [
		_section(ri, s - width * 0.5, -half, half, foot, top), _section(ri, s + width * 0.5, -half, half, foot, top)]
	b.loft(rings, color)
	var base := maxf(foot + 1.5, ValleyLayout.WATER_LEVEL) + 0.7
	for band: Array in [[foot, base, 0.3], [top - 1.6, top - 1.3, 0.16]]:
		if band[1] - band[0] < 0.05 or band[1] > top:
			continue
		b.loft([_section(ri, s - width * 0.5 - band[2], -half - band[2], half + band[2], band[0], band[1]),
			_section(ri, s + width * 0.5 + band[2], -half - band[2], half + band[2], band[0], band[1])] as Array[PackedVector3Array], COPING, false)


## Rundpfeiler mit Querbalken.
func _piers(b: SolidBuilder, ri: int, posts: PackedFloat32Array, half: float) -> void:
	var beam := half - 0.08             # nicht bündig mit der Platte, sonst flimmern die Seiten
	for s in posts:
		var top := net.height_on(ri, s) - DECK
		b.loft([_section(ri, s - 0.6, -beam, beam, top - 0.6, top + 0.02), _section(ri, s + 0.6, -beam, beam, top - 0.6, top + 0.02)] as Array[PackedVector3Array], CONCRETE_DARK)
		for side: float in [-0.55, 0.55]:
			var foot := _at(ri, s, half * side, _ground_under(ri, s, half) - 1.5)
			b.rod(foot, Vector3(foot.x, top - 0.5, foot.z), 0.55, CONCRETE, 10, true)


## Schrägseilbrücke: zwei Torpylone, Seile fächern sich zur Fahrbahn auf.
func _cables(b: SolidBuilder, ri: int, from: float, to: float, posts: PackedFloat32Array, outer: float) -> void:
	var length := to - from
	for s in posts:
		var y := net.height_on(ri, s)
		var foot := _ground_under(ri, s, outer) - 2.0
		var top := y + 19.0
		var o := outer + 0.75
		for side: float in [-1.0, 1.0]:
			b.loft([_section(ri, s - 0.8, side * (o - 0.55), side * (o + 0.55), foot, top),
				_section(ri, s + 0.8, side * (o - 0.55), side * (o + 0.55), foot, top)] as Array[PackedVector3Array], CORAL)
			b.loft([_section(ri, s - 1.0, side * (o - 0.75), side * (o + 0.75), top, top + 0.5),
				_section(ri, s + 1.0, side * (o - 0.75), side * (o + 0.75), top, top + 0.5)] as Array[PackedVector3Array], COPING, false)
		for level: float in [top - 1.8, y + 8.0, y - DECK - 1.0]:
			b.loft([_section(ri, s - 0.55, -o, o, level, level + 1.0), _section(ri, s + 0.55, -o, o, level, level + 1.0)] as Array[PackedVector3Array], CORAL)
		for k in range(1, 7):
			for dir: float in [-1.0, 1.0]:
				var end := s + dir * k * length * 0.038
				if end < from + 0.5 or end > to - 0.5:
					continue
				for side: float in [-1.0, 1.0]:
					b.rod(_at(ri, s, side * o, top - 0.6 - k * 0.5), _at(ri, end, side * (outer - 0.1), net.height_on(ri, end) + PARAPET.y), 0.07, COPING, 5)


## Tiefster Boden unter der Straße (Mitte und beide Ränder), ohne die Straße selbst.
func _ground_under(ri: int, s: float, half: float) -> float:
	var low := INF
	for side: float in [-half, 0.0, half]:
		var p := _at(ri, s, side, 0.0)
		low = minf(low, layout.height(p.x, p.z))
	return low


# --- Staumauer --------------------------------------------------------------------------------

## Schwergewichtsmauer: oben die Straße, zum See senkrecht, zum Tal schräg mit Strebepfeilern.
func _dam() -> void:
	var b := SolidBuilder.new()
	var d: Dictionary = ValleyLayout.DAM
	var z: float = d.from.y
	var half: float = d.width * 0.5
	var y: float = d.crest
	var x0: float = d.from.x
	var x1: float = d.to.x
	var ring := func(x: float, lean: float, top: float, extra: float, back := 0.0) -> PackedVector3Array:
		var foot := layout.base_height(x, z + half + 9.0) - 2.0
		foot = minf(foot, layout.base_height(x, z - half - 1.0) - 2.0)
		return PackedVector3Array([Vector3(x, foot, z - half + back), Vector3(x, top, z - half + back),
			Vector3(x, top, z + half + extra), Vector3(x, foot, z + half + extra + (top - foot) * lean)])
	var rings: Array[PackedVector3Array] = []
	for x in _stations(x0, x1, 4.0):
		rings.append(ring.call(x, 0.42, y, 0.0))
	b.loft(rings, CONCRETE)
	# Strebepfeiler im Tal
	var x := x0 + 16.0
	while x <= x1 - 15.0:
		b.loft([ring.call(x - 0.9, 0.5, y - 1.2, 0.5, 0.5), ring.call(x + 0.9, 0.5, y - 1.2, 0.5, 0.5)] as Array[PackedVector3Array], CONCRETE_DARK, false)
		x += 16.0
	# Brüstungen mit Pfosten
	for side: float in [-1.0, 1.0]:
		var o := z + side * (half - 0.2)
		b.box(Vector3((x0 + x1) * 0.5, y + 0.45, o), Vector3(x1 - x0, 0.9, 0.4), CONCRETE)
		b.box(Vector3((x0 + x1) * 0.5, y + 0.97, o), Vector3(x1 - x0, 0.16, 0.6), COPING, Basis.IDENTITY, false)
		var px := x0 + 8.0
		while px < x1:
			b.box(Vector3(px, y + 0.65, o), Vector3(0.8, 1.3, 0.7), COPING, Basis.IDENTITY, false)
			px += 16.0
		# An beiden Enden schließt ein kräftigerer Pfosten die Brüstung ab
		for end: float in [x0 + 0.35, x1 - 0.35]:
			b.box(Vector3(end, y + 0.55, o), Vector3(1.0, 1.5, 0.9), COPING)
			b.box(Vector3(end, y + 1.36, o), Vector3(1.2, 0.14, 1.1), CONCRETE, Basis.IDENTITY, false)
		# Gehstreifen neben der Fahrbahn: liegt über Krone und Wiese, die hier gleich hoch sind
		var walk: Array[PackedVector3Array] = []
		for wx: float in [x0 - 0.4, x1 + 0.4]:
			var strip := PackedVector3Array()
			for c: Vector2 in [Vector2(3.02, -0.25), Vector2(3.14, CREST_WALK), Vector2(half - 0.3, CREST_WALK), Vector2(half - 0.3, -0.25)]:
				strip.append(Vector3(wx, y + c.y, z + side * c.x))
			if side < 0.0:
				strip.reverse()
			walk.append(strip)
		b.loft(walk, COPING)
	add_child(b.build("Staumauer"))


## Mole: gemauerter Damm ins Hafenbecken, am Kopf ein runder Platz für den Leuchtturm.
func _pier_wall(ri: int, sp: Dictionary) -> void:
	var b := SolidBuilder.new()
	var bottom: float = ValleyLayout.BASIN.depth - 1.0
	var y := net.height_on(ri, sp.to)
	var outer: float = net.roads[ri].half + 1.6
	# Die ersten Meter steigen noch: über die Kaimauer hinweg
	var body: Array[PackedVector3Array] = []
	for s in _stations(sp.from - 3.0, sp.to + 0.5, 4.0):
		body.append(_section(ri, s, -outer - 0.8, outer + 0.8, bottom, net.height_on(ri, s)))
	b.loft(body, STONE)
	for side: float in [-1.0, 1.0]:
		var rail: Array[PackedVector3Array] = []
		for s in _stations(sp.from, sp.to - 2.0, 4.0):
			var top := net.height_on(ri, s)
			rail.append(_section(ri, s, side * (outer + 0.1), side * (outer + 1.0), top - 0.3, top + 0.4))
		b.loft(rail, COPING)
	var head := _at(ri, sp.to, 0.0, 0.0) + Vector3(0, 0, -6.0)
	for ring: Array in [[11.0, bottom, y, STONE], [11.3, y - 0.35, y - 0.02, COPING]]:
		var rings: Array[PackedVector3Array] = []
		for h: float in [ring[1], ring[2]]:
			var pts := PackedVector3Array()
			for k in 20:
				pts.append(head + Vector3(cos(TAU * k / 20.0) * ring[0], h, sin(TAU * k / 20.0) * ring[0]))
			rings.append(pts)
		b.loft(rings, ring[3])
	add_child(b.build("Mole"))


# --- Tunnel -----------------------------------------------------------------------------------

func _tunnel(ri: int, sp: Dictionary) -> void:
	var b := SolidBuilder.new()
	var r: Dictionary = net.roads[ri]
	var inner: float = r.half + TUNNEL_CLEAR
	var from: float = sp.from - 3.0
	var to: float = sp.to + 3.0
	var profile := _vault(inner)
	var stops := _stations(from, to, 8.0)
	for i in stops.size() - 1:
		var mid := _at(ri, (stops[i] + stops[i + 1]) * 0.5, 0.0, net.height_on(ri, stops[i]) + 2.4)
		for k in profile.size() - 1:
			var y0 := net.height_on(ri, stops[i])
			var y1 := net.height_on(ri, stops[i + 1])
			var a := _at(ri, stops[i], profile[k].x, y0 + profile[k].y)
			var c := _at(ri, stops[i + 1], profile[k + 1].x, y1 + profile[k + 1].y)
			var color := CONCRETE if profile[k].y > TUNNEL_WALL - 0.1 and profile[k + 1].y > TUNNEL_WALL - 0.1 else TILE
			b.quad(a, _at(ri, stops[i], profile[k + 1].x, y0 + profile[k + 1].y), c,
				_at(ri, stops[i + 1], profile[k].x, y1 + profile[k].y), mid - (a + c) * 0.5, color, true)
	# Boden: genau auf Fahrbahnhöhe
	var floor_: Array[PackedVector3Array] = []
	for s in _stations(from - 1.0, to + 1.0, 4.0):
		var y := net.height_on(ri, s)
		floor_.append(_section(ri, s, -inner - 0.6, inner + 0.6, y - 0.5, y))
	b.loft(floor_, CONCRETE_DARK)
	for side: float in [-1.0, 1.0]:
		var band: Array[PackedVector3Array] = []
		for s in stops:
			var y := net.height_on(ri, s)
			band.append(_section(ri, s, side * (inner - 0.04), side * (inner + 0.1), y + 1.0, y + 1.25))
		b.loft(band, CORAL, false)
	# Leuchten an der Decke, dazu ein paar echte Lichter
	var lights: Array[Vector3] = []
	var s := from + 6.0
	var n := 0
	while s < to - 3.0:
		var y := net.height_on(ri, s) + TUNNEL_TOP - 0.12
		b.loft([_section(ri, s, -0.35, 0.35, y - 0.12, y), _section(ri, s + 2.4, -0.35, 0.35, y - 0.12, y)] as Array[PackedVector3Array], LAMP, false)
		if n % 2 == 0:
			lights.append(_at(ri, s + 1.2, 0.0, y - 0.5))
		n += 1
		s += 9.0
	var node := b.build("Tunnel_%s" % r.id, {LAMP: 1.6})
	for p in lights:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = LAMP
		l.light_energy = 1.1
		l.omni_range = 13.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 20.0
		node.add_child(l)
	add_child(node)
	var axis := PackedVector3Array()
	for at in stops:
		axis.append(_at(ri, at, 0.0, net.height_on(ri, at)))
	if _air == null:
		_air = TunnelAir.new()
		add_child(_air)
	_air.tubes.append(TunnelTube.new(axis, inner, TUNNEL_TOP))
	for p: Dictionary in layout.portals():
		_portal(p, inner)


## Querschnitt der Tunnelröhre von links unten über das Gewölbe nach rechts unten.
static func _vault(inner: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-inner, -0.1), Vector2(-inner, TUNNEL_WALL)])
	for k in range(1, 8):
		var t := PI * k / 8.0
		out.append(Vector2(-cos(t) * inner, TUNNEL_WALL + sin(t) * (TUNNEL_TOP - TUNNEL_WALL)))
	out.append(Vector2(inner, TUNNEL_WALL))
	out.append(Vector2(inner, -0.1))
	return out


## Tunnelmund: Steinwand mit Bogen, füllt das Loch im Gelände und trägt oben eine Krone.
func _portal(p: Dictionary, inner: float) -> void:
	var b := SolidBuilder.new()
	var into := Vector3(p.into.x, 0, p.into.y)
	var right := Vector3(-into.z, 0, into.x)
	var mid := Vector3(p.pos.x, 0, p.pos.y)
	var y := net.road_height(mid.x - into.x * 4.0, mid.z - into.z * 4.0)
	var top := y + TUNNEL_TOP + 1.0
	for side: float in [-6.0, 0.0, 6.0]:
		var q := mid + into * 4.0 + right * side
		top = maxf(top, layout.height(q.x, q.z) + 0.5)
	var front := mid - into * 2.4
	var outer := 6.6
	var at := func(o: float, h: float, deep: float) -> Vector3: return front + right * o + into * deep + Vector3.UP * h
	# Mauerwerk rund um die Öffnung: Säulen bis zur Krone, je Bogenstück ein Block darüber
	var vault := _vault(inner)
	for side: float in [-1.0, 1.0]:
		b.loft([PackedVector3Array([at.call(side * inner, y - 1.0, 0.0), at.call(side * outer, y - 1.0, 0.0), at.call(side * outer, top, 0.0), at.call(side * inner, top, 0.0)]),
			PackedVector3Array([at.call(side * inner, y - 1.0, PORTAL_DEPTH), at.call(side * outer, y - 1.0, PORTAL_DEPTH), at.call(side * outer, top, PORTAL_DEPTH), at.call(side * inner, top, PORTAL_DEPTH)])] as Array[PackedVector3Array], STONE)
	for k in range(1, vault.size() - 2):
		var a := vault[k]
		var c := vault[k + 1]
		var rings: Array[PackedVector3Array] = []
		var trim: Array[PackedVector3Array] = []
		for deep: float in [0.0, PORTAL_DEPTH]:
			rings.append(PackedVector3Array([at.call(a.x, y + a.y, deep), at.call(c.x, y + c.y, deep), at.call(c.x, top, deep), at.call(a.x, top, deep)]))
		for deep: float in [-0.18, 0.3]:
			var ga := a + Vector2(a.x, a.y - 1.6).normalized() * 0.6
			var gc := c + Vector2(c.x, c.y - 1.6).normalized() * 0.6
			var ia := a - Vector2(a.x, a.y - 1.6).normalized() * 0.03          # ragt etwas in die Öffnung, sonst flimmert die Leibung
			var ic := c - Vector2(c.x, c.y - 1.6).normalized() * 0.03
			trim.append(PackedVector3Array([at.call(ia.x, y + ia.y, deep), at.call(ic.x, y + ic.y, deep), at.call(gc.x, y + gc.y, deep), at.call(ga.x, y + ga.y, deep)]))
		b.loft(rings, STONE)
		b.loft(trim, COPING, false)
	var basis := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	b.box(front + into * (PORTAL_DEPTH * 0.5 - 0.1) + Vector3.UP * (top + 0.15), Vector3(outer * 2.0 + 0.5, 0.3, PORTAL_DEPTH + 0.4), COPING, basis)
	b.box(front + into * 0.3 + Vector3.UP * (top + 0.75), Vector3(outer * 2.0, 0.9, 0.5), STONE, basis)
	b.box(front + into * 0.3 + Vector3.UP * (top + 1.25), Vector3(outer * 2.0 + 0.3, 0.16, 0.75), COPING, basis, false)
	add_child(b.build("Tunnelmund"))


# --- Stützmauern ------------------------------------------------------------------------------

## Mauer entlang x: Vorderseite am unteren Rand, Krone bis über den oberen. Wo der Hang ohne
## Stufe ausläuft oder eine Straße hindurchführt, hört sie von selbst auf.
func _retaining_wall(w: Dictionary, index: int) -> void:
	var b := SolidBuilder.new()
	var out: float = signf(w.low - w.high)                 # Blickrichtung (z)
	var run: Array[Vector3] = []                           # (x, unten, oben)
	var x: float = w.x0
	var any := false
	while x <= w.x1 + 0.01:
		var p := Vector3(x, layout.height(x, w.low), layout.height(x, w.high))
		if p.z - p.y >= WALL_MIN and not _in_gap(x, w.gaps):
			run.append(p)
		else:
			any = _wall_run(b, w, run, out) or any
			run = []
		x += ValleyLayout.SPACING
	any = _wall_run(b, w, run, out) or any
	if any:
		add_child(b.build("Stuetzmauer_%d" % index))


static func _in_gap(x: float, gaps: Array) -> bool:
	for g: Array in gaps:
		if x > g[0] and x < g[1]:
			return true
	return false


func _wall_run(b: SolidBuilder, w: Dictionary, run: Array[Vector3], out: float) -> bool:
	if run.size() < 2:
		return false
	var face: float = w.low + out * 0.1
	var back: float = w.high - out * 0.4
	var wall: Array[PackedVector3Array] = []
	var cap: Array[PackedVector3Array] = []
	for p in run:
		var top := p.z + WALL_CAP
		wall.append(PackedVector3Array([Vector3(p.x, p.y - 1.5, face), Vector3(p.x, top, face), Vector3(p.x, top, back), Vector3(p.x, p.y - 1.5, back)]))
		cap.append(PackedVector3Array([Vector3(p.x, top - 0.16, face + out * 0.18), Vector3(p.x, top + 0.14, face + out * 0.18),
			Vector3(p.x, top + 0.14, face - out * 0.45), Vector3(p.x, top - 0.16, face - out * 0.45)]))
	# An den Enden steht die Abdeckung etwas über, sonst läge sie mit der Stirnseite in einer Ebene
	var along := signf(run[run.size() - 1].x - run[0].x) * 0.05
	for k in 4:
		cap[0][k].x -= along
		cap[cap.size() - 1][k].x += along
	b.loft(wall, STONE)
	b.loft(cap, COPING)
	for i in run.size():
		var p := run[i]
		var tall := p.z - p.y
		if i % 5 == 2 and tall > 1.6:
			b.box(Vector3(p.x, p.y + tall * 0.5 - 0.4, face + out * 0.18), Vector3(1.1, tall + 0.7, 0.45), STONE_DARK, Basis.IDENTITY, false)
	_railing(b, run, face - out * 0.14)
	return true


## Geländer auf der Mauerkrone, wo es tief hinuntergeht.
func _railing(b: SolidBuilder, run: Array[Vector3], z: float) -> void:
	for i in run.size():
		var p := run[i]
		if p.z - p.y < 1.4:
			continue
		var foot := Vector3(p.x, p.z + WALL_CAP + 0.1, z)
		b.rod(foot, foot + Vector3.UP * 1.0, 0.05, RAIL)
		if i + 1 < run.size() and run[i + 1].z - run[i + 1].y >= 1.4:
			var q := run[i + 1]
			var next := Vector3(q.x, q.z + WALL_CAP + 0.1, z)
			for h: float in [0.5, 1.0]:
				b.rod(foot + Vector3.UP * h, next + Vector3.UP * h, 0.04, RAIL)
			b.bumper((foot + next) * 0.5 + Vector3.UP * 0.5, Vector3(q.x - p.x, 1.1, 0.12))


# --- Freitreppen ------------------------------------------------------------------------------

func _steps() -> void:
	var b := SolidBuilder.new()
	for f: Vector2 in STEPS:
		_flight(b, f.x, f.y)
	add_child(b.build("Hundred_Steps"))


## Ein Treppenlauf: Stufen fürs Auge, darunter eine glatte Rampe als Kollision (Blobs und
## Sackkarren stolpern nicht), Wangen mit Handlauf.
func _flight(b: SolidBuilder, z0: float, z1: float) -> void:
	var y0 := layout.height(STEPS_X, z0)
	var y1 := layout.height(STEPS_X, z1)
	var count := roundi((y1 - y0) / 0.175)
	var half := STEPS_WIDTH * 0.5
	var foot := y0 - 1.0
	# Jede Stufe ist ein eigener Block bis kurz unter die nächste; die Flanken stecken in den Wangen.
	# Ineinander verschachtelte Blöcke hätten deckungsgleiche Seiten, und die flimmern.
	for i in count:
		var a := lerpf(z0, z1, float(i) / count)
		var c := minf(lerpf(z0, z1, float(i + 1) / count) + 0.03, z1)
		var top := lerpf(y0, y1, float(i + 1) / count)
		b.box(Vector3(STEPS_X, (foot + top) * 0.5, (a + c) * 0.5), Vector3(STEPS_WIDTH + 0.1, top - foot, c - a), COPING if i % 2 == 0 else PATH, Basis.IDENTITY, false)
	var length := Vector2(z1 - z0, y1 - y0).length()
	var tilt := Basis(Vector3.RIGHT, -atan2(y1 - y0, z1 - z0))
	b.bumper(Vector3(STEPS_X, (y0 + y1) * 0.5, (z0 + z1) * 0.5) - tilt.y * 0.2, Vector3(STEPS_WIDTH, 0.4, length + 0.3), tilt)
	for side: float in [-1.0, 1.0]:
		var x0 := STEPS_X + side * half
		var x1 := STEPS_X + side * (half + 0.4)
		b.loft([PackedVector3Array([Vector3(x0, foot, z0 - 0.3), Vector3(x1, foot, z0 - 0.3), Vector3(x1, y0 + 0.45, z0 - 0.3), Vector3(x0, y0 + 0.45, z0 - 0.3)]),
			PackedVector3Array([Vector3(x0, foot, z1), Vector3(x1, foot, z1), Vector3(x1, y1 + 0.45, z1), Vector3(x0, y1 + 0.45, z1)])] as Array[PackedVector3Array], STONE)
		var xm := (x0 + x1) * 0.5
		b.rod(Vector3(xm, y0 + 1.15, z0 - 0.2), Vector3(xm, y1 + 1.15, z1 - 0.1), 0.05, RAIL)
		for k in 5:
			var t := k / 4.0
			var z := lerpf(z0 - 0.1, z1 - 0.2, t)
			var y := lerpf(y0, y1, t)
			b.rod(Vector3(xm, y + 0.4, z), Vector3(xm, y + 1.15, z), 0.04, RAIL)
