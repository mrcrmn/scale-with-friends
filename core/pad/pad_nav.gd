class_name PadNav
extends RefCounted
## Wohin das Steuerkreuz den Zeiger springen lässt, ohne Nodes: das nächste Rechteck in dieser
## Richtung, seitlicher Versatz kostet extra.

const SIDEWAYS := 2.5      ## Gewicht des Versatzes quer zur Richtung
const AHEAD := 3.0         ## so weit muss die Mitte in der Richtung liegen
const CONE := 4.0          ## seitlich höchstens so viel weiter weg als nach vorn, mit ROOM als Mindestmaß
const ROOM := 40.0
const BESIDE := 0.4        ## überlappen sie sich in der Richtung mehr als so weit, liegen sie nebeneinander


## Nummer des nächsten Rechtecks von from aus, -1 = keins
static func pick(from: Rect2, dir: Vector2i, rects: Array[Rect2]) -> int:
	var d := Vector2(dir)
	var side := Vector2(absf(d.y), absf(d.x))
	var best := -1
	var least := INF
	for i in rects.size():
		var r := rects[i]
		var way := r.get_center() - from.get_center()
		if way.dot(d) < AHEAD or r == from:
			continue
		# Lücke zwischen den Kanten in der Richtung und quer dazu (0 = überlappen sich)
		var gap := _gap(from, r, d)
		if gap < -BESIDE * minf(absf(from.size.dot(d)), absf(r.size.dot(d))):
			continue
		gap = maxf(gap, 0.0)
		var off := maxf(maxf(_gap(from, r, side), _gap(from, r, -side)), 0.0)
		if off > maxf(gap, ROOM) * CONE:
			continue   # schräg am anderen Ende des Bildschirms: Dafür gibt es die andere Richtung
		var score := gap + off * SIDEWAYS + absf(way.dot(side)) * 0.12 + way.dot(d) * 0.05
		if score < least:
			least = score
			best = i
	return best


## Abstand von der Kante von a zur zugewandten Kante von b, in Richtung d (negativ = überlappt)
static func _gap(a: Rect2, b: Rect2, d: Vector2) -> float:
	if d.x > 0.0:
		return b.position.x - a.end.x
	if d.x < 0.0:
		return a.position.x - b.end.x
	return b.position.y - a.end.y if d.y > 0.0 else a.position.y - b.end.y
