class_name BlobOutline
extends RefCounted
## Umriss des Körpers als Rechnung (ohne Nodes), damit die Arme ihm ausweichen, statt darin zu
## verschwinden. Alles in Koordinaten des Körpers (BlobModel.pivot). Dieselbe Form wie body_r() und
## belly() in tools/blender/build_blob.py; test_blob_outline.gd vergleicht sie mit dem Modell.

const MID := 0.6                  ## Mitte, halbe Höhe und Radius (m)
const HALF := 0.624
const RADIUS := 0.42
const STEPS := 4                  ## so oft wird nachgerückt; meist reicht einmal
const CLOSE := 0.0005             ## so genau (m)


## Abstand der Haut von der Körperachse auf Höhe y; front: 1 genau vorn, 0 an der Seite und hinten.
static func radius(y: float, front := 0.0) -> float:
	var u := (y - MID) / HALF
	if absf(u) >= 1.0:
		return 0.0
	var r := RADIUS * pow(1.0 - pow(absf(u), 2.25), 1.0 / 2.25)
	r *= (1.0 - 0.055 * u) * (1.0 - 0.035 * exp(-pow((u - 0.06) / 0.24, 2.0)))
	return r + 0.022 * exp(-pow((y - 0.38) / 0.2, 2.0)) * front


## So tief steckt der Punkt im Körper (m, negativ: so weit ist er davor).
static func depth(p: Vector3) -> float:
	var far := Vector2(p.x, p.z).length()
	var front := maxf(-p.z, 0.0) / maxf(far, 0.0001)
	return radius(p.y, front * front) - far          # der Bauch schiebt sich nur nach vorn, nicht zur Seite


## Richtung nach außen, waagerecht. side entscheidet auf der Körperachse.
static func away(p: Vector3, side: float) -> Vector3:
	var flat := Vector3(p.x, 0.0, p.z)
	return flat.normalized() if flat.length_squared() > 0.0001 else Vector3(side, 0.0, 0.0)


## Punkt so weit nach außen schieben, dass eine Kugel mit Radius room darum frei liegt.
static func push(p: Vector3, room: float, side: float) -> Vector3:
	var deep := depth(p) + room
	return p + away(p, side) * deep if deep > 0.0 else p


## Arm an der Schulter at so weit nach außen drehen, dass seine Stellen frei liegen.
## spots: Stellen im Arm, w = Radius, der dort frei bleiben soll.
static func clear(at: Vector3, turn: Basis, spots: Array[Vector4], side: float) -> Basis:
	for step in STEPS:
		var free := true
		for s in spots:
			var arm := turn * Vector3(s.x, s.y, s.z)
			var deep := depth(at + arm) + s.w
			if deep < CLOSE:
				continue
			var axis := arm.cross(away(at + arm, side))
			var lever := axis.length()
			if lever > 0.01:
				turn = Basis(axis / lever, minf(deep / lever, 0.6)) * turn
				free = false
		if free:
			break
	return turn
