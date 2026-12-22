class_name LooseParts
extends RefCounted
## Anbauteile des Vans, die ein Aufprall löst: Stoßstangen, Spiegel und Kennzeichen halten einiges aus,
## hängen dann lose und fallen beim nächsten kräftigen Treffer ab. Ohne Nodes; was man davon sieht,
## macht VanDamage.

enum Stage { FIXED, LOOSE, OFF }

const LOOSE_AT := 0.34
const OFF_AT := 1.0
## Reihenfolge im Netz und im Spielstand: nur hinten anfügen
const NAMES: Array[StringName] = [&"BumperFront", &"BumperRear", &"MirrorL", &"MirrorR", &"PlateFront", &"PlateRear"]
## Name → [Mitte, halbe Größe, Reichweite (m), wie empfindlich]
const SPEC := {
	&"BumperFront": [Vector3(0, 0.475, -2.38), Vector3(0.91, 0.10, 0.14), 0.55, 1.05],
	&"BumperRear": [Vector3(0, 0.475, 2.38), Vector3(0.91, 0.10, 0.14), 0.55, 1.05],
	&"MirrorL": [Vector3(-1.10, 1.30, -1.01), Vector3(0.11, 0.13, 0.05), 0.60, 1.7],
	&"MirrorR": [Vector3(1.10, 1.30, -1.01), Vector3(0.11, 0.13, 0.05), 0.60, 1.7],
	&"PlateFront": [Vector3(0, 0.475, -2.50), Vector3(0.27, 0.065, 0.01), 0.70, 1.3],
	&"PlateRear": [Vector3(0, 0.76, 2.37), Vector3(0.27, 0.07, 0.01), 0.70, 1.3],
}
## Fällt dieses Teil, nimmt es das andere mit
const HOLDS := {&"BumperFront": &"PlateFront"}

var strain := PackedFloat32Array()     ## je Teil: 0 heil, ab LOOSE_AT lose, ab OFF_AT weg


func _init() -> void:
	strain.resize(NAMES.size())


func clear() -> void:
	strain.fill(0.0)


func is_empty() -> bool:
	return missing() == 0.0 and strain.count(0.0) == strain.size()


func stage(part: StringName) -> Stage:
	var s := strain[NAMES.find(part)]
	return Stage.OFF if s >= OFF_AT else (Stage.LOOSE if s >= LOOSE_AT else Stage.FIXED)


## Wie viele Teile fehlen; lose zählen halb.
func missing() -> float:
	var n := 0.0
	for part in NAMES:
		n += float(stage(part)) * 0.5
	return n


## Treffer am Fahrzeug: belastet, was in der Nähe sitzt. Ein heiles Teil fällt nie sofort ab, es hängt
## nach dem ersten Treffer höchstens lose.
func strike(at: Vector3, power: float) -> void:
	for i in NAMES.size():
		var spec: Array = SPEC[NAMES[i]]
		var gap := ((at - (spec[0] as Vector3)).abs() - (spec[1] as Vector3)).maxf(0.0).length()
		if gap >= spec[2] or strain[i] >= OFF_AT:
			continue
		var most := OFF_AT if strain[i] >= LOOSE_AT else OFF_AT - 0.05
		strain[i] = _snap(minf(strain[i] + power * float(spec[3]) * (1.0 - gap / float(spec[2])), most))
	for part: StringName in HOLDS:
		if stage(part) == Stage.OFF:
			strain[NAMES.find(HOLDS[part])] = OFF_AT


func pack() -> PackedByteArray:
	var out := PackedByteArray()
	for s in strain:
		out.append(roundi(s * 200.0))
	return out


func unpack(data: PackedByteArray) -> void:
	clear()
	for i in mini(data.size(), strain.size()):
		strain[i] = minf(data[i] / 200.0, OFF_AT)


static func _snap(s: float) -> float:
	return roundi(s * 200.0) / 200.0
