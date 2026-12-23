class_name RenewablesPlan
extends RefCounted
## Wo am Solarfeld und auf dem Windkamm was steht, ohne Nodes und reproduzierbar: Tische, Tor, Zaun,
## Batterien, Unterstand, Bremsschränke, Zufahrten. Alles rechnet sich aus den Parzellen „solar_field“
## und „turbine“ in TownPlan; rückt dort eine, zieht hier alles mit.
##
## Solarfeld (Blick nach Norden): links ein Hof mit Tor, Batterien und Unterstand, rechts davon zwölf
## Reihen zu je 18 Tischen. Gebaut wird vom Tor nach außen (ROW_ORDER).

const HOF := 14.0                ## Breite des Hofs im Westen
const STRIDE := Vector2(6.4, 6.0)     ## Abstand der Tische und Reihen
const FIRST := Vector2(3.2, 3.0) ## erster Tisch ab Hofkante und Nordrand
const ROW_ORDER: Array[int] = [5, 6, 4, 7, 3, 8, 2, 9, 1, 10, 0, 11]     ## Baufolge → Platz von Norden
const GATE_HALF := 3.4           ## Torpfosten ab Mitte der Einfahrt
const PANEL_Y := 1.6             ## Drehachse der Paneele über dem Boden
const TILT := 28.0               ## Neigung der Paneele in Grad, wie SolarPanel in build_town.py
const PANEL := Vector2(6.0, 3.0)
const FENCE := 4.0               ## Länge eines Zaunfelds im Modell
const FENCE_SIDE := 11           ## so viele Felder nach Osten hat das Geld gereicht
const TOWER := 3.05              ## Turmfuß samt Platz davor

var field: Dictionary            ## Parzelle des Solarfelds
var rect: Rect2
var y: float                     ## Höhe des Geländes am Solarfeld
var turbines: Array[Dictionary] = []
var mouths: Array[Vector2] = []  ## Einmündung des Wegs je Windrad
var sign_at := Vector2.INF       ## Tafel „Hot Air Ridge“: an der mittleren Einmündung
var line: SolarLinePlan          ## Freileitung zum Umspannwerk, null auf Karten ohne


func _init(town: TownPlan) -> void:
	field = town.of_kind(&"solar_field")[0]
	rect = TownPlan.footprint(field).grow_side(SIDE_LEFT, HOF)
	y = field.height
	turbines = town.of_kind(&"turbine")
	for t in turbines:
		mouths.append(_mouth(town.layout.roads, t))
	var front := TownPlan.front(turbines[2])
	sign_at = mouths[2] - front * 3.6 + Vector2(front.y, -front.x) * 6.0
	if SolarLinePlan.fits(town):
		line = SolarLinePlan.new(town)


## Hat diese Karte Solarfeld und Windräder? (Tests bauen auch leere Karten)
static func fits(town: TownPlan) -> bool:
	return not town.of_kind(&"solar_field").is_empty() and town.of_kind(&"turbine").size() == RenewablesData.current().turbines


# --- Reihen und Tische ------------------------------------------------------------------------

static func tables() -> int:
	return RenewablesData.current().tables


## Mitte eines Tisches am Boden; row zählt in Baufolge.
func table(row: int, i: int) -> Vector3:
	return Vector3(rect.position.x + HOF + FIRST.x + STRIDE.x * i, y, row_z(row))


func row_z(row: int) -> float:
	return rect.position.y + FIRST.y + STRIDE.y * ROW_ORDER[row]


## Westliches und östliches Ende einer Reihe
func row_span() -> Vector2:
	var a := rect.position.x + HOF + FIRST.x - PANEL.x * 0.5
	return Vector2(a, a + STRIDE.x * (tables() - 1) + PANEL.x)


## Tisch zu einer Stelle in dieser Reihe, −1 daneben
func table_at(x: float) -> int:
	var i := roundi((x - rect.position.x - HOF - FIRST.x) / STRIDE.x)
	return i if i >= 0 and i < tables() else -1


## Rostige Reste des Vorgängers: [Reihe, Tisch]. Verschwinden, sobald dort gebaut wird.
func wrecks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for row in range(RenewablesData.current().old_rows, ROW_ORDER.size()):
		for i in tables():
			# Zum Tor hin stehen mehr, dahinter wurde es immer dünner
			if rng.randf() < 0.55 * (1.0 - float(row) / ROW_ORDER.size()) * (1.0 - 0.6 * i / tables()):
				out.append(Vector2i(row, i))
	return out


