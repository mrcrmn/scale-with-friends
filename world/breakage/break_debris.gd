class_name BreakDebris
extends Node3D
## Bruchstücke: Sie fliegen, prallen vom Boden und vom Van ab und verschwinden nach einer Weile. Jeder Rechner
## rechnet seine eigenen. Sie liegen in keiner Ebene: Van, Räder, Verkehr und Paketbote bemerken sie nicht.
## Zerlegt wird schon beim Heranfahren in einem eigenen Thread, damit der Aufprall nicht ruckt.

const MOST := 24                 ## so viele gleichzeitig; das älteste weicht
const LIFE := 14.0               ## s bis zum Schrumpfen
const SHRINK := 0.6
const HITS := 1 | 8              ## prallen gegen Welt und Fahrzeuge
const CACHE := 96
const SMALL := 0.45              ## m: kleinere Teile werfen keinen Schatten, das spart Zeichenaufrufe

var _bodies: Array[Dictionary] = []      ## {"body", "t"}
var _ready_parts := {}           ## Schlüssel → Array[{"mesh", "box", "shape"}]
var _grip := PhysicsMaterial.new()
var _tasks := {}                 ## Schlüssel → [Aufgabe, Ergebnis]
var _late: Array = []            ## [Stück, Geschwindigkeit, Stoßstange], sobald zerlegt


func _init() -> void:
	name = "Bruchstuecke"
	_grip.friction = 0.95
	_grip.bounce = 0.15


func _exit_tree() -> void:
	for t: Array in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(t[0])
	_tasks.clear()


## Gleich aussehende Stücke teilen sich ihre Bruchstücke.
static func key_of(p: BreakPiece) -> int:
	var look := []
	for q in p.family():
		for b in q.bits:
			if b.mat:
				var at: Transform3D = p.frame.affine_inverse() * b.home * b.xf
				look.append([b.source[Mesh.ARRAY_VERTEX].size(), b.tint, Vector3i((at.origin * 50.0).round()), Vector3i((at.basis.get_scale() * 50.0).round()),
					hash((b.source[Mesh.ARRAY_VERTEX] as PackedVector3Array).slice(0, 12)), hash((b.source[Mesh.ARRAY_COLOR] as PackedColorArray).slice(0, 1)) if b.source[Mesh.ARRAY_COLOR] else 0])
	return hash(look)


static func _order(p: BreakPiece) -> Array:
	var out := []
	for q in p.family():
		for b in q.bits:
			if b.mat:
				out.append({"arrays": b.source, "xf": p.frame.affine_inverse() * b.home * b.xf, "mat": b.mat, "tint": b.tint})
	return out


## Bruchstücke vorab rechnen, sobald der Van auf das Stück zufährt.
func prepare(p: BreakPiece) -> void:
	if p.kind.mode != BreakKind.Mode.BREAKS or not p.has_meta(&"bruch"):
		p.set_meta(&"bruch", key_of(p))
	var key: int = p.get_meta(&"bruch")
	if p.kind.mode != BreakKind.Mode.BREAKS or _ready_parts.has(key) or _tasks.has(key):
		return
	var order := _order(p)
	var into: Array = []
	var count := p.kind.bits
	_tasks[key] = [WorkerThreadPool.add_task(func() -> void: into.append_array(BreakShape.shatter(order, count, key)), false, "Bruchstücke"), into]


func _finish(key: int) -> void:
	var out := []
	for part: Dictionary in _tasks[key][1]:
		var mesh := ArrayMesh.new()
		for mat: Material in part.faces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.faces[mat])
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		var shape := ConvexPolygonShape3D.new()
		shape.points = part.hull
		out.append({"mesh": mesh, "box": part.box, "shape": shape})
	_tasks.erase(key)
	if _ready_parts.size() >= CACHE:
		_ready_parts.erase(_ready_parts.keys()[0])
	_ready_parts[key] = out


## Das Stück zerspringt; velocity: Geschwindigkeit des Vans, nose: Mitte der Stoßstange. Ist es noch nicht
## zerlegt (ein anderer fährt), fliegen die Teile ein paar Bilder später, statt dass es ruckt.
func burst(p: BreakPiece, velocity: Vector3, nose: Vector3) -> void:
	prepare(p)
	var key: int = p.get_meta(&"bruch")
	if _tasks.has(key):
		_late.append([p, velocity, nose])
		return
	for part: Dictionary in _ready_parts.get(key, []):
		var box: AABB = part.box
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = HITS
		body.mass = p.kind.weight
		body.linear_damp = 0.25
		body.angular_damp = 1.4
		body.physics_material_override = _grip
		var col := CollisionShape3D.new()
		col.shape = part.shape
		body.add_child(col)
		var mi := MeshInstance3D.new()
		mi.mesh = part.mesh
		mi.visibility_range_end = 160.0
		if box.get_longest_axis_size() < SMALL:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		body.transform = p.frame * Transform3D(Basis(), box.get_center() + Vector3.UP * 0.04)
		# Leichtes fliegt weiter als der Van, seitlich weg von seiner Mitte
		var side := body.position - nose
		side.y = 0.0
		side -= side.project(velocity)
		var high := clampf(box.get_center().y, 0.3, 2.5)
		body.linear_velocity = velocity * randf_range(0.7, 1.15) + side.limit_length(1.2) * randf_range(1.0, 3.0) \
			+ Vector3.UP * (randf_range(1.6, 3.6) + velocity.length() * 0.12)
		var roll := Vector3.UP.cross(velocity).normalized() * velocity.length() * 0.5 / high
		body.angular_velocity = (roll + Vector3(randf_range(-3, 3), randf_range(-4, 4), randf_range(-3, 3))).limit_length(14.0)
		add_child(body)
		_bodies.append({"body": body, "t": 0.0, "mesh": mi})
	while _bodies.size() > MOST:
		(_bodies.pop_front().body as Node).queue_free()


func _process(delta: float) -> void:
	for key: int in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[key][0]):
			WorkerThreadPool.wait_for_task_completion(_tasks[key][0])
			_finish(key)
			var due := _late.filter(func(l: Array) -> bool: return l[0].get_meta(&"bruch") == key)
			_late = _late.filter(func(l: Array) -> bool: return not due.has(l))
			for l: Array in due:
				burst(l[0], l[1], l[2])
			break                          # höchstens ein neues Netz je Bild
	for i in range(_bodies.size() - 1, -1, -1):
		var b := _bodies[i]
		b.t += delta
		if b.t > LIFE:
			var left := 1.0 - (float(b.t) - LIFE) / SHRINK
			if left <= 0.0:
				(b.body as Node).queue_free()
				_bodies.remove_at(i)
			else:
				(b.mesh as Node3D).scale = Vector3.ONE * left
