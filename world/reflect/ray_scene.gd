class_name RayScene
extends RefCounted
## Die Welt rund um einen Spiegel, so wie Strahlen sie brauchen: Netze als BLAS (RayMesh), ihre Lage
## als TLAS, dazu Tabellen für Flächen und Materialien. Gesucht wird alle halbe Sekunde, was in der
## Nähe steht; Neues kommt nach und nach dazu, damit kein Bild stockt. Was sich bewegt, wandert jedes
## Bild mit, der Rest bleibt liegen.

const VERTICES := 3_000_000
const INDICES := 9_000_000            ## Werte mit 32 Bit
const PARTS := 65536
const LOOKS := 8192
const INSTANCES := 8000
const SEARCH := 0.5                   ## Sekunden zwischen zwei Suchen
const LOAD_MS := 2.5                  ## so lange lädt ein Bild höchstens Neues nach
const TREES := 45.0                   ## Büschel und Bäume (MultiMesh) nur bis hierhin
const WORDS := 16.0                   ## Schrift (Label3D) nur bis hierhin; was zu klein ist, fällt schon vorher weg

## Ein Knoten der Welt in der TLAS.
class Entry:
	var node: GeometryInstance3D
	var mesh: RayMesh
	var first := 0                    ## erste Zeile in der Tabelle der Flächen
	var looks := PackedInt32Array()
	var tints := PackedInt32Array()   ## je Instanz (MultiMesh), sonst eine
	var at: Array[Transform3D] = []   ## Lage der Instanzen im Knoten (MultiMesh)
	var rows: Array[RDAccelerationStructureInstance] = []
	var xf: Transform3D
	var lively := false
	var visible := true
	var stamp := 0
	var skip := 0                     ## Flächen, die wegbleiben (Bitmaske)
	var words: Array = []             ## Schlüssel der Schrift (Label3D), sonst leer
	var level := 0                    ## Schrift: 1 ohne, 2 mit Rand

var kit: RayKit
var pictures: RayPictures
var geo: RID
var index: RID
var parts: RID
var looks: RID
var tlas: RID
var unpack_shader: RID
var unpack_pipeline: RID
var skin_shader: RID
var skin_pipeline: RID
var cable_shader: RID
var cable_pipeline: RID
var words := RayWords.new()
var hit_range := 0                    ## gemeinsamer Eintrag aller Instanzen in der Treffertabelle
var lights: Array[Light3D] = []
var rooms: Array[ReflectionProbe] = []
var decals: Array[Decal] = []
var full := false                     ## ein Speicher ist voll, es fehlt etwas im Spiegel
var _entries := {}                    ## Instanz-ID → Entry
var _meshes := {}                     ## [Netz-ID, Maske] → RayMesh (null: unbrauchbar)
var _queue: Array[GeometryInstance3D] = []
var _known := {}                      ## Instanz-ID → Nummer der Suche, auch für Unbrauchbares
var _look_at := {}                    ## Schlüssel → erste Zeile der Materialien
var _look_of: Array[Dictionary] = []  ## zum Auffrischen: material, extra, at, data
var _look_turn := 0
var _check_turn := 0
var _checks: Array[Entry] = []
var _vertex_end := 0
var _index_end := 0
var _part_end := 0
var _look_end := 0
var _free := {}                       ## [Speicher, Länge] → Anfänge freier Stücke
var _search := 0
var _wait := 0.0
var _center := Vector3.INF
var _rows: Array[RDAccelerationStructureInstance] = []
var _changed := true                  ## Liste der Instanzen neu zusammenstellen
var _moved := true                    ## TLAS neu bauen


func _init(k: RayKit) -> void:
	kit = k
	geo = kit.storage(VERTICES * 16)
	index = kit.storage(INDICES * 4)
	parts = kit.storage(PARTS * 16)
	looks = kit.storage(LOOKS * RayMaterials.FLOATS * 4)
	pictures = RayPictures.new(kit)
	unpack_shader = kit.shader("ray_unpack")
	unpack_pipeline = kit.keep(kit.rd.compute_pipeline_create(unpack_shader))
	skin_shader = kit.shader("ray_skin")
	skin_pipeline = kit.keep(kit.rd.compute_pipeline_create(skin_shader))
	cable_shader = kit.shader("ray_cable")
	cable_pipeline = kit.keep(kit.rd.compute_pipeline_create(cable_shader))


