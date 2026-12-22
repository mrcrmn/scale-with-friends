class_name PowerStationPlan
extends RefCounted
## Maße, Kollision, Zaun und Gerüst des Kraftwerks, ohne Nodes. Alles lokal zu PowerStation: x Ost, z Süd,
## Tor bei +X. Dieselben Maße stehen in tools/blender/power_station_shell.py und power_station_inside.py.

const FILE := "power_station.glb"
const TOWERS: Array[Vector3] = [Vector3(-34, 0, -26), Vector3(0, 0, -26)]
const TOWER_H := 42.0
const REACTOR := Vector3(-32, 0, 30)
const REACTOR_R := 12.0
const HALL := Rect2(-18, 20, 40, 20)
const ANNEX := Rect2(-8, 10, 15, 10)
const FLOOR_Y := 0.02
const UPPER := 3.6                       ## Boden des Leitstands
const WALL := 0.4
const TOP := 12.0                        ## so hoch reicht die Kollision der Hallenwände
const POOL := Vector3(-32, 0.78, 30)     ## Wasserspiegel
const POOL_R := 5.6
const BRIDGE_YAW := deg_to_rad(42.0)     ## Lademaschine über dem Becken
const CRANE := Vector3(20.5, 36.0, 4.0)  ## Drehkranz
const BARRIER := Vector3(41.2, 1.0, 24.3)
const ROTOR := Vector3(0, 2.6, 32)
const RODS := Vector3(-32, 8.2, 30)
const STACK := Vector3(-15, 0, 5)
const BUTTON := Vector3(0.2, 4.45, 19.42)
const VENTS: Array[Vector3] = [Vector3(-10, 17, 30), Vector3(-2, 17, 30), Vector3(6, 17, 30), Vector3(14, 17, 30)]

## Zaun: Linienzüge (x, z). Im Westen schließt das Umspannwerk die Lücke.
const FENCE: Array[Array] = [
	[Vector2(44, 14.4), Vector2(44, 0), Vector2(32, -29), Vector2(17, -37), Vector2(6, -41.4), Vector2(-50, -41.4), Vector2(-50, -19.6)],
	[Vector2(-50, 19.6), Vector2(-50, 44), Vector2(32.4, 44), Vector2(33.2, 34.2), Vector2(44, 32.2), Vector2(44, 25.6)],
]
const PANEL := 3.0
## Felder des Zauns, die in der Ruine fehlen (Loch zum Durchschlüpfen) oder schief hängen
const HOLES := [9, 57]
const LEANING := {4: 0.3, 10: -0.5, 21: 0.25, 38: -0.35, 58: 0.45, 66: 0.2}

const BAY := Vector3(2.5, 2.0, 0.9)      ## ein Gerüstfeld


## Grundflächen der Gebäude in Weltkoordinaten (x/z), für Karte und Navi
static func buildings() -> Array[Rect2]:
	var at := Vector2(TownPlan.POWER_STATION.x, TownPlan.POWER_STATION.z)
	return [Rect2(HALL.position + at, HALL.size), Rect2(ANNEX.position + at, ANNEX.size),
		Rect2(at + Vector2(REACTOR.x - 11.0, REACTOR.z - 11.0), Vector2(22, 22)), Rect2(at + Vector2(-43, 5), Vector2(18, 7))]


# --- Zaun und Gerüst -----------------------------------------------------------------------------------

## Zaunfelder: {xf (Mitte unten, x entlang des Zauns), width, index}
static func fence() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for run in FENCE:
		for i in run.size() - 1:
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			var n := maxi(1, roundi(a.distance_to(b) / PANEL))
			var d := (b - a) / n
			for k in n:
				var m := a + d * (k + 0.5)
				var basis := Basis(Vector3.UP, atan2(-d.y, d.x)).scaled_local(Vector3(d.length() / PANEL, 1.0, 1.0))
				out.append({"xf": Transform3D(basis, Vector3(m.x, 0.0, m.y)), "width": d.length(), "index": out.size()})
	return out


