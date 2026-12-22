class_name LayoutMigration
extends RefCounted
## Alte Spielstände auf der neuen Karte: Was früher auf einer Wiese lag, läge heute unter dem
## Stadtberg oder im Fluss. Beim Laden kommt alles auf den heutigen Boden; der Van rollt auf die
## nächste Straße, wenn sein alter Platz jetzt bebaut, nass oder zu steil ist, und nimmt seine
## Ladung mit. Aktuelle Spielstände (gleiche LAYOUT_VERSION) bleiben unverändert.

const FLOAT_MAX := 3.0         ## so hoch über dem Boden liegt noch etwas im Regal oder auf einem Stapel
const VAN_LIFT := 0.35         ## Radstand über der Fahrbahn beim Abstellen
const STEEP := 0.35

var layout: ValleyLayout
var town: TownPlan
var version: int
var _van_old := Transform3D()
var _van_new := Transform3D()
var _has_van := false


## van = Lage des Vans aus dem Spielstand (null, wenn er keinen hat).
func _init(valley: ValleyLayout, plan: TownPlan, saved_version: int, van: Variant = null) -> void:
	layout = valley
	town = plan
	version = saved_version
	if van is Transform3D:
		_has_van = true
		_van_old = van
		_van_new = _parked(TownPlan.moved(van, version)) if _outdated() else van


func _outdated() -> bool:
	return version < TownPlan.LAYOUT_VERSION


func van_place() -> Transform3D:
	return _van_new


## Neuer Ort für einen Gegenstand aus dem Spielstand.
func prop_place(xf: Transform3D) -> Transform3D:
	if not _outdated():
		return xf
	if _has_van:
		var lp := _van_old.affine_inverse() * xf.origin
		if absf(lp.x) < 1.0 and lp.y > 0.2 and lp.y < 2.2 and lp.z > -1.2 and lp.z < 2.5:
			return _van_new * _van_old.affine_inverse() * xf
	var out := TownPlan.moved(xf, version)
	var p := Vector2(out.origin.x, out.origin.z)
	if _blocked(p):
		p = _roadside(p)
	var floor_ := _floor(p)
	if p != Vector2(out.origin.x, out.origin.z) or out.origin.y < floor_ or out.origin.y > floor_ + FLOAT_MAX:
		out.origin = Vector3(p.x, floor_ + 0.3, p.y)
	return out


## Van aufrecht abstellen: an Ort und Stelle oder auf der nächsten Straße, in Fahrtrichtung.
func _parked(xf: Transform3D) -> Transform3D:
	var p := Vector2(xf.origin.x, xf.origin.z)
	var fwd := -xf.basis.z
	var yaw := atan2(-fwd.x, -fwd.z)
	var slope := absf(layout.height(p.x + 2.0, p.y) - layout.height(p.x - 2.0, p.y)) + absf(layout.height(p.x, p.y + 2.0) - layout.height(p.x, p.y - 2.0))
	if not layout.roads.on_road(p.x, p.y) and (_blocked(p) or slope / 4.0 > STEEP):
		var hit := _nearest_road(p)
		p = layout.roads.point_at(hit.road, hit.s)
		var dir := layout.roads.direction_at(hit.road, hit.s)
		yaw = atan2(-dir.x, -dir.y)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, _floor(p) + VAN_LIFT, p.y))


## Oberste begehbare Fläche: Fahrbahn (auch auf Brücken), sonst Gelände.
func _floor(p: Vector2) -> float:
	var road := layout.roads.road_height(p.x, p.y)
	return maxf(layout.height(p.x, p.y), road) if not is_nan(road) else layout.height(p.x, p.y)


## Steht dort heute Wasser oder ein Gebäude?
func _blocked(p: Vector2) -> bool:
	if not is_nan(layout.roads.road_height(p.x, p.y)):
		return false
	if layout.is_wet(p.x, p.y):
		return true
	for lot in town.lots:
		if lot.kind not in TownPlan.LOOSE and TownPlan.footprint(lot).has_point(p):
			return true
	return false


func _nearest_road(p: Vector2) -> Dictionary:
	var best := {"road": 0, "dist": INF, "s": 0.0}
	for ri in layout.roads.roads.size():
		var hit := layout.roads.nearest_on(ri, p)
		if hit.dist < best.dist and layout.roads.span_at(ri, hit.s) == &"":
			best = {"road": ri, "dist": hit.dist, "s": hit.s}
	return best


## Punkt am Rand der nächsten Straße (dort findet man Verlorenes wieder).
func _roadside(p: Vector2) -> Vector2:
	var hit := _nearest_road(p)
	var on := layout.roads.point_at(hit.road, hit.s)
	return on + (p - on).normalized() * (float(layout.roads.roads[hit.road].half) - 0.8)
