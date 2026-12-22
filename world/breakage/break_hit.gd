class_name BreakHit
extends RefCounted
## Rechnet, was der Van im nächsten Augenblick trifft und was das bewirkt. Ohne Nodes.

const AHEAD := 3.0               ## Physiktakte voraus: Das Stück muss weg sein, bevor der Van dagegenstößt
const SKIN := 0.08               ## m Vorsprung zur Karosserie
const FULL := 18.0               ## m/s: ab hier wird es nicht mehr schlimmer
const LEAN_MAX := deg_to_rad(80.0)


## Trifft der Van (Lage van, Geschwindigkeit velocity) das Stück in den nächsten Takten?
static func touches(van: Transform3D, half: Vector3, velocity: Vector3, dt: float, piece: BreakPiece) -> bool:
	var low := piece.low_box()
	var there := van.affine_inverse() * piece.frame * low.get_center()
	# Unter dem Van hindurch oder über das Stück hinweg
	if there.y + low.size.y * 0.5 < 0.12 or there.y - low.size.y * 0.5 > half.y * 2.0:
		return false
	var way := velocity * dt * AHEAD
	var mid := van.origin + way * 0.5
	var right := Vector2(van.basis.x.x, van.basis.x.z).normalized()
	var back := Vector2(van.basis.z.x, van.basis.z.z).normalized()
	var flat := Vector2(way.x, way.z)
	var size := Vector2(half.x + absf(flat.dot(right)) * 0.5, half.z + absf(flat.dot(back)) * 0.5) + Vector2.ONE * SKIN
	var c := piece.frame * low.get_center()
	return overlap(Vector2(mid.x, mid.z), right, size, Vector2(c.x, c.z),
		Vector2(piece.frame.basis.x.x, piece.frame.basis.x.z), Vector2(low.size.x, low.size.z) * 0.5)


## Überschneiden sich zwei gedrehte Rechtecke? u: Richtung der ersten Halbachse.
static func overlap(a: Vector2, a_u: Vector2, a_half: Vector2, b: Vector2, b_u: Vector2, b_half: Vector2) -> bool:
	var a_v := a_u.orthogonal()
	var b_v := b_u.orthogonal()
	var gap := b - a
	for axis: Vector2 in [a_u, a_v, b_u, b_v]:
		var reach := absf(a_u.dot(axis)) * a_half.x + absf(a_v.dot(axis)) * a_half.y + absf(b_u.dot(axis)) * b_half.x + absf(b_v.dot(axis)) * b_half.y
		if absf(gap.dot(axis)) > reach:
			return false
	return true


## Tempo, das ein Treffer kostet (m/s): wer schneller ist, verliert etwas mehr, aber nie alles.
static func loss(kind: BreakKind, speed: float) -> float:
	return minf(kind.loss * lerpf(0.6, 1.2, clampf(speed / FULL, 0.0, 1.0)), speed * 0.6)


## Neue Biegung nach einem Treffer; ein zweiter drückt weiter.
static func lean(before: Vector2, kind: BreakKind, velocity: Vector3) -> Vector2:
	var flat := Vector2(velocity.x, velocity.z)
	var angle := deg_to_rad(kind.lean) * lerpf(0.5, 1.0, clampf(flat.length() / FULL, 0.0, 1.0))
	return (before + flat.normalized() * angle).limit_length(LEAN_MAX)


## Wucht für die Effekte: 0 (gerade so) bis 1.
static func strength(kind: BreakKind, speed: float) -> float:
	return clampf(speed / FULL, 0.1, 1.0) * clampf(0.35 + kind.loss * 0.35, 0.0, 1.0)


## Wie stark ein umgefahrenes Stück den Van verbeult, 0–1 wie bei VanDamage.hit(): Hütchen und Blumen
## gar nicht, ein Zaunfeld gibt eine Schramme, der Laternenmast eine ordentliche Beule.
static func dent(kind: BreakKind, speed: float) -> float:
	return clampf(speed / FULL, 0.0, 1.0) * clampf((kind.loss - 0.15) * 0.6, 0.0, 1.0)