## Pfosten zwischen den Feldern
static func posts() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for run in FENCE:
		for i in run.size() - 1:
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			var n := maxi(1, roundi(a.distance_to(b) / PANEL))
			for k in n + (1 if i == run.size() - 2 else 0):
				var m := a.lerp(b, float(k) / n)
				out.append(Transform3D(Basis(Vector3.UP, atan2(-(b - a).y, (b - a).x)), Vector3(m.x, 0.0, m.y)))
	return out


static func tower_radius(y: float) -> float:
	return 8.2 * sqrt(1.0 + pow((y - 31.0) / 21.1, 2.0))


## Gerüstfelder je Bauabschnitt: {xf, stage, top (Höhe des Felds)}; von unten nach oben sortiert.
static func scaffold() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for level in 5:
		for i in 16:
			_bay(out, &"hall", Transform3D(Basis(), Vector3(HALL.position.x + (i + 0.5) * BAY.x, level * BAY.y, HALL.end.y + 0.95)))
		for i: int in [0, 1, 6, 7]:
			_bay(out, &"hall", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(HALL.end.x + (0.15 if i < 2 else 0.15), level * BAY.y, HALL.end.y - (i + 0.5) * BAY.x)))
	for level in 9:
		for i in 9:
			_ring(out, &"reactor", REACTOR, 13.4, deg_to_rad(218.0) + i * 2.0 * atan(BAY.x * 0.5 / 13.4), level * BAY.y)
	for t in 2:
		for level in 20:
			var y := level * BAY.y
			var r := maxf(tower_radius(maxf(y, 5.0)), tower_radius(y + BAY.y)) + (0.4 if y < 31.0 or y > 35.0 else 1.35)
			for i in 5:
				_ring(out, &"towers", TOWERS[t], r, deg_to_rad(-62.0 if t == 1 else -80.0) + (i - 2) * 2.0 * atan(BAY.x * 0.5 / r), y)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.top < b.top)
	return out


static func _ring(out: Array[Dictionary], stage: StringName, c: Vector3, r: float, angle: float, y: float) -> void:
	_bay(out, stage, Transform3D(Basis(Vector3.UP, angle + PI * 0.5), c + Vector3(cos(angle) * r, y, -sin(angle) * r)))


static func _bay(out: Array[Dictionary], stage: StringName, xf: Transform3D) -> void:
	out.append({"xf": xf, "stage": stage, "top": xf.origin.y + BAY.y})


## Steht dieses Gerüstfeld bei diesem Fortschritt? Es wächst der Arbeit voraus und verschwindet danach.
static func bay_stands(bay: Dictionary, fresh: float) -> bool:
	if fresh <= 0.0 or fresh >= 1.0:
		return false
	var height := {&"hall": 10.0, &"reactor": 18.0, &"towers": 40.0}[bay.stage] as float
	return bay.top <= height * minf(fresh * 2.2, 1.0) + 1.0


# --- Kollision -----------------------------------------------------------------------------------------

## Alle Körper: {"round" (Zylinder statt Quader), "xf", "size" (bei Zylindern Radius, Höhe, –),
## "when" (&"" immer, &"ruin" nur Ruine, &"site" nur Baustelle, &"mended" nicht in der Ruine)}
static func solids() -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	_hall(o)
	_annex(o)
	_reactor(o)
	_yard(o)
	_gate(o)
	_ruin(o)
	_site(o)
	return o


static func _put(o: Array[Dictionary], at: Vector3, size: Vector3, when := &"", rot := Vector3.ZERO) -> void:
	o.append({"round": false, "xf": Transform3D(Basis.from_euler(rot), at), "size": size, "when": when})


## Quader von Ecke zu Ecke
static func _span(o: Array[Dictionary], a: Vector3, b: Vector3, when := &"") -> void:
	_put(o, (a + b) * 0.5, (b - a).abs(), when)


static func _round(o: Array[Dictionary], foot: Vector3, radius: float, height: float, when := &"") -> void:
	o.append({"round": true, "xf": Transform3D(Basis(), foot + Vector3.UP * height * 0.5), "size": Vector3(radius, height, 0.0), "when": when})


