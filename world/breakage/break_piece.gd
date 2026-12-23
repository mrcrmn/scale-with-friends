class_name BreakPiece
extends RefCounted
## Ein Stück am Straßenrand, das der Van umfahren kann. Es steckt meist in einem verschmolzenen Netz oder
## einer MultiMesh; hier steht, welche Ecken ihm gehören. So verschwindet oder verbiegt es sich, ohne dass
## je ein Zeichenaufruf dazukommt.

enum State { WHOLE, BENT, GONE }

const LOW := 1.3                 ## nur was tiefer sitzt, trifft die Stoßstange
const TRIM := 0.14               ## so weit vor dem Stück sitzt seine Schrift höchstens


## Ein Teil des Stücks in einem gezeichneten Netz
class Bit:
	var mesh: ArrayMesh            ## verschmolzenes Netz …
	var surface := 0
	var first := 0                 ## … und die Ecken darin
	var count := 0
	var multi: MultiMesh           ## oder eine Instanz einer MultiMesh
	var index := -1
	var source: Array = []         ## Felder des Vorbilds (Mesh.ARRAY_*)
	var xf := Transform3D()        ## Vorbild → Netz
	var home := Transform3D()      ## Netz → Welt
	var mat: Material              ## null: nur Schatten oder Licht, daraus wird kein Bruchstück
	var tint := Color.WHITE


var id: StringName
var kind: BreakKind
var frame := Transform3D()       ## Fuß und Drehung um die Hochachse
var box := AABB()                ## ganzes Stück in frame
var bits: Array[Bit] = []
var trim: Array[VisualInstance3D] = []   ## Schrift, Licht und Bewegtes, das daran hängt
var prop: Node3D                 ## steht als eigener Knoten in der Welt: verschwindet als Ganzes samt allem darunter
var absent := false              ## gerade gar nicht aufgestellt (Schilder der Nachbarn): Der Van trifft es nicht
var state := State.WHOLE
var lean := Vector2.ZERO         ## Biegung: Richtung (x, z) mal Winkel in Radiant
var host: BreakPiece             ## steht auf diesem Stück und teilt sein Schicksal
var riders: Array[BreakPiece] = []
var _low := AABB()
var _low_known := false
var _rest := {}                  ## Schrift und Licht → Lage und Ebenen in Ruhe


func _init(model: StringName, k: BreakKind, xf: Transform3D) -> void:
	id = model
	kind = k
	var x := Vector2(xf.basis.x.x, xf.basis.x.z)
	frame = Transform3D(Basis(Vector3.UP, atan2(-x.y, x.x) if x.length() > 0.01 else 0.0), xf.origin)


func foot() -> Vector3:
	return frame.origin


func add(bit: Bit, bounds: AABB) -> void:
	var here := frame.affine_inverse() * bit.home * bit.xf * bounds
	box = here if bits.is_empty() else box.merge(here)
	bits.append(bit)


## Das Stück samt allem, was darauf steht.
func family() -> Array[BreakPiece]:
	var out: Array[BreakPiece] = [self]
	for r in riders:
		out.append_array(r.family())
	return out


## Was davon in Höhe des Vans ist (in frame): ein Mast ist dort schmal, auch mit langem Ausleger.
func low_box() -> AABB:
	if _low_known:
		return _low
	_low_known = true
	var from := frame.affine_inverse()
	var first := true
	for b in bits:
		if b.mat == null:
			continue
		var to := from * b.home * b.xf
		if (to * _bounds(b.source)).position.y > LOW:
			continue
		for v in _below(to * (b.source[Mesh.ARRAY_VERTEX] as PackedVector3Array), b.source[Mesh.ARRAY_INDEX]):
			_low = AABB(v, Vector3.ZERO) if first else _low.expand(v)
			first = false
	if first:
		_low = box
	return _low


## Alle Ecken bis LOW und die Stellen, an denen eine Kante diese Höhe kreuzt: Ein Schilderpfosten hat nur ganz
## unten und ganz oben Ecken.
static func _below(points: PackedVector3Array, index: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	var across := false
	for v in points:
		if v.y <= LOW:
			out.append(v)
		else:
			across = true
	if out.is_empty() or not across:
		return out
	var order: PackedInt32Array = index if index is PackedInt32Array and not (index as PackedInt32Array).is_empty() else PackedInt32Array(range(points.size()))
	for i in order.size():
		var a := points[order[i]]
		var b := points[order[i - 2 if i % 3 == 2 else i + 1]]
		if (a.y > LOW) != (b.y > LOW):
			out.append(a.lerp(b, (LOW - a.y) / (b.y - a.y)))
	return out


static func _bounds(source: Array) -> AABB:
	var out := AABB()
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	for i in points.size():
		out = AABB(points[i], Vector3.ZERO) if i == 0 else out.expand(points[i])
	return out


# --- Zeichnen ---------------------------------------------------------------------------------

## Ganz, gebogen oder weg: in die gezeichneten Netze schreiben.
func draw() -> void:
	for p in family():
		p._draw_as(state, lean, frame.origin)


func _draw_as(how: State, bend: Vector2, pivot: Vector3) -> void:
	if prop:
		prop.visible = how != State.GONE
		return
	for b in bits:
		if b.multi:
			var xf := b.xf
			if how == State.GONE:
				xf = Transform3D(Basis.from_scale(Vector3.ZERO), b.xf.origin)
			elif how == State.BENT:
				xf = b.home.affine_inverse() * BreakShape.tilt(pivot, bend) * b.home * b.xf
			b.multi.set_instance_transform(b.index, xf)
			continue
		var points: PackedVector3Array = b.xf * (b.source[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		if how == State.GONE:
			points.fill(b.home.affine_inverse() * pivot)      # alle Ecken auf einem Punkt: nichts zu zeichnen
		elif how == State.BENT:
			points = b.home.affine_inverse() * BreakShape.bend(b.home * points, pivot, bend)
			b.mesh.custom_aabb = b.mesh.get_aabb().grow(box.size.y) if b.mesh.custom_aabb == AABB() else b.mesh.custom_aabb
		RenderingServer.mesh_surface_update_vertex_region(b.mesh.get_rid(), b.surface, b.first * 12, points.to_byte_array())
	for n in trim:
		if is_instance_valid(n):
			_draw_trim(n, how, bend, pivot)


## Schrift und Licht schalten andere nach der Uhr ein und aus; hier geht es deshalb über Ebenen.
func _draw_trim(n: VisualInstance3D, how: State, bend: Vector2, pivot: Vector3) -> void:
	if not _rest.has(n):
		_rest[n] = [n.global_transform, n.layers, (n as Light3D).light_cull_mask if n is Light3D else 0]
	var rest: Array = _rest[n]
	n.layers = 0 if how == State.GONE else rest[1]
	if n is Light3D:
		(n as Light3D).light_cull_mask = 0 if how == State.GONE else rest[2]
	n.global_transform = BreakShape.lift(pivot, bend) * (rest[0] as Transform3D) if how == State.BENT else rest[0]
	if how == State.WHOLE:
		_rest.erase(n)
