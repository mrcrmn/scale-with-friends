class_name SolarLinePlan
extends RefCounted
## Freileitung vom Solarfeld „Sunk Cost Solar“ zum Umspannwerk, ohne Nodes: Umspannplatz am Nordzaun des
## Felds, Masten, Seile. Anfang und Ende rechnen sich aus den Parzellen in TownPlan; dazwischen führen feste
## Ecken (WAY) über den Trail, hinter den Windrädern am Kamm entlang und nördlich um den Stausee.
## test_solar_line.gd prüft Abstände zu Straßen, Bäumen, Wasser und Häusern.

const WAY: Array[Vector2] = [Vector2(541, -580), Vector2(478, -583), Vector2(428, -592), Vector2(378, -572), Vector2(340, -543),
	Vector2(150, -528), Vector2(-50, -528), Vector2(-124, -634), Vector2(-330, -652), Vector2(-489, -666), Vector2(-507, -640)]
const SPAN := 72.0               ## höchstens so weit stehen zwei Masten auseinander (m)
const SINK := 0.4                ## so tief steckt der Fuß im Boden, wie bei den alten Masten (Scenery)
const FOOT := 1.75               ## halbe Breite eines Mastfußes samt Sockel
const CLEARING := 3.4            ## so weit um einen Mast wächst kein Baum
## Seile am Mast „pylon“ aus kit.glb: zwei an der unteren, zwei an der oberen Traverse (Leitung entlang Z)
const TIPS: Array[Vector3] = [Vector3(-4.2, 18.7, 0), Vector3(4.2, 18.7, 0), Vector3(-2.7, 23.2, 0), Vector3(2.7, 23.2, 0)]
const PORTAL := Vector3(0.6, 0.45, 0.6)  ## Portale sind verkleinerte Masten, wie am Umspannwerk
const COLUMN := 1                ## mittleres Portal des Umspannwerks: Am rechten hängt das Rechenzentrum
const SAG := 0.0005              ## Durchhang je Quadratmeter Spannweite: 2,6 m bei 72 m
const PIECES := 8                ## Stücke je Seil und Feld

## Umspannplatz: Mitte ab Nordwestecke des Felds (x, z), Größe in Zaunfeldern zu 3 m
const YARD_AT := Vector2(6.4, -8.6)
const YARD := Vector2(9.0, 9.0)
const PORTAL_OUT := 2.5          ## Portal so weit vor der Mitte des Platzes (zur Leitung hin) …
const TRAFO_OUT := -2.4          ## … und der Trafo dahinter
## Durchführungen auf dem Trafo „transformer“ aus kit.glb und an welcher Spitze des Portals sie hängen
const BUSHINGS: Array[Vector3] = [Vector3(-0.9, 4.2, 0.4), Vector3(0.9, 4.2, 0.4), Vector3(0.0, 4.2, 0.4)]
const PHASES: Array[int] = [0, 1, 2]

var masts: Array[Transform3D] = []
var start: Transform3D           ## Portal am Solarfeld (schon verkleinert)
var end: Transform3D             ## Portal am Umspannwerk
var trafo: Transform3D
var yard := Vector3.ZERO         ## Mitte des Umspannplatzes am Boden


func _init(town: TownPlan) -> void:
	var layout := town.layout
	var field := TownPlan.footprint(town.of_kind(&"solar_field")[0]).grow_side(SIDE_LEFT, RenewablesPlan.HOF)
	var at := field.position + YARD_AT
	yard = _on(layout, at)
	var works: Dictionary = town.of_kind(&"substation")[0]
	var gate := SubstationDecor.column(works.size, COLUMN)
	end = Transform3D(Basis(Vector3.UP, float(works.yaw)), Vector3(works.pos.x, float(works.height), works.pos.y)) \
		* Transform3D(Basis.from_scale(PORTAL), gate + Vector3(0, 0, -float(works.size.y) * 0.5 + 5.0))
	var out := (WAY[0] - at).normalized()
	var from := at + out * PORTAL_OUT
	var line := PackedVector2Array([from])
	for i in WAY.size() - 1:
		var n := maxi(1, ceili(WAY[i].distance_to(WAY[i + 1]) / SPAN))
		for k in n:
			line.append(WAY[i].lerp(WAY[i + 1], float(k) / n))
	line.append(WAY[-1])
	line.append(Vector2(end.origin.x, end.origin.z))
	start = Transform3D(_turn(out).scaled_local(PORTAL), _on(layout, from))
	trafo = Transform3D(_turn(out), _on(layout, at + out * TRAFO_OUT))
	for i in range(1, line.size() - 1):
		# Am Knick steht der Mast in der Winkelhalbierenden
		var dir := (line[i] - line[i - 1]).normalized() + (line[i + 1] - line[i]).normalized()
		masts.append(Transform3D(_turn(dir), _on(layout, line[i]) + Vector3.DOWN * SINK))


## Gibt es auf dieser Karte Anfang und Ende? (Tests bauen auch leere Karten)
static func fits(town: TownPlan) -> bool:
	return not town.of_kind(&"solar_field").is_empty() and not town.of_kind(&"substation").is_empty()


static func _on(layout: ValleyLayout, p: Vector2) -> Vector3:
	return Vector3(p.x, layout.height(p.x, p.y), p.y)


## Dreht die Leitungsrichtung des Masts (+Z) nach d (x, z)
static func _turn(d: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(d.x, d.y))


## Stützpunkte der Reihe nach: Portal, Masten, Portal
func stops() -> Array[Transform3D]:
	var out: Array[Transform3D] = [start]
	out.append_array(masts)
	out.append(end)
	return out


## Seile im Feld i (zwischen Stützpunkt i und i + 1), je Seil ein Linienzug aus PIECES Stücken
func wires(i: int) -> Array[PackedVector3Array]:
	var list := stops()
	var out: Array[PackedVector3Array] = []
	for tip in TIPS:
		out.append(hang(list[i] * tip, list[i + 1] * tip))
	return out


## Kurze Leitungen vom Portal am Solarfeld zum Trafo
func leads() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for i in BUSHINGS.size():
		out.append(hang(start * TIPS[PHASES[i]], trafo * BUSHINGS[i], 4))
	return out


static func hang(a: Vector3, b: Vector3, pieces := PIECES) -> PackedVector3Array:
	var sag := SAG * a.distance_squared_to(b)
	var out := PackedVector3Array()
	for k in pieces + 1:
		var t := float(k) / pieces
		out.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	return out


func yard_rect() -> Rect2:
	return Rect2(Vector2(yard.x, yard.z) - YARD * 0.5, YARD)


## Steht hier ein Mast oder der Umspannplatz? Dort wächst kein Baum (ruft RenewablesPlan.blocks).
func blocks(p: Vector2) -> bool:
	if yard_rect().grow(1.5).has_point(p):
		return true
	for m in masts:
		if absf(m.origin.x - p.x) < CLEARING and absf(m.origin.z - p.y) < CLEARING:
			return true
	return false


## Belegte Plätze für DecorSpots (x, z, Radius)
func taken() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(yard.x, yard.z, YARD.length() * 0.5 + 0.5)]
	for m in masts:
		out.append(Vector3(m.origin.x, m.origin.z, 2.6))
	return out
