class_name TriggerModes
extends RefCounted
## Die Gefühle für L2 und R2 am DualSense, ohne Nodes: Aus Stärke und Druckpunkt (beide 0–1) wird ein Effekt
## für TriggerFeel.put(), dazu die Kurve des Widerstands zum Zeichnen.

## Art des Effekts, wie im Modul (addons/dualsense_triggers/src)
enum Kind { OFF, RESIST, WEAPON, VIBRATE, SLOPE, ZONES }

const COUNT := 10               ## so viele Druckzonen kennt der Trigger
const GIVE := 0.25              ## so lang ist der Weg vom Druckpunkt bis zum Durchbrechen
const BUZZ := 0.35              ## Tempo des Ratterns
const LIGHT := 0.15             ## Gaspedal vor der Kante
const AFTER := 0.45             ## und dahinter

## id, Name, wie es sich anfühlt, wofür im Spiel, Druckpunkt zu Beginn (−1 = keiner)
const LIST: Array[Array] = [
	[&"off", "Off", "Moves freely.", "To compare", -1.0],
	[&"resist", "Resistance", "Evenly heavy from one point on.", "Brakes, pushing a crate", 0.2],
	[&"weapon", "Trigger break", "Builds pressure, then snaps through.", "Darts, pool shot, box cutter", 0.3],
	[&"slope", "Rising", "Gets heavier the further you pull.", "Drawing the bow, charging a pool shot", 0.1],
	[&"vibrate", "Vibration", "The trigger itself rattles.", "Cordless drill, engine at the limit", 0.1],
	[&"zones", "Notches", "Clicks from notch to notch.", "Valve wheels at the power station", 0.0],
	[&"throttle", "Throttle with an edge", "Light at first, then a clear edge.", "Accelerating in the van", 0.7],
]


static func point_of(mode: StringName) -> float:
	for m in LIST:
		if m[0] == mode:
			return m[4]
	return -1.0


## {kind, values} für TriggerFeel.put()
static func effect(mode: StringName, strength: float, point: float) -> Dictionary:
	var at := maxf(point, 0.0)
	match mode if strength > 0.0 else &"off":
		&"resist":
			return _with(Kind.RESIST, [at, strength])
		&"weapon":
			return _with(Kind.WEAPON, [at, minf(at + GIVE, 1.0), strength])
		&"slope":
			return _with(Kind.SLOPE, [at, 1.0, strength * 0.1, strength])
		&"vibrate":
			return _with(Kind.VIBRATE, [at, strength, BUZZ])
		&"zones", &"throttle":
			return _with(Kind.ZONES, range(COUNT).map(func(i: int) -> float: return force(mode, strength, point, (i + 0.5) / COUNT)))
	return _with(Kind.OFF, [])


## Derselbe Effekt schwächer: how 0–1 aus den Einstellungen, 0 = aus. Wege und Tempo bleiben.
static func scaled(e: Dictionary, how: float) -> Dictionary:
	if how <= 0.0:
		return effect(&"off", 0.0, 0.0)
	var values: PackedFloat32Array = e.values.duplicate()
	for i: int in {Kind.RESIST: [1], Kind.WEAPON: [2], Kind.VIBRATE: [1], Kind.SLOPE: [2, 3], Kind.ZONES: range(values.size())}.get(e.kind, []):
		values[i] *= how
	return {"kind": e.kind, "values": values}


static func _with(kind: Kind, values: Array) -> Dictionary:
	return {"kind": kind, "values": PackedFloat32Array(values)}


## Widerstand 0–1, wenn der Trigger so weit gedrückt ist
static func force(mode: StringName, strength: float, point: float, pressed: float) -> float:
	var at := maxf(point, 0.0)
	var zone := mini(int(pressed * COUNT), COUNT - 1)
	var from := mini(roundi(at * COUNT), COUNT - 1)
	match mode:
		&"resist", &"vibrate":
			return strength if pressed >= at else 0.0
		&"weapon":
			return strength if pressed >= at and pressed < at + GIVE else 0.0
		&"slope":
			return lerpf(strength * 0.1, strength, inverse_lerp(at, 1.0, pressed)) if pressed >= at else 0.0
		&"zones":
			return strength if zone >= from and (zone - from) % 3 == 1 else 0.0
		&"throttle":
			return strength if zone == from else strength * (LIGHT if zone < from else AFTER)
	return 0.0
