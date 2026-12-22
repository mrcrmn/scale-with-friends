class_name TurnkeyPlan
extends RefCounted
## Wie die Stellplätze eines Standorts aussehen: Lage, Größe von Kiste und Rack, Modelle. Ohne Nodes.
## Die Halle hat acht Plätze für einzelne Schränke, das Rechenzentrum 24 für ganze Reihen.

var site := TurnkeyFloor.HALL
var file := "ai_racks.glb"
var crate := &"airack_crate"               ## Vorsilbe der Kistenteile im Modell
var crate_size := Vector3(1.6, 2.8, 1.5)   ## Breite, Höhe, Tiefe; die Vorderseite zeigt nach +Z
var rack_max := Vector3(1.4, 2.6, 1.3)     ## größter Kollisionskörper des ausgepackten Racks
var fallback := Vector3(1.0, 2.1, 1.1)     ## Quader, falls das Modell fehlt
var mark := Vector2(1.44, 1.34)            ## Klebeband um den Platz
var light_at := Vector3(0, 1.3, 1.05)
var light_range := 2.6
var light_energy := 0.55
var hum_db := -9.0
var view_end := 0.0                        ## ab dieser Entfernung unsichtbar, 0 = nie


static func of(id: StringName) -> TurnkeyPlan:
	var p := TurnkeyPlan.new()
	if id == TurnkeyFloor.DATACENTER:
		p.site = id
		p.file = "ai_rows.glb"
		p.crate = &"airow_crate"
		p.crate_size = Vector3(5.6, 2.98, 1.64)
		p.rack_max = Vector3(5.2, 2.7, 1.25)
		p.fallback = Vector3(5.2, 2.4, 1.1)
		p.mark = Vector2(5.4, 1.5)
		p.light_at = Vector3(0, 1.5, 1.35)
		p.light_range = 4.4
		p.light_energy = 0.8
		p.hum_db = -13.0
		p.view_end = 95.0
	return p


func spots() -> Array:
	return TurnkeyFloor.spots_at(site)


## Nummer am Boden, je Standort ab 1.
func number(spot: int) -> int:
	return index(spot) + 1


func index(spot: int) -> int:
	return spot - int(TurnkeyFloor.BAYS[site][0])


## Mitte des Platzes am Boden, im Raum des Standorts.
func place(spot: int) -> Transform3D:
	return TurnkeyRow.place(spot) if site == TurnkeyFloor.HALL else DatacenterPlan.row_place(index(spot))


## Halbe Kantenlängen, die eine Kiste am Boden braucht (Breite, Tiefe), mit etwas Luft.
func need() -> Vector2:
	return Vector2(crate_size.x, crate_size.z) * 0.5 + Vector2(0.05, 0.05)


## Steht jemand oder etwas auf diesem Platz? p im Raum des Standorts.
func on_spot(spot: int, p: Vector3) -> bool:
	var q := place(spot).affine_inverse() * p
	var n := need() + Vector2(0.3, 0.3)
	return absf(q.x) < n.x and absf(q.z) < n.y and q.y < 3.0


## Ragt der Van auf den Platz? Beide als gedrehte Rechtecke von oben.
func car_on_spot(spot: int, car: Transform3D, half := TurnkeyRow.VAN_HALF) -> bool:
	return overlap(place(spot), need(), car, half)


## Zwei gedrehte Rechtecke von oben: Berühren sie sich? Getrennt sind sie, wenn eine der vier
## Kantenrichtungen eine Lücke zeigt.
static func overlap(a: Transform3D, half_a: Vector2, b: Transform3D, half_b: Vector2) -> bool:
	var axes := [_flat(a.basis.x), _flat(a.basis.z), _flat(b.basis.x), _flat(b.basis.z)]
	var gap := Vector2(b.origin.x - a.origin.x, b.origin.z - a.origin.z)
	for n: Vector2 in axes:
		var reach := half_a.x * absf(n.dot(axes[0])) + half_a.y * absf(n.dot(axes[1])) \
			+ half_b.x * absf(n.dot(axes[2])) + half_b.y * absf(n.dot(axes[3]))
		if absf(gap.dot(n)) >= reach:
			return false
	return true


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z).normalized()


## Wohin ein Blob rückt, wenn er auf dem Platz steht, während die Kiste kommt: vor die Front.
func aside(spot: int, p: Vector3) -> Vector3:
	var xf := place(spot)
	var q := xf.affine_inverse() * p
	return xf * Vector3(clampf(q.x, -need().x, need().x), q.y + 0.05, need().y + 0.65)