## Dünne Rampe, deren Oberseite von a nach b läuft (Höhe steigt entlang x oder z)
static func _ramp(o: Array[Dictionary], a: Vector3, b: Vector3, width: float, lift := 0.0, thick := 0.2, when := &"") -> void:
	var d := b - a
	var basis := Basis.looking_at(-d.normalized(), Vector3.UP)       # +Z zeigt von a nach b
	var at := (a + b) * 0.5 + basis.y * (lift - thick * 0.5)
	o.append({"round": false, "xf": Transform3D(basis, at), "size": Vector3(width, thick, d.length()), "when": when})


static func _hall(o: Array[Dictionary]) -> void:
	var x0 := HALL.position.x
	var x1 := HALL.end.x
	var z0 := HALL.position.y
	var z1 := HALL.end.y
	_span(o, Vector3(x0, FLOOR_Y - 0.5, z0), Vector3(x1 + 0.3, FLOOR_Y, z1))
	_span(o, Vector3(x0, 0, z1 - WALL), Vector3(x1, TOP, z1))
	# Nordwand: Seitentür, offene Pausenecke, darüber Fenster und Tür des Leitstands
	for s: Array in [[x0, -16.2, 0.0, TOP], [-16.2, -14.8, 2.45, TOP], [-14.8, -7.4, 0.0, TOP], [-7.4, 5.1, 3.05, TOP],
			[5.1, 6.5, 3.05, UPPER], [5.1, 6.5, 5.95, TOP], [6.5, x1, 0.0, TOP]]:
		_span(o, Vector3(s[0], s[2], z0), Vector3(s[1], s[3], z0 + WALL))
	for s: Array in [[z0, 27.0, 0.0], [27.0, 33.0, 5.2], [33.0, z1, 0.0]]:
		_span(o, Vector3(x1 - WALL, s[2], s[0]), Vector3(x1, TOP, s[1]))
	for s: Array in [[z0, 28.8, 0.0], [28.8, 31.2, 2.9], [31.2, z1, 0.0]]:
		_span(o, Vector3(x0, s[2], s[0]), Vector3(x0 + WALL, TOP, s[1]))
	# Tonnendach in fünf Streifen
	var arc := func(z: float) -> float: return 10.5 + 3.4 * maxf(0.0, 1.0 - pow((z - 30.0) / 10.6, 2.0))
	for i in 5:
		var a := z0 + i * 4.0
		_ramp(o, Vector3(2.0, arc.call(a) + 0.15, a), Vector3(2.0, arc.call(a + 4.0) + 0.15, a + 4.0), x1 - x0 + 1.0)
	for z: float in [26.78, 33.22]:                                               # Torpfosten
		_span(o, Vector3(x1 - 0.1, 0, z - 0.25), Vector3(x1 + 0.95, 5.2, z + 0.25))
	# Turbine auf ihrem Sockel, mit Geländer; die Treppe im Süden führt zwischen Turbine und Generator
	_span(o, Vector3(-13, 0, 28.9), Vector3(15, 0.9, 35.1))
	_ramp(o, Vector3(5.9, 0.0, 36.25), Vector3(5.9, 0.9, 35.1), 1.4)
	for s: Array in [[-13.0, 28.95, 15.0, 29.05], [6.6, 34.95, 15.0, 35.05], [-13.0, 34.95, 5.2, 35.05], [14.85, 28.95, 14.95, 35.05], [-12.95, 28.95, -12.85, 35.05]]:
		_span(o, Vector3(s[0], 0.9, s[1]), Vector3(s[2], 1.85, s[3]))
	_put(o, Vector3(-10.35, 2.5, 32), Vector3(3.7, 3.2, 2.7))
	for x: float in [-4.45, 2.45]:
		_put(o, Vector3(x, 2.8, 32), Vector3(5.7, 3.8, 4.5))
	_put(o, Vector3(9.6, 2.8, 32), Vector3(5.8, 3.9, 3.3))
	_put(o, Vector3(13.9, 2.0, 32), Vector3(1.4, 2.8, 1.6))
	_put(o, Vector3(1.0, 2.6, 32), Vector3(28.0, 0.7, 0.8))                       # Welle
	for v in PowerStation.VALVES:
		_round(o, Vector3(v.origin.x, 0, v.origin.z + 0.55), 0.38, 3.0)
	# Südseite: Pumpen, Werkbank, Regal, Fässer
	for x: float in [-9.0, -2.0, 2.9]:
		_put(o, Vector3(x, 0.8, 38.0), Vector3(3.6, 1.6, 1.3))
	_put(o, Vector3(11.6, 0.6, 39.05), Vector3(3.0, 1.2, 1.0))
	_put(o, Vector3(17.9, 1.2, 39.0), Vector3(3.9, 2.4, 0.9))
	_round(o, Vector3(-15.4, 0, 38.5), 1.05, 0.95)
	_put(o, Vector3(19.0, 1.1, 20.85), Vector3(4.2, 2.2, 0.9))                    # Schaltschränke
	_put(o, Vector3(-11.6, 1.1, 20.85), Vector3(4.2, 2.2, 0.9))
	# Treppe und Podest zum Leitstand
	_ramp(o, Vector3(15.0, 0.0, 21.2), Vector3(7.4, UPPER, 21.2), 1.5)
	_ramp(o, Vector3(15.0, 0.0, 21.88), Vector3(7.4, UPPER, 21.88), 0.08, 1.0, 1.0)
	_span(o, Vector3(4.6, UPPER - 0.16, 20.4), Vector3(7.4, UPPER, 21.95))
	_span(o, Vector3(4.6, UPPER, 21.82), Vector3(7.4, UPPER + 1.05, 21.92))
	_span(o, Vector3(4.6, UPPER, 20.4), Vector3(4.7, UPPER + 1.05, 21.92))
	_put(o, Vector3(4.7, 1.7, 21.8), Vector3(0.2, 3.4, 0.2))
	_put(o, Vector3(7.3, 1.7, 21.8), Vector3(0.2, 3.4, 0.2))