# --- Hof -----------------------------------------------------------------------------------------

## Mitte der Einfahrt (Boden)
func gate() -> Vector3:
	return Vector3(rect.position.x + 0.4, y, rect.position.y + FIRST.y + STRIDE.y * 5.5)


## Dreht die Vorderseite (+Z) nach Westen zur Straße
static func to_road() -> Basis:
	return Basis(Vector3.UP, -PI * 0.5)


## Betonplatte für Container i, vom Tor nach Norden
func pad(i: int) -> Vector3:
	return Vector3(rect.position.x + 4.5, y, gate().z - 9.4 - 7.6 * i)


## Riesenbatterie, die den Stand aller Container zeigt
func big_battery() -> Vector3:
	return Vector3(rect.position.x + 3.6, y, gate().z + 6.8)


func shed() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(rect.position.x + 5.0, y, gate().z + 17.5))


## Baumaterial: [Modell, Platz, Drehung]
func supplies() -> Array[Array]:
	var x := rect.position.x
	var z := gate().z
	return [
		[&"rn_pallet", Vector3(x + 9.6, y, z + 11.2), 0.12], [&"rn_pallet", Vector3(x + 9.3, y, z + 14.8), -0.05],
		[&"rn_spool", Vector3(x + 9.9, y, z + 18.4), 0.5], [&"rn_cone", Vector3(x + 7.6, y, z + 9.2), 0.3],
		[&"rn_cone", Vector3(x + 11.2, y, z + 8.9), 1.1], [&"rn_cone", Vector3(x + 7.4, y, z + 16.6), 0.0],
	]


## Wechselrichter am Kopf einer Reihe, Vorderseite zum Hof
func inverter(row: int) -> Vector3:
	return Vector3(rect.position.x + HOF - 0.9, y, row_z(row))


## Zaunfelder: vorn vollständig, an den Seiten nur so weit, wie der Draht gereicht hat
func fence() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var x := rect.position.x + 0.4
	var g := gate().z
	var north := rect.position.y + 0.4
	var south := rect.end.y - 0.4
	_fence_run(out, Vector2(x, g - GATE_HALF - 0.2), Vector2(x, north))
	_fence_run(out, Vector2(x, south), Vector2(x, g + GATE_HALF + 0.2))
	_fence_run(out, Vector2(x, north), Vector2(x + FENCE * FENCE_SIDE, north))
	_fence_run(out, Vector2(x + FENCE * (FENCE_SIDE - 3), south), Vector2(x, south))
	return out


## Wo der Zaun aufhört: Nordseite und Südseite
func fence_ends() -> Array[Vector3]:
	var x := rect.position.x + 0.4
	return [Vector3(x + FENCE * FENCE_SIDE, y, rect.position.y + 0.4), Vector3(x + FENCE * (FENCE_SIDE - 3), y, rect.end.y - 0.4)]


func _fence_run(out: Array[Transform3D], from: Vector2, to: Vector2) -> void:
	var n := maxi(1, roundi(from.distance_to(to) / FENCE))
	var step := (to - from) / n
	for k in n:
		var p := from + step * k
		var b := Basis(Vector3.UP, atan2(-step.y, step.x)).scaled_local(Vector3(step.length() / FENCE, 1, 1))
		out.append(Transform3D(b, Vector3(p.x, y, p.y)))


# --- Windkamm --------------------------------------------------------------------------------------

func tower(i: int) -> Transform3D:
	var t := turbines[i]
	return Transform3D(Basis(Vector3.UP, float(t.yaw)), Vector3(t.pos.x, t.height, t.pos.y))


## Bremsschrank am Turmfuß: rechts neben der Tür, auf dem Gelände (der Turm selbst steckt etwas tiefer)
func brake(i: int, layout: ValleyLayout) -> Transform3D:
	var at := tower(i) * Transform3D(Basis(Vector3.UP, 0.42), Vector3(1.75, 0.0, 3.3))
	at.origin.y = layout.height(at.origin.x, at.origin.z)
	return at


