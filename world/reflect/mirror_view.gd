class_name MirrorView
extends RefCounted
## Rechnet die Spiegelung an einer ebenen Fläche (ohne Nodes): Das Auge wird hinter die Fläche
## gespiegelt und schaut von dort senkrecht durch sie hindurch in den Raum, wie durch ein Fenster.
## Das Bild füllt genau die Fläche. Kamera (PlanarView) und Raytracing (RayView) malen dasselbe
## Fenster, deshalb zeigt es derselbe Shader.
##
## plane: Mitte der Fläche, x nach rechts (vom Betrachter aus), y nach oben, z zum Betrachter,
## Achsen der Länge 1. size: Breite und Höhe in Metern.

const NEAR := 0.03      ## näher ans Glas rückt das Auge für die Rechnung nicht


## Abstand des Auges von der Ebene; negativ heißt, es schaut auf die Rückseite.
static func depth(plane: Transform3D, eye: Vector3) -> float:
	return (eye - plane.origin).dot(plane.basis.z)


## Spiegelbild des Auges hinter der Fläche.
static func image(plane: Transform3D, eye: Vector3) -> Vector3:
	var e := plane.affine_inverse() * eye
	return plane * Vector3(e.x, e.y, -maxf(e.z, NEAR))


## Kamera im Spiegelbild des Auges, Blick senkrecht durch die Fläche in den Raum.
static func camera(plane: Transform3D, eye: Vector3) -> Transform3D:
	var b := plane.basis
	return Transform3D(Basis(-b.x, b.y, -b.z), image(plane, eye))


## Schiefe Sichtpyramide dazu: [Höhe, Versatz, Nahebene] für Camera3D.set_frustum. Die Nahebene liegt
## auf der Fläche, so bleibt alles hinter dem Spiegel weg. gap rückt sie ein Stück in den Raum.
static func frustum(plane: Transform3D, size: Vector2, eye: Vector3, gap := 0.0) -> Array:
	var e := plane.affine_inverse() * eye
	var d := maxf(e.z, NEAR)
	var k := (d + gap) / d
	return [size.y * k, Vector2(e.x, -e.y) * k, d + gap]


## Bildstelle (0–1, oben links beginnend), an der ein Punkt der Fläche sein Spiegelbild findet.
## p in Metern von der Mitte der Fläche.
static func uv(p: Vector2, size: Vector2) -> Vector2:
	return Vector2(0.5 - p.x / size.x, 0.5 - p.y / size.y)


## Abstand des Auges zum nächsten Punkt der Fläche.
static func distance(plane: Transform3D, size: Vector2, eye: Vector3) -> float:
	var e := plane.affine_inverse() * eye
	var on := Vector2(clampf(e.x, -size.x * 0.5, size.x * 0.5), clampf(e.y, -size.y * 0.5, size.y * 0.5))
	return e.distance_to(Vector3(on.x, on.y, 0.0))
