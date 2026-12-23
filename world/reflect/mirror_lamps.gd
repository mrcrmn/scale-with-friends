class_name MirrorLamps
extends Node3D
## Lampen mit Schatten, so wie die Spiegelkamera (PlanarView) sie sieht. Jede Kamera hat einen eigenen Vorrat
## an Lampenschatten. Bewegt sich ein Blob, malt der Spiegel sie also jedes Bild noch einmal, mit allem, was
## im Umkreis der Lampen steht: in der Garage 2500 Zeichenaufrufe, mehr als alles andere zusammen. Deshalb
## - bekommen die Lampen im Raum des Spiegels wie die Sonne (MirrorSun) einen Zwilling, für den nur Blobs und
##   größere Dinge Schatten werfen,
## - und Lampen weit weg vom Glas leuchten im Spiegel gar nicht, von ihnen käme nichts Sichtbares an.

const CASTER := 1 << 25          ## Ebene hinter denen der Kameras: wirft im Spiegel Lampenschatten
const EVERY := 500               ## ms zwischen zwei Suchen
const SEEN := 8.0                ## so weit vom Glas zählt eine Lampe noch
const FAR := 40.0                ## weiter hinten wird gar nicht nach Lampen gesucht
const ALL := 0xffffffff
const COPY: Array[StringName] = [&"light_color", &"light_energy", &"light_cull_mask", &"shadow_enabled", &"shadow_opacity"]
static var LARGE := 0.6                ## ab dieser Länge wirft ein Ding im Spiegel Schatten (m) …
const SHELL := 5.0               ## … und bis zu dieser: Wände und Decke halten im Raum selbst nichts ab

var _twins := {}                 ## Light3D → Zwilling, null: im Spiegel aus
var _layers := {}                ## Light3D → Ebenen vor dem Tausch
var _known := {}                 ## Instanz-IDs, die schon geprüft sind
var _look_at := 0


func _init() -> void:
	name = "Spiegellampen"


func _exit_tree() -> void:
	rest()


## Jedes Bild, solange der Spiegel läuft. room: sein Raum, null im Freien. view: Kamera des Spiegels
func follow(plane: Transform3D, room: MirrorRoom, view: Camera3D) -> void:
	var now := Time.get_ticks_msec()
	if now >= _look_at:
		_look_at = now + EVERY
		_search(plane, room, view)
	for real: Variant in _twins.keys():
		if not is_instance_valid(real) or not (real as Light3D).is_inside_tree():
			_release(real)
		elif _twins[real]:
			_match(real, _twins[real])


func rest() -> void:
	_look_at = 0
	_known.clear()
	for real: Variant in _twins.keys():
		_release(real)


## Lampen, die der Spiegel gerade nicht im Original sieht.
func count() -> int:
	return _twins.size()


func _search(plane: Transform3D, room: MirrorRoom, view: Camera3D) -> void:
	var found := {}
	var scenario := get_world_3d().scenario
	var cone := view.get_frustum()                  # nah, fern, vier Seiten
	cone[1] = Plane(plane.basis.z, plane.origin + plane.basis.z * minf(view.far, FAR))
	for id in RenderingServer.instances_cull_convex(cone, scenario):
		var l := instance_from_id(id) as Light3D
		if l and not l is DirectionalLight3D and l.shadow_enabled and l.layers != MirrorSun.LAYER:
			var near := l.global_position.distance_to(plane.origin) < SEEN
			if room or not near:
				found[l] = near
	for real: Variant in _twins.keys():
		if not found.has(real) or (_twins[real] != null) != found[real]:
			_release(real)
	for real: Light3D in found:
		if not _twins.has(real):
			_twins[real] = twin(real) if found[real] else null
			_layers[real] = 1 if real.layers == MirrorSun.LAYER_REAL else real.layers
			real.layers = MirrorSun.LAYER_REAL
			if _twins[real]:
				add_child(_twins[real])
	if room:
		_mark(room.box.grow(0.3), scenario)


## Zweites Licht mit allen Werten des ersten auf der Ebene des Spiegels.
static func twin(real: Light3D) -> Light3D:
	var l: Light3D = SpotLight3D.new() if real is SpotLight3D else OmniLight3D.new()
	for p in ClassDB.class_get_property_list(real.get_class()):
		for start: String in ["light_", "shadow_", "omni_", "spot_", "distance_fade_"]:
			if String(p.name).begins_with(start):
				l.set(p.name, real.get(p.name))
	# Wer schon auswählt, was Schatten wirft (Zimmer in Nr. 42), behält das
	l.shadow_caster_mask = CASTER if real.shadow_caster_mask == ALL else (real.shadow_caster_mask | CASTER)
	l.layers = MirrorSun.LAYER
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return l


static func _match(real: Light3D, l: Light3D) -> void:
	var on := real.is_visible_in_tree() and real.layers != 0
	if l.visible != on:
		l.visible = on
	if not on:
		return
	var at := real.get_global_transform_interpolated()
	if l.global_transform != at:
		l.global_transform = at
	for key in COPY:
		var v: Variant = real.get(key)
		if l.get(key) != v:
			l.set(key, v)


func _release(real: Variant) -> void:
	if _twins[real]:
		(_twins[real] as Light3D).queue_free()
	if is_instance_valid(real) and (real as Light3D).layers == MirrorSun.LAYER_REAL:
		(real as Light3D).layers = _layers[real]
	_twins.erase(real)
	_layers.erase(real)


## Ist das hier groß genug, dass sein Lampenschatten im Spiegel auffällt?
static func casts(side: float) -> bool:
	return side >= LARGE and side <= SHELL


## Blobs samt allem, was sie tragen, und größere Dinge im Raum werfen auch im Spiegel Schatten. Gesetzt wird
## nur die Maske auf dem RenderingServer: Die Ebenen der Knoten gehören anderen.
func _mark(box: AABB, scenario: RID) -> void:
	for blob in get_tree().get_nodes_in_group(&"blobs"):
		if blob is Node3D and box.has_point((blob as Node3D).global_position):
			for g: GeometryInstance3D in blob.find_children("*", "GeometryInstance3D", true, false):
				_known[g.get_instance_id()] = true
				_tag(g)
	for id in RenderingServer.instances_cull_aabb(box, scenario):
		if _known.has(id):
			continue
		_known[id] = true
		var g := instance_from_id(id) as GeometryInstance3D
		if g:
			var at := g.global_transform * g.get_aabb()
			if casts(at.get_longest_axis_size()) and box.has_point(at.get_center()):
				_tag(g)


static func _tag(g: GeometryInstance3D) -> void:
	if g.layers != BlobModel.LAYER_HANDS and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		RenderingServer.instance_set_layer_mask(g.get_instance(), g.layers | CASTER)
