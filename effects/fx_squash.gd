class_name FxSquash
extends RefCounted
## Stauchen und Strecken: Getroffene Gegenstände geben nach und federn aus, die Unterseite bleibt
## dabei am Boden. Wirkt nur auf die Optik (Prop.visual), nie auf den Physikkörper.

const LIMIT := 0.45
const REST := 0.002

var _live := {}   ## Instanz-ID → {node, scale, pos, axis, foot, spring}


## amount: Anteil der Höhe, um den es höchstens nachgibt (negativ = strecken). size: Maße des Gegenstands.
func hit(node: Node3D, amount: float, size := Vector3.ONE) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var id := node.get_instance_id()
	if not _live.has(id):
		# Die Achse, die gerade am ehesten nach oben zeigt
		var up := node.global_basis.orthonormalized().inverse() * Vector3.UP
		var axis := up.abs().max_axis_index()
		var foot := Vector3.ZERO
		foot[axis] = -signf(up[axis]) * size[axis] * 0.5
		_live[id] = {"node": node, "scale": node.scale, "pos": node.position, "axis": axis, "foot": foot,
			"spring": Jiggle.new(900.0, 13.0)}
	(_live[id].spring as Jiggle).kick(Vector3(0.0, -amount * 36.0, 0.0))


func step(dt: float) -> void:
	for id: int in _live.keys():
		var e: Dictionary = _live[id]
		if not is_instance_valid(e.node):
			_live.erase(id)
			continue
		var node := e.node as Node3D
		var spring := e.spring as Jiggle
		var s := clampf(spring.step(dt).y, -LIMIT, LIMIT)
		if absf(s) < REST and absf(spring.speed.y) < 0.05:
			node.scale = e.scale
			node.position = e.pos
			_live.erase(id)
			continue
		var k := Vector3.ONE / sqrt(1.0 + s)
		k[e.axis] = 1.0 + s
		node.scale = e.scale * k
		node.position = e.pos + e.foot * (Vector3.ONE - k)


func count() -> int:
	return _live.size()