static func _annex(o: Array[Dictionary]) -> void:
	var x0 := ANNEX.position.x
	var x1 := ANNEX.end.x
	var z0 := ANNEX.position.y
	var z1 := ANNEX.end.y
	_span(o, Vector3(x0, 0, z0), Vector3(x1, 7.5, z0 + 0.3))
	_span(o, Vector3(x0, 0, z0), Vector3(x0 + 0.3, 7.5, z1))
	_span(o, Vector3(x1 - 0.3, 0, z0), Vector3(x1, 7.5, z1))
	_span(o, Vector3(x0, FLOOR_Y - 0.5, z0), Vector3(x1, FLOOR_Y, z1 + 0.1))
	_span(o, Vector3(x0, UPPER - 0.35, z0), Vector3(x1, UPPER, z1 + 0.45))
	_span(o, Vector3(x0, 7.2, z0), Vector3(x1, 7.6, z1))
	for x: float in [-3.0, 2.2]:
		_put(o, Vector3(x, 1.6, 19.9), Vector3(0.42, 3.2, 0.42))
	# Pausenecke
	_span(o, Vector3(-7.7, 0, 10.5), Vector3(-6.9, 2.1, 15.2))
	_put(o, Vector3(-7.25, 0.95, 16.1), Vector3(0.8, 1.9, 1.0))
	_put(o, Vector3(-1.6, 0.4, 14.6), Vector3(2.0, 0.8, 1.1))
	for c: Vector2 in [Vector2(-2.0, 13.5), Vector2(-1.0, 13.45), Vector2(-2.1, 15.7), Vector2(-0.4, 15.9)]:
		_round(o, Vector3(c.x, 0, c.y), 0.24, 0.6)
	_put(o, Vector3(1.2, 0.5, 10.65), Vector3(3.7, 1.0, 0.7))
	_put(o, Vector3(4.05, 0.95, 10.72), Vector3(0.8, 1.9, 0.8))
	_put(o, Vector3(6.05, 0.4, 16.5), Vector3(1.1, 0.8, 2.7))
	# Leitstand
	_put(o, Vector3(-1.3, UPPER + 0.38, 19.44), Vector3(4.8, 0.78, 0.86))
	for s: float in [-1.0, 1.0]:
		_put(o, Vector3(-1.3 + s * 2.95, UPPER + 0.85, 19.05) + Vector3(s * 0.07, 0, 0.1), Vector3(1.7, 1.7, 0.6), &"", Vector3(0, PI - s * 0.62, 0))
	_put(o, Vector3(-0.6, UPPER + 0.45, 14.4), Vector3(2.5, 0.9, 1.3))
	_put(o, Vector3(-0.5, UPPER + 0.45, 10.75), Vector3(12.8, 0.9, 0.8))
	_span(o, Vector3(5.92, UPPER, 10.6), Vector3(6.7, UPPER + 2.1, 15.2))
	_round(o, Vector3(0.2, UPPER, 17.7), 0.27, 1.0)
	_round(o, Vector3(-3.7, UPPER, 17.0), 0.27, 1.0)
	_put(o, Vector3(6.52, UPPER + 1.15, 19.42), Vector3(0.08, 2.3, 1.36))        # offene Tür


