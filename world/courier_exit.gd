class_name CourierExit
extends RefCounted
## Rückweg des Paketboten, ohne Szene: Türen des Postvans, an denen er einsteigen kann, und ob ihn gerade
## jemand sieht. Findet er nicht zurück, verschwindet er erst, wenn niemand hinschaut.

const SIDE := 0.65               ## Abstand vor einer Tür (m)
const FAR := 130.0               ## weiter weg fällt es nicht auf (m)
const CLOSE := 5.0               ## so nah sieht man ihn auch aus dem Augenwinkel (m)
const CORNER := 0.1              ## ab hier (Kosinus) ist er außerhalb des Bildes, mit Reserve fürs Umdrehen
const EYES := 1.2                ## Augenhöhe der Zuschauer (m)
const SPOTS: Array[Vector3] = [Vector3(0, 0.2, 0), Vector3(0, 1.2, 0), Vector3(0.45, 0.8, 0), Vector3(-0.45, 0.8, 0), Vector3(0, 0.8, 0.45), Vector3(0, 0.8, -0.45)]


## Plätze vor den Türen in Fahrzeugkoordinaten, die liebste zuerst: Schiebetür, Heck, Fahrer, Beifahrer.
## span: Stoßstangen vorn und hinten (z)
static func doors(slide: Vector3, width: float, span: Vector2) -> Array[Vector3]:
	var x := width * 0.5 + SIDE
	return [slide, Vector3(0, 0, span.y + SIDE), Vector3(-x, 0, span.x + 1.3), Vector3(x, 0, span.x + 1.3)]


## Sieht ihn gerade niemand? covered(von, nach) sagt, ob etwas Festes dazwischen steht.
static func hidden(at: Vector3, viewers: Array[TrafficSpawner.Viewer], covered: Callable) -> bool:
	for w in viewers:
		var rel := at - w.pos
		var d := rel.length()
		if d > FAR or (d > CLOSE and rel.dot(w.look) < CORNER * d):
			continue
		if not SPOTS.all(func(s: Vector3) -> bool: return covered.call(w.pos + Vector3.UP * EYES, at + s)):
			return false
	return true