## Erst wenn die Pipeline steht, hat sie Treffereinträge zu vergeben.
func open(range_id: int) -> void:
	hit_range = range_id
	tlas = kit.keep(kit.rd.tlas_create(INSTANCES, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT))
	kit.rd.tlas_build(tlas, [] as Array[RDAccelerationStructureInstance])


func close() -> void:
	for m: RayMesh in _meshes.values():
		if m:
			m.close(kit.rd)
	for e: Entry in _entries.values():
		if e.mesh and e.mesh.own:
			e.mesh.close(kit.rd)
	_meshes.clear()
	_entries.clear()


## Stück eines gemeinsamen Speichers für dieses Netz; -1, wenn er voll ist.
func take(m: RayMesh, end: StringName, n: int) -> int:
	var size := RayScene.block(n)
	var at := _take(end, size, VERTICES if end == &"_vertex_end" else INDICES)
	if at >= 0:
		m.blocks.append([end, at, size])
	return at


## Kleine Stücke werden aufgerundet, damit ein frei gewordenes für das nächste ähnliche passt: Eine Anzeige,
## die jede Sekunde anders lautet, füllte sonst nach und nach den ganzen Speicher.
static func block(n: int) -> int:
	var step := maxi(nearest_po2(n) >> 3, 64)
	return ceili(float(n) / step) * step


func _take(end: StringName, n: int, limit: int) -> int:
	var spare: Array = _free.get([end, n], [])
	if not spare.is_empty():
		return spare.pop_back()
	var at: int = get(end)
	if at + n > limit:
		full = true
		return -1
	set(end, at + n)
	return at


func _give_back(end: StringName, at: int, n: int) -> void:
	if not _free.has([end, n]):
		_free[[end, n]] = []
	_free[[end, n]].append(at)


## Netz freigeben, sein Platz steht dem nächsten offen.
func _close(m: RayMesh) -> void:
	m.close(kit.rd)
	for b in m.blocks:
		_give_back(b[0], b[1], b[2])
	m.blocks.clear()