static func _reactor(o: Array[Dictionary]) -> void:
	var c := REACTOR
	_round(o, c + Vector3(0, FLOOR_Y - 0.5, 0), REACTOR_R, 0.5)
	const N := 24
	var mid := REACTOR_R - 0.3
	for i in range(1, N):
		var a := TAU * i / N
		_put(o, c + Vector3(cos(a) * mid, 8.5, -sin(a) * mid), Vector3(0.6, 17.0, 2.0 * REACTOR_R * tan(PI / N)), &"", Vector3(0, a, 0))
	for s: float in [-1.0, 1.0]:
		_put(o, c + Vector3(mid, 8.5, s * 1.4), Vector3(0.6, 17.0, 0.4))
		_put(o, Vector3(-19.0, 1.6, 30.0 + s * 1.45), Vector3(3.0, 3.2, 0.3))
	_put(o, c + Vector3(mid, 10.0, 0), Vector3(0.6, 14.2, 2.6))
	_put(o, Vector3(-19.0, 3.1, 30.0), Vector3(3.0, 0.4, 3.2))
	_put(o, Vector3(-19.0, FLOOR_Y - 0.25, 30.0), Vector3(3.6, 0.5, 3.0))
	_round(o, c + Vector3(0, 17.0, 0), REACTOR_R, 0.4, &"mended")
	for i in 8:
		var a := PI / 8.0 + i * PI / 4.0
		_put(o, c + Vector3(cos(a) * 12.42, 6.1, -sin(a) * 12.42), Vector3(1.1, 12.2, 1.3), &"", Vector3(0, a, 0))
	_put(o, Vector3(-32, 3.2, 17.7), Vector3(7.4, 6.4, 1.9))
	# Beckenrand; unsichtbar höher, damit niemand hineinspringt (NO DIVING)
	_round(o, c, 6.15, 2.6)
	for s: float in [-1.0, 1.0]:
		_put(o, c + Vector3(s * 7.2 * cos(BRIDGE_YAW), 2.2, -s * 7.2 * sin(BRIDGE_YAW)), Vector3(0.5, 4.4, 1.9), &"", Vector3(0, BRIDGE_YAW, 0))
		_round(o, c + Vector3(0, 0, s * 9.4), 1.65, 10.4)
	for a: float in [deg_to_rad(150.0), deg_to_rad(168.0), deg_to_rad(205.0)]:
		_put(o, c + Vector3(cos(a) * 10.7, 0.95, -sin(a) * 10.7), Vector3(1.5, 1.9, 0.8), &"", Vector3(0, a - PI * 0.5, 0))


