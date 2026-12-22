class_name Errands
extends RefCounted
## Wo ist ein Bewohner gerade, und was tut er? Reine Funktion der Spieluhr, ohne Nodes: Er tritt aus
## der Haustür, geht zu seinem Platz, bleibt dort und geht rechtzeitig wieder hinein. Der Weg hat keine
## Sprünge, deshalb darf man die Uhr an jeder Stelle fragen (auch nach einem Uhrabgleich beim Gast).

const PACE := 1.05               ## m/s
const SECONDS := 50.0            ## Echtsekunden je Spielstunde (20 Minuten je Tag)
const TURN := 0.55               ## so viele Meter lang dreht er sich am Ziel
const DOOR := 1.35               ## bis hier (Meter Weg) steht die Tür offen

var acts: Array = []             ## [Person, von, bis, Tätigkeit, Platz] wie in Stories
var spots := {}                  ## Platz → {"way": PackedVector3Array, "yaw"}


## Plan der Haushaltsmitglieder zu einer Fassade; Plätze, die es dort nicht gibt, fallen weg.
static func of(home: Household, facade: FacadePlan) -> Errands:
	var out := Errands.new()
	for act: Array in home.data.acts:
		var id: StringName = act[4] if facade.spots.has(act[4]) else &"door"
		out.acts.append([act[0], act[1] + home.shift * 0.5, act[2] + home.shift * 0.5, act[3], id])
		if not out.spots.has(id):
			out.spots[id] = {"way": facade.way(id), "yaw": facade.spots[id].yaw}
	return out


func people() -> int:
	var n := 0
	for act: Array in acts:
		n = maxi(n, int(act[0]) + 1)
	return n


## Haltung einer Person: {"out": draußen?, "at", "yaw", "act", "walk": 0–1, "door": 0–1 wie weit die
## Tür offen ist}. Ist sie drinnen, bleibt nur "out" = false.
func pose(person: int, hours: float) -> Dictionary:
	for act: Array in acts:
		if act[0] != person or not Household.within(hours, act[1], act[2]):
			continue
		var spot: Dictionary = spots[act[4]]
		var way: PackedVector3Array = spot.way
		var length := length_of(way)
		var gone := fposmod(hours - float(act[1]), 24.0) * SECONDS * PACE
		var left := fposmod(float(act[2]) - hours, 24.0) * SECONDS * PACE
		var leaving := left < gone
		var s := minf(gone, left)
		var what: StringName = act[3]
		var walk := 1.0 - smoothstep(length - 0.1, length + 0.15, s)
		var back := leaving
		if what == &"carry" and s > length:                     # trägt Kartons hinaus und wieder hinein
			var lap := length - 1.0
			var t := fposmod(minf(gone, gone + left - length) - length, lap * 2.0 + 4.0)
			var rest := clampf(gone + left - length * 2.0, 0.0, 6.0)
			var off := 0.0 if t < 1.0 or t > lap * 2.0 + 3.0 else t - 1.0 if t < lap + 1.0 else lap if t < lap + 2.0 else lap * 2.0 + 2.0 - t
			off = minf(off, maxf(0.0, minf(gone, left) - length) if rest > 0.0 else 0.0)
			back = t < lap + 1.0
			s = length - off
			walk = 1.0 if off > 0.02 and off < lap - 0.02 else 0.0
		var here := along(way, s)
		var heading := here.heading + (PI if back else 0.0) as float
		var facing := lerp_angle(heading, float(spot.yaw), smoothstep(length - TURN * 0.3, length + TURN, s))
		return {"out": true, "at": here.at, "yaw": facing, "act": what, "walk": walk, "door": 1.0 - smoothstep(DOOR * 0.75, DOOR, s)}
	return {"out": false}


static func length_of(way: PackedVector3Array) -> float:
	var sum := 0.0
	for i in way.size() - 1:
		sum += way[i].distance_to(way[i + 1])
	return sum


## Punkt und Laufrichtung nach s Metern.
static func along(way: PackedVector3Array, s: float) -> Dictionary:
	var left := maxf(s, 0.0)
	var heading := 0.0
	for i in way.size() - 1:
		var d := way[i + 1] - way[i]
		var l := d.length()
		if l < 0.001:
			continue
		if Vector2(d.x, d.z).length() > 0.05:                   # beim Klettern bleibt die Richtung
			heading = atan2(d.x, d.z)
		if left <= l:
			# In den Ecken weich drehen
			var next := heading
			if i + 2 < way.size():
				var e := way[i + 2] - way[i + 1]
				if Vector2(e.x, e.z).length() > 0.05:
					next = atan2(e.x, e.z)
			return {"at": way[i] + d * (left / l), "heading": lerp_angle(heading, next, 0.5 * smoothstep(l - 0.3, l, left))}
		left -= l
	return {"at": way[way.size() - 1], "heading": heading}
