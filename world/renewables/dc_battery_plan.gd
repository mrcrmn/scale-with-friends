class_name DcBatteryPlan
## Stellplätze für Batterie-Container am Rechenzentrum, ohne Nodes: eine Reihe auf dem Grünstreifen vor dem Zaun,
## westlich der Einfahrt. Die Ladeanzeigen zeigen nach Süden zur Straße. Maße hängen an DatacenterPlan.

const STEP := 7.6                ## Abstand der Plätze, wie am Solarfeld
const FIRST_X := -39.4           ## linker Platz ab Mitte des Hauses (von der Straße aus gelesen von links nach rechts)
const FRONT := 4.2               ## Mitte der Reihe so weit vor dem Zaun
const PAD := Vector2(6.56, 3.04) ## Betonplatte eines Containers
const EDGE := 0.8                ## Kies rund um die Platten


## Mitte von Platz i am Boden, Anzeige nach +Z
static func pad(i: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, DatacenterPlan.ORIGIN + Vector3(FIRST_X + STEP * i, 0.0, DatacenterPlan.LOT.end.y + FRONT))


## Kiesstreifen unter allen Plätzen (x, z)
static func strip() -> Rect2:
	var a := pad(0).origin
	var b := pad(RenewablesData.current().dc_units - 1).origin
	return Rect2(Vector2(a.x, a.z), Vector2(b.x - a.x, 0.0)).grow_individual(PAD.x * 0.5 + EDGE, PAD.y * 0.5 + EDGE, PAD.x * 0.5 + EDGE, PAD.y * 0.5 + EDGE)


## Schacht am Zaun, in dem die Kabel zum Trafo verschwinden
static func pit() -> Vector3:
	return DatacenterPlan.ORIGIN + Vector3(FIRST_X + STEP * 0.5, 0.0, DatacenterPlan.LOT.end.y + 0.75)


static func blocks(p: Vector2) -> bool:
	return strip().grow(1.6).has_point(p)


## Belegte Plätze für DecorSpots (x, z, Radius)
static func taken() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in RenewablesData.current().dc_units:
		var at := pad(i).origin
		out.append(Vector3(at.x, at.z, STEP * 0.5 + 0.4))
	return out