static func _yard(o: Array[Dictionary]) -> void:
	for t in TOWERS:
		_round(o, t, 12.9, 0.05)
		_round(o, t, 1.75, 5.6)
		for i in 20:
			var a := TAU * i / 20.0
			var foot := t + Vector3(cos(a), 0, -sin(a)) * 13.9
			_put(o, foot + Vector3.UP * 0.3, Vector3(1.0, 0.8, 1.0), &"", Vector3(0, a, 0))
			for s: float in [-1.0, 1.0]:
				var b := a + s * PI / 20.0 * 0.96
				var head := t + Vector3(cos(b) * 12.95, 5.1, -sin(b) * 12.95)
				_ramp(o, foot + Vector3.UP * 0.3, head, 0.5, 0.25, 0.5)
	_round(o, STACK, 1.8, 30.0)
	_put(o, STACK + Vector3.UP * 0.9, Vector3(4.4, 1.8, 4.4))
	for x: float in [8.0, 0.0, -7.0, -14.0, -21.0, -28.0, -34.0]:                  # Stützen der Rohrbrücke
		for z: float in [-5.9, -10.2]:
			_put(o, Vector3(x, 2.2, z), Vector3(0.5, 4.4, 0.5))
	for z: float in [15.0, 7.0, -1.0]:
		for x: float in [12.0, 16.2]:
			_put(o, Vector3(x, 2.2, z), Vector3(0.5, 4.4, 0.5))
	for x: float in [-38.5, -29.5]:
		_put(o, Vector3(x, 0.2, 8.4), Vector3(7.2, 0.4, 5.6))
		_put(o, Vector3(x, 1.9, 8.4), Vector3(4.6, 3.4, 4.0))
	for z: float in [2.6, 14.2]:
		_put(o, Vector3(-46, 4.6, z), Vector3(0.7, 9.2, 0.7))
	_round(o, Vector3(31, 0, 4), 3.15, 8.2)
	for i in 8:
		@warning_ignore("integer_division")
		_round(o, Vector3(24.4 + (i % 4) * 3.1, 0, -14.3 + (i / 4) * 3.6), 1.3, 4.1)
	for p: Vector2 in [Vector2(26, 18.5), Vector2(41, 9.5), Vector2(20, -4), Vector2(-8, -1), Vector2(-25, -2)]:
		_round(o, Vector3(p.x, 0, p.y), 0.2, 7.6)
	_put(o, Vector3(23.45, 0.4, 35.7), Vector3(0.6, 0.85, 3.2))                    # Fahrradständer
	_put(o, Vector3(9.7, 1.0, 40.45), Vector3(3.6, 2.0, 0.8))                      # Schaltkästen im Süden
	for f in fence():
		var i: int = f.index
		var at: Vector3 = (f.xf as Transform3D).origin
		_put(o, at + Vector3.UP * 1.2, Vector3(f.width, 2.4, 0.16), &"mended" if i in HOLES else &"", Vector3(0, (f.xf as Transform3D).basis.get_euler().y, 0))


static func _gate(o: Array[Dictionary]) -> void:
	for z: float in [15.3, 24.7]:
		_put(o, Vector3(44, 3.2, z), Vector3(1.3, 6.8, 1.3))
		_put(o, Vector3(44, 0.2, z), Vector3(1.7, 0.4, 1.7))
	var c := Vector3(38.6, 0, 28.0)
	_span(o, c + Vector3(-2.2, 0, 1.52), c + Vector3(2.2, 2.9, 1.7))
	_span(o, c + Vector3(-2.2, 0, -1.7), c + Vector3(2.2, 2.9, -1.52))
	_span(o, c + Vector3(2.02, 0, -1.7), c + Vector3(2.2, 2.9, 1.7))
	_span(o, c + Vector3(-2.2, 0, -1.7), c + Vector3(-2.02, 2.9, -0.8))
	_span(o, c + Vector3(-2.2, 0, 0.5), c + Vector3(-2.02, 2.9, 1.7))
	_span(o, c + Vector3(-2.2, 2.2, -1.7), c + Vector3(-2.02, 2.9, 1.7))
	_span(o, c + Vector3(-2.8, 2.8, -2.3), c + Vector3(2.8, 3.05, 2.3))
	_span(o, c + Vector3(-2.2, -0.3, -1.7), c + Vector3(2.2, 0.1, 1.7))
	_put(o, c + Vector3(1.55, 0.5, 0), Vector3(0.75, 1.0, 2.6))
	_put(o, Vector3(41.2, 0.7, 24.6), Vector3(0.6, 1.4, 0.6))
	_put(o, Vector3(41.2, 0.5, 16.2), Vector3(0.3, 1.0, 0.3))