## Jedes Bild: Umgebung suchen, Neues laden, Bewegtes nachführen, TLAS bauen.
func update(delta: float, scenario: RID, center: Vector3, reach: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = SEARCH
		_look_around(scenario, center, reach)
	_load_some(center)
	_follow()
	_refresh_looks()
	if _changed:
		_changed = false
		_moved = true
		_rows.clear()
		for e: Entry in _entries.values():
			if e.visible:
				_rows.append_array(e.rows)
		if _rows.size() > INSTANCES:
			_rows.resize(INSTANCES)
			full = true
	if _moved:
		_moved = false
		kit.rd.tlas_build(tlas, _rows)


## Ist alles aus der Umgebung geladen?
func ready() -> bool:
	return _search > 1 and _queue.is_empty()


func text() -> String:
	return "%d Knoten, %d Instanzen, %d Netze, %.1f MB Ecken, %.1f MB Indizes, %d Materialien%s" % [_entries.size(), _rows.size(), _meshes.size(),
			_vertex_end * 16 / 1048576.0, _index_end * 4 / 1048576.0, _look_of.size(), ", VOLL" if full else ""]


func _look_around(scenario: RID, center: Vector3, reach: float) -> void:
	if center.distance_to(_center) > 8.0:
		_center = center
		_start_over(_vertex_end > VERTICES * 0.6 or _index_end > INDICES * 0.6 or _part_end > PARTS * 0.6 or _look_end > LOOKS * 0.6 or full)
	_search += 1
	lights.clear()
	rooms.clear()
	decals.clear()
	var box := AABB(center - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
	for id in RenderingServer.instances_cull_aabb(box, scenario):
		if _known.has(id):
			_known[id] = _search
			var e: Entry = _entries.get(id)
			if e:
				e.stamp = _search
				continue
		var o := instance_from_id(id)
		if o is Light3D:
			lights.append(o)
		elif o is ReflectionProbe:
			rooms.append(o)
		elif o is Decal:
			decals.append(o)
		elif not _known.has(id) and (o is MeshInstance3D or o is MultiMeshInstance3D or o is Label3D):
			_known[id] = _search
			var body := _blob_of(o)
			if body:
				for part in ModelLib.meshes(body):         # auch die gerade unsichtbaren Münder
					if not _known.has(part.get_instance_id()) or part == o:
						_known[part.get_instance_id()] = _search
						_queue.push_front(part)
			else:
				_queue.append(o)
	for id: int in _entries.keys():
		var e: Entry = _entries[id]
		if not is_instance_valid(e.node) or (e.stamp != _search and not e.lively) or e.mesh.stale:
			_remove(id)
			continue
		e.mesh.used = _search
		if not e.lively and not e.node.global_transform.is_equal_approx(e.xf):
			e.lively = true
		_set_visible(e, _seen(e.node, center))
	for id: int in _known.keys():
		if _known[id] != _search and not _entries.has(id):
			_known.erase(id)
	_sweep()


## Anderer Spiegel: Büschel, Bäume und Schrift neu auswählen. all: Speicher sind voll, ganz von vorn anfangen.
func _start_over(all: bool) -> void:
	for id: int in _entries.keys():
		if all or not is_instance_valid(_entries[id].node) or _entries[id].node is MultiMeshInstance3D or _entries[id].node is Label3D:
			_remove(id)
	_queue.clear()
	for id: int in _known.keys():
		if not _entries.has(id):
			_known.erase(id)
	if all:
		for m: RayMesh in _meshes.values():
			if m:
				m.close(kit.rd)
		_meshes.clear()
		_vertex_end = 0
		_index_end = 0
		_part_end = 0
		_look_end = 0
		_look_at.clear()
		_look_of.clear()
		pictures.clear()
		words.clear()
		_free.clear()
		full = false


## Netze freigeben, die eine Weile keiner mehr braucht.
func _sweep() -> void:
	for key: Array in _meshes.keys():
		var m: RayMesh = _meshes[key]
		if m and (m.stale or _search - m.used > 40):
			_close(m)
			_meshes.erase(key)


func _remove(id: int) -> void:
	var e: Entry = _entries[id]
	if e.mesh.own:
		_close(e.mesh)
	_give_back(&"_part_end", e.first, e.at.size() * e.mesh.surfaces.size())
	_entries.erase(id)
	_known.erase(id)
	_checks.erase(e)
	_changed = true


## Knoten vergessen und gleich wieder einlesen.
func _again(n: GeometryInstance3D) -> void:
	_remove(n.get_instance_id())
	_known[n.get_instance_id()] = _search
	_queue.push_front(n)


static func _blob_of(n: Node) -> BlobModel:
	for i in 9:
		if n == null:
			return null
		if n is BlobModel:
			return n
		n = n.get_parent()
	return null


func _seen(n: GeometryInstance3D, center: Vector3) -> bool:
	if not n.is_visible_in_tree() or n.layers == BlobModel.LAYER_HANDS:
		return false
	if n.visibility_range_end > 0.0 or n.visibility_range_begin > 0.0:
		var far := n.global_position.distance_to(center)
		return far >= n.visibility_range_begin and (n.visibility_range_end <= 0.0 or far <= n.visibility_range_end)
	return true


func _set_visible(e: Entry, on: bool) -> void:
	if e.visible != on:
		e.visible = on
		_changed = true


func _load_some(center: Vector3) -> void:
	var until := Time.get_ticks_usec() + int(LOAD_MS * 1000.0)
	while not _queue.is_empty() and Time.get_ticks_usec() < until:
		var n: Variant = _queue.pop_front()
		if is_instance_valid(n) and (n as Node).is_inside_tree():
			_admit(n, center)


func _admit(n: GeometryInstance3D, center: Vector3) -> void:
	var many := n as MultiMeshInstance3D
	var single := n as MeshInstance3D
	var label := n as Label3D
	var level := RayWords.detail(label, label.global_position.distance_to(center)) if label else 0
	var mesh: Mesh = many.multimesh.mesh if many and many.multimesh else (single.mesh if single else null)
	if level > 0 and label.global_position.distance_to(center) < WORDS:
		mesh = words.mesh(label, level)
	if label and mesh == null and label.text.strip_edges() == "":
		_known.erase(n.get_instance_id())          # noch leer, später noch einmal nachsehen
	if mesh == null or mesh is ImmediateMesh:
		return
	var e := Entry.new()
	e.node = n
	e.level = level
	e.words = RayWords.key(label, level) if label else []
	e.stamp = _search
	e.xf = n.global_transform
	e.lively = _blob_of(n) != null
	e.visible = _seen(n, center)
	e.looks = _looks_of(e, mesh)
	for i in e.looks.size():
		if e.looks[i] < 0:
			e.skip |= 1 << i
	if e.skip == (1 << mesh.get_surface_count()) - 1:
		return
	if many:
		_spread(e, many, center)
		if e.at.is_empty():
			return
	else:
		e.at = [Transform3D()]
		e.tints = PackedInt32Array([-1])
	if single and single.skin and single.get_node_or_null(single.skeleton) is Skeleton3D:
		e.mesh = RaySkin.new(single)
	elif single and RayMaterials.file_of(single.get_active_material(0)) == "cable":
		e.mesh = RayCable.new(single)
		e.lively = true
	if e.mesh == null:
		e.mesh = _mesh(mesh, e.skip, single != null and RayMaterials.file_of(single.get_active_material(0)) == "marks")
		if e.mesh == null:
			return
	elif not e.mesh.load_from(self):
		_close(e.mesh)
		return
	e.first = _take(&"_part_end", e.at.size() * e.mesh.surfaces.size(), PARTS)
	if e.first < 0:
		return
	_write_parts(e)
	var shadow := n.cast_shadow
	for i in e.at.size():
		var r := RDAccelerationStructureInstance.new()
		r.blas = e.mesh.blas
		r.hit_sbt_range = hit_range
		r.id = e.first + i * e.mesh.surfaces.size()
		r.mask = 1 if shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else (2 if shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else 3)
		r.flags = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT
		r.transform = e.xf * e.at[i]
		e.rows.append(r)
	_entries[n.get_instance_id()] = e
	_checks.append(e)
	_changed = true


func _mesh(mesh: Mesh, skip: int, marks := false) -> RayMesh:
	var key := [mesh.get_instance_id(), skip]
	if _meshes.has(key) and _meshes[key] and _meshes[key].stale:
		_close(_meshes[key])
		_meshes.erase(key)
	if not _meshes.has(key):
		var m := RayMesh.new(mesh)
		m.skip = skip
		m.marks = marks
		if not m.load_from(self):
			_close(m)
			m = null
		_meshes[key] = m
	if _meshes[key]:
		_meshes[key].used = _search
	return _meshes[key]


## Instanzen einer MultiMesh in Reichweite, mit ihrer Farbe.
func _spread(e: Entry, n: MultiMeshInstance3D, center: Vector3) -> void:
	var mm := n.multimesh
	if mm.transform_format != MultiMesh.TRANSFORM_3D:
		return
	var all := mm.buffer
	var step := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var number := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	var local := e.xf.affine_inverse() * center
	for i in mini(number, floori(float(all.size()) / step)):
		var o := i * step
		var at := Vector3(all[o + 3], all[o + 7], all[o + 11])
		if at.distance_squared_to(local) > TREES * TREES:
			continue
		e.at.append(Transform3D(Vector3(all[o], all[o + 4], all[o + 8]), Vector3(all[o + 1], all[o + 5], all[o + 9]),
				Vector3(all[o + 2], all[o + 6], all[o + 10]), at))
		var c := Color(all[o + 12], all[o + 13], all[o + 14]) if mm.use_colors else Color.WHITE
		e.tints.append(c.to_abgr32())


func _write_parts(e: Entry) -> void:
	var out := PackedInt32Array()
	for i in e.at.size():
		for s in e.mesh.surfaces.size():
			var p := e.mesh.parts[s]
			out.append_array([p.x, p.y, e.looks[e.mesh.surfaces[s]], e.tints[i]])
	kit.rd.buffer_update(parts, e.first * 16, out.size() * 4, out.to_byte_array())


## Zeile des Materials je Fläche, -1 = bleibt weg.
func _looks_of(e: Entry, mesh: Mesh) -> PackedInt32Array:
	var out := PackedInt32Array()
	if e.node is Label3D:
		for ink in RayWords.colors(e.node, e.level):
			out.append(_look(ink, {}))
		return out
	var single := e.node as MeshInstance3D
	for i in mesh.get_surface_count():
		var mat := single.get_active_material(i) if single else (e.node.material_override if e.node.material_override else mesh.surface_get_material(i))
		var extra := {}
		for key in RayMaterials.instance_values(mat):
			var v: Variant = e.node.get_instance_shader_parameter(key)
			if v != null:
				extra[key] = v
		out.append(_look(mat, extra))
	return out


func _look(mat: Material, extra: Dictionary) -> int:
	var key := [mat, extra]
	if _look_at.has(key):
		return _look_at[key]
	var data := RayMaterials.looks(mat, extra, pictures.layer)
	var at := -1
	if not data.is_empty():
		@warning_ignore("integer_division")
		at = _take(&"_look_end", data.size() / RayMaterials.FLOATS, LOOKS)
		if at >= 0:
			_upload(at, data)
			_look_of.append({"mat": mat, "extra": extra, "at": at, "data": data})
	_look_at[key] = at
	return at


func _upload(at: int, data: PackedFloat32Array) -> void:
	kit.rd.buffer_update(looks, at * RayMaterials.FLOATS * 4, data.size() * 4, data.to_byte_array())


## Reihum ein paar Materialien und Knoten nachsehen: Lampen gehen an, Leuchten blinken, Farben wechseln.
func _refresh_looks() -> void:
	for i in mini(6, _look_of.size()):
		_look_turn = (_look_turn + 1) % _look_of.size()
		var l := _look_of[_look_turn]
		var data := RayMaterials.looks(l.mat, l.extra, pictures.layer)
		if data.size() == l.data.size() and data != l.data:
			l.data = data
			_upload(l.at, data)
	for i in mini(6, _checks.size()):
		if _checks.is_empty():
			break
		_check_turn = (_check_turn + 1) % _checks.size()
		var e := _checks[_check_turn]
		if is_instance_valid(e.node):
			if e.node is MeshInstance3D and (e.node as MeshInstance3D).mesh != e.mesh.mesh:
				_again(e.node)          # der Knoten zeigt jetzt ein anderes Netz
				continue
			if e.node is Label3D and RayWords.key(e.node, e.level) != e.words:
				_again(e.node)          # anderer Text
				continue
			var now := _looks_of(e, e.mesh.mesh)
			if now.size() == e.looks.size() and now != e.looks:
				for k in now.size():
					now[k] = now[k] if now[k] >= 0 else e.looks[k]
				e.looks = now
				_write_parts(e)


func _follow() -> void:
	for e: Entry in _entries.values():
		if e.mesh.stale and is_instance_valid(e.node):
			_again(e.node)          # neu gebaut, die alte BLAS gilt nicht mehr
			continue
		if not e.lively or not is_instance_valid(e.node):
			continue
		_set_visible(e, e.node.is_visible_in_tree() and e.node.layers != BlobModel.LAYER_HANDS)
		if not e.visible:
			continue
		if e.mesh.own and e.mesh.rebuild(self):
			_moved = true
		var xf := e.node.get_global_transform_interpolated()
		if xf != e.xf:
			e.xf = xf
			_moved = true
			for i in e.rows.size():
				e.rows[i].transform = xf * e.at[i]


## Einen festen Knoten der Welt sofort aufnehmen (Boden).
func add(n: MeshInstance3D) -> void:
	_queue.push_front(n)
