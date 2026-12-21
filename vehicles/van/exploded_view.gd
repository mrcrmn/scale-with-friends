class_name ExplodedView
extends RefCounted
## Explosionsansicht des Vans ohne Nodes (testbar): wie weit ist welche Ebene schon auseinander?
## Außen liegende Ebenen (Türen, Haube, Dach) lösen sich zuerst, das Fahrwerk zuletzt. So
## fahren die Teile beim Zerlegen und Zusammensetzen nicht durcheinander hindurch.

## Anteil der Zeit, den eine einzelne Ebene für ihren Weg braucht (Rest = Staffelung)
const SPAN := 0.55
const TIME := 1.6               ## Sekunden für den ganzen Weg


## Weg einer Ebene (0–1) bei Gesamtstand t (0 = zusammengebaut, 1 = Explosionsansicht).
static func amount(layer: int, layers: int, t: float) -> float:
	if layers <= 1:
		return smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
	var order := 1.0 - clampf(float(layer) / float(layers - 1), 0.0, 1.0)
	var start := order * (1.0 - SPAN)
	return smoothstep(0.0, 1.0, clampf((clampf(t, 0.0, 1.0) - start) / SPAN, 0.0, 1.0))


static func offset(vec: Vector3, layer: int, layers: int, t: float) -> Vector3:
	return vec * amount(layer, layers, t)