static func _ruin(o: Array[Dictionary]) -> void:
	_round(o, Vector3(8.8, 0, 36.7), 0.45, 6.0, &"ruin")                          # der Baum in der Halle
	_round(o, Vector3(8.8, 0, 36.7), 1.0, 0.45, &"ruin")
	_put(o, Vector3(14.4, 1.0, 36.8), Vector3(0.6, 2.0, 0.6), &"ruin")
	for p: Vector3 in [Vector3(-29, 38.2, 1.0), Vector3(-39.8, 33.6, 0.7), Vector3(-27, 42.4, 1.1), Vector3(20, 41.6, 1.0), Vector3(9.6, 18.4, 0.9), Vector3(24, -13, 0.8)]:
		_round(o, Vector3(p.x, 0, p.y), p.z, 0.6, &"ruin")
	for p: Vector2 in [Vector2(-9, 2), Vector2(25.4, 16.6), Vector2(28, 40), Vector2(3.6, 1.5), Vector2(-25, 14.5), Vector2(36, -3), Vector2(17.5, -13)]:
		_round(o, Vector3(p.x, 0, p.y), 0.24, 4.0, &"ruin")
	_put(o, Vector3(31, 0.7, 13.4), Vector3(4.4, 1.4, 1.8), &"ruin", Vector3(0, 0.16, 0))


static func _site(o: Array[Dictionary]) -> void:
	_put(o, Vector3(28.8, 2.8, 40.6), Vector3(6.0, 5.4, 2.4), &"site")
	_ramp(o, Vector3(23.8, 0.0, 38.85), Vector3(27.4, 2.85, 38.85), 0.85, 0.0, 0.2, &"site")
	_put(o, Vector3(28.8, 2.75, 38.9), Vector3(3.0, 0.2, 0.95), &"site")
	_put(o, Vector3(30.35, 3.3, 38.85), Vector3(0.08, 1.0, 0.85), &"site")
	_put(o, Vector3(31.2, 1.2, 36.6), Vector3(1.2, 2.4, 1.2), &"site")
	for p: Vector2 in [Vector2(25.6, 13.0), Vector2(27.4, 13.4), Vector2(25.8, 10.6), Vector2(9.6, 15.0), Vector2(-29.0, 38.6), Vector2(-24.6, 24.0)]:
		_put(o, Vector3(p.x, 0.6, p.y), Vector3(1.3, 1.2, 1.1), &"site")
	_put(o, Vector3(-12.4, 0.5, -0.4), Vector3(2.0, 1.0, 4.0), &"site")
	_put(o, Vector3(24.5, 0.75, -5.0), Vector3(3.2, 1.5, 1.6), &"site")
	_round(o, Vector3(36.4, 0, 11.0), 1.4, 0.9, &"site")
	_round(o, Vector3(33.4, 0, 11.6), 0.7, 1.6, &"site")
	_put(o, Vector3(29.0, 1.3, -2.6), Vector3(2.8, 2.6, 2.1), &"site", Vector3(0, 0.5, 0))
	_put(o, Vector3(20.5, 0.5, 4.0), Vector3(4.0, 1.0, 4.0), &"site")
	_put(o, Vector3(20.5, 18.0, 4.0), Vector3(1.6, 36.0, 1.6), &"site")
	_put(o, Vector3(42.9, 2.1, 10.9), Vector3(0.3, 4.2, 5.9), &"site")
	_put(o, Vector3(24.6, 0.4, 24.2), Vector3(0.9, 0.85, 1.9), &"site")
	for p: Vector2 in [Vector2(-15.6, 24.4), Vector2(13.9, 23.6)]:
		_put(o, Vector3(p.x, 1.1, p.y), Vector3(0.6, 2.2, 1.2), &"site")
	for p: Vector2 in [Vector2(-7.2, 25.0), Vector2(18.8, 34.8)]:
		_round(o, Vector3(p.x, 0, p.y), 0.4, 2.0, &"site")