## Hier trifft der Weg des Windrads auf die Straße (geradeaus vom Turm)
static func _mouth(roads: RoadNetwork, t: Dictionary) -> Vector2:
	var p: Vector2 = t.pos
	var front := TownPlan.front(t)
	for k in 160:
		var n := roads.nearest(p.x, p.y)
		if n.road >= 0 and float(n.dist) <= roads.half_at(n.road, n.s):
			break
		p += front * 0.5
	return p


# --- Zufahrten ---------------------------------------------------------------------------------------

## Trägt Zufahrt und Hof des Solarfelds und die Wege zu den Windrädern ein (ruft WayPlan am Ende auf).
static func add_ways(ways: WayPlan) -> void:
	if not fits(ways.town):
		return
	var plan := RenewablesPlan.new(ways.town)
	var g := plan.gate()
	var gate_at := Vector2(g.x, g.z)
	# Der Trail läuft neben dem Feld erst schräg: weiter nördlich, wo er gerade ist, trifft die Zufahrt ihn quer
	var bend := gate_at + Vector2(-26.0, -20.0)
	var road := ways.reach(bend, Vector2.LEFT)
	if not road.is_empty():
		var line := PackedVector2Array([road.p, bend, gate_at + Vector2(-13.0, 0.0), gate_at])
		ways._add({"id": &"solar_drive", "kind": WayPlan.Kind.DRIVE, "surface": &"gravel", "age": 0.7,
			"half": 2.4, "flare": 1.5}, RoadNetwork.chaikin(line, 3), road)
	var hof := plan.hof()
	var x := hof.get_center().x
	ways._add({"id": &"solar_hof", "kind": WayPlan.Kind.YARD, "surface": &"gravel", "age": 0.8,
		"half": hof.size.x * 0.5}, PackedVector2Array([Vector2(x, hof.position.y), Vector2(x, hof.end.y)]), {})
	for i in plan.turbines.size():
		var t := plan.turbines[i]
		var front := TownPlan.front(t)
		var from: Vector2 = t.pos + front * TOWER
		var to := ways.reach(from, front)
		if not to.is_empty():
			# Fahrspuren über die Wiese statt einer gebauten Einmündung: An der Böschung folgen sie einfach dem Gelände
			ways._add({"id": StringName("ridge_%d" % i), "lot": StringName(t.id), "kind": WayPlan.Kind.DRIVE, "surface": &"gravel", "age": 0.9,
				"half": 1.5, "flare": 1.0}, PackedVector2Array([to.p, from]), {})


## Befestigte Fläche des Hofs
func hof() -> Rect2:
	return Rect2(rect.position + Vector2(0.4, 1.4), Vector2(HOF - 2.2, rect.size.y - 2.8))


## Liegt hier eine Zufahrt, ein Schild, ein Mast oder ein Platz für Batterien? Dort wachsen keine Bäume (ruft NaturePlan beim Aussortieren).
func blocks(p: Vector2) -> bool:
	if near_drive(p) or rect.grow(1.5).has_point(p) or (line and line.blocks(p)) or DcBatteryPlan.blocks(p):
		return true
	for i in turbines.size():
		var d: Vector2 = p - turbines[i].pos
		var front := TownPlan.front(turbines[i])
		var along := d.dot(front)
		if absf(d.cross(front)) < 3.4 and along > 0.0 and along < turbines[i].pos.distance_to(mouths[i]) + 1.0:
			return true
	return p.distance_to(sign_at) < 4.5


## Breiter Streifen um die Zufahrt zum Solarfeld
func near_drive(p: Vector2) -> bool:
	var g := gate()
	return Rect2(g.x - 58.0, g.z - 25.0, 58.0, 30.0).has_point(p)


## Belegte Plätze für DecorSpots (x, z, Radius); die Parzellen selbst sind ohnehin frei
static func taken(town: TownPlan) -> Array[Vector3]:
	if not fits(town):
		return []
	var plan := RenewablesPlan.new(town)
	var out: Array[Vector3] = [Vector3(plan.sign_at.x, plan.sign_at.y, 3.0)]
	var yard := plan.hof()
	for k in 6:
		out.append(Vector3(yard.get_center().x, lerpf(yard.position.y, yard.end.y, (k + 0.5) / 6.0), 9.5))
	for i in plan.turbines.size():
		var b := plan.brake(i, town.layout)
		out.append(Vector3(b.origin.x, b.origin.z, 1.6))
	if plan.line:
		out.append_array(plan.line.taken())
	out.append_array(DcBatteryPlan.taken())
	return out
