class_name Wear
## Gebrauchsspuren als Decals (assets/decals/*.svg): Flecken, Risse, Ablaufspuren, Aufkleber. Sie legen
## sich auf die Fläche darunter, ohne dass das Modell dafür etwas mitbringen muss.

const DIR := "res://assets/decals/%s.svg"
const DEPTH := 0.14          ## so dick ist das Projektionsfeld; dünn, damit niemand Flecken abbekommt
const SEEN := 26.0           ## ab hier blenden sie aus


## Ein Decal. at liegt auf der Fläche, normal zeigt aus ihr heraus; turn dreht es in der Fläche (rad).
## An Wänden steht das Bild aufrecht, auf dem Boden zeigt seine Oberkante nach -Z.
static func add(parent: Node3D, id: StringName, at: Vector3, normal: Vector3, size: Vector2, turn := 0.0, alpha := 1.0) -> Decal:
	if Args.plain:
		return null
	var d := Decal.new()
	d.texture_albedo = load(DIR % id)
	d.size = Vector3(size.x, DEPTH, size.y)
	d.modulate = Color(1, 1, 1, alpha)
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.normal_fade = 0.6      # nicht um Kanten herumlaufen
	d.distance_fade_enabled = true
	d.distance_fade_begin = SEEN
	d.distance_fade_length = 8.0
	var down := Vector3.DOWN if absf(normal.y) < 0.7 else Vector3.BACK
	var x := normal.cross(down).normalized()
	d.basis = Basis(x, normal, x.cross(normal)) * Basis(Vector3.UP, turn)
	d.position = at
	parent.add_child(d)
	return d


## Mehrere auf einmal: [id, at, normal, size, turn, alpha], die letzten beiden dürfen fehlen.
static func add_all(parent: Node3D, list: Array) -> void:
	for e: Array in list:
		Wear.add(parent, e[0], e[1], e[2], e[3], e[4] if e.size() > 4 else 0.0, e[5] if e.size() > 5 else 1.0)
