class_name FindSpot
extends Node3D
## Eine Fundstelle in der Welt: zeigt den Stand, den FindSync vorgibt, und reicht E dorthin weiter.
## Aussehen und Bedienung füllen die einzelnen Arten aus: Grabstelle (FindSite), Wüsten-Rack (DesertRack),
## Winde am See (HaulSite), Lieferwagen im Wald (LostVan), Tresor (ColdSafe) und Baumstumpf (BeepStump).

const FILE := "finds.glb"
const MORE := "lost_finds.glb"
const SEEN := 170.0            ## m, ab denen niemand mehr hinsieht
const TEXT_SEEN := 34.0
const RISE := 1.7              ## s, bis die Karte oben schwebt …
const FLY := 0.4               ## … und bis sie beim Finder ist

var world: Node
var id: StringName
var stage := 0
var taken := false
## Anteil des Schritts, an dem man gerade arbeitet (nur auf dem eigenen Rechner)
var turning := 0.0

var _card: Node3D              ## Karte auf dem Weg zum Finder
var _card_t := 0.0
var _card_from := Vector3.ZERO
var _card_up := Vector3.UP * 0.62
var _card_to: Blob
var _look := 0.0


func _init(w: Node, site: Dictionary) -> void:
	world = w
	id = site.id
	name = "Fund_%s" % id
	stage = int(site.stage)
	taken = bool(site.taken)


static func make(w: Node, site: Dictionary) -> FindSpot:
	match FindPlan.kind(site.id):
		FindPlan.Kind.RACK:
			return DesertRack.new(w, site)
		FindPlan.Kind.HAUL:
			return HaulSite.new(w, site)
		FindPlan.Kind.VAN:
			return LostVan.new(w, site)
		FindPlan.Kind.SAFE:
			return ColdSafe.new(w, site)
		FindPlan.Kind.BEEP:
			return BeepStump.new(w, site)
	return FindSite.new(w, site)


func share() -> float:
	return clampf(float(stage) / FindLog.steps(id), 0.0, 1.0)


func done() -> bool:
	return stage >= FindLog.steps(id)


func interact(blob: Node) -> void:
	if done() and not taken and blob is Blob and (blob as Blob).local:
		world.finds.request_open(id)


## Dauer eines Schritts beim Halten der Taste (s, mit dem einfachsten Werkzeug); 0 = hier hält man nichts.
func work_time() -> float:
	return 0.0


## Geht es gerade weiter? Am Tresor nur, wenn jemand eine neue Zahl kennt.
func can_work() -> bool:
	return true


## Jemand fängt den nächsten Schritt an: Geräusch und Späne, bei allen.
func start_work() -> void:
	pass


## Neuer Stand vom Host. from: Wer hat gearbeitet (null beim Laden)?
func show_stage(_n: int, _from: Blob = null) -> void:
	pass


## Der Fund ist weg. finder null: schon vor dem eigenen Beitritt.
func show_taken(_finder: Blob) -> void:
	pass


## Läuft nur, solange jemand in der Nähe ist.
func _live(_dt: float) -> void:
	pass


func _process(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.4
		var cam := get_viewport().get_camera_3d()
		visible = cam == null or cam.global_position.distance_to(global_position) < SEEN
	if _card:
		_fly(dt)
	if visible:
		_live(dt)


## Karte steigt auf, dreht sich einmal und fliegt dem Finder in die Tasche.
func launch(card: Node3D, up: Vector3, to: Blob) -> void:
	_card = card
	_card_t = 0.0
	_card_from = card.position
	_card_up = up
	_card_to = to


func _fly(dt: float) -> void:
	_card_t += dt
	var rise := smoothstep(0.2, RISE * 0.6, _card_t)
	var home := smoothstep(RISE, RISE + FLY, _card_t)
	var at := _card_from + _card_up * rise
	if home > 0.0 and is_instance_valid(_card_to) and _card_to.is_inside_tree():
		at = at.lerp(to_local(_card_to.global_position + Vector3.UP * 0.9), home)
	_card.position = at
	_card.basis = Basis.from_euler(Vector3(0.9 * rise, _card_t * 2.8 * rise, 0.0)).scaled(Vector3.ONE * lerpf(lerpf(1.0, 1.35, rise), 0.25, home))
	if _card_t > RISE + FLY:
		_card.queue_free()
		_card = null


## Was der Finder bekommt, zum Zeigen: nebeneinander, wenn es mehreres ist.
func _loot_visual() -> Node3D:
	var all := FindPlan.loot(id)
	if all.size() == 1:
		return ItemVisual.build(ItemDB.get_item(all[0]))
	var root := Node3D.new()
	for i in all.size():
		var data := ItemDB.get_item(all[i])
		var v := ItemVisual.build(data)
		root.add_child(v)
		v.position.x = (i - (all.size() - 1) * 0.5) * (data.size.x + 0.03)
	return root


# --- Bausteine ------------------------------------------------------------------------------------

func _take(model: StringName, file := FILE) -> Node3D:
	var m := ModelShelf.take(file, model)
	add_child(m)
	for part in ModelLib.meshes(m):
		part.visibility_range_end = SEEN
	return m


static func _point(model: Node3D, key: String) -> Vector3:
	var p: Array = (model.get_meta("extras", {}) as Dictionary).get(key, [0.0, 0.0, 0.0])
	return Vector3(p[0], p[1], p[2])


static func _box(body: CollisionObject3D, size: Vector3, xf: Transform3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.transform = xf
	body.add_child(c)
	return c


static func _body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = SolidBuilder.LAYER
	body.collision_mask = 0
	return body


## Punkt neben der Mitte in eigenen Koordinaten, auf dem Gelände.
func _ground(at: Vector2) -> Vector3:
	if not is_inside_tree():
		return Vector3(at.x, 0.0, at.y)
	var p := to_global(Vector3(at.x, 0.0, at.y))
	p.y = world.valley.height(p.x, p.z)
	return to_local(p)


## Schrift auf eine im Modell eingetragene Fläche („texts“: x, y, z, Breite, Höhe[, Neigung]).
static func print_on(model: Node3D, key: String, text: String, color: Color, normal := Vector3.FORWARD, up := Vector3.UP, slant := Basis()) -> Label3D:
	var place: Array = ((model.get_meta("extras", {}) as Dictionary).get("texts", {}) as Dictionary).get(key, [])
	if place.is_empty():
		return null
	var l := Shapes.label(text, 64, color)
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = TEXT_SEEN
	l.font = UiKit.font(&"title")
	l.transform = Transform3D(slant * Basis(up.cross(normal), up, normal), Vector3(place[0], place[1], place[2]) + slant * normal * 0.002)
	if place.size() > 5:
		l.rotate_object_local(Vector3.BACK, -float(place[5]))
	SlotMachineVisual.fit(l, place[3], place[4])
	model.add_child(l)
	return l


## Zu lange Zeilen umbrechen, damit die Schrift auf einem Zettel groß bleibt.
static func wrapped(text: String, chars := 17) -> String:
	var out := PackedStringArray()
	for line in text.split("\n"):
		var row := ""
		for word in line.split(" ", false):
			if row != "" and row.length() + word.length() + 1 > chars:
				out.append(row)
				row = word
			else:
				row = word if row == "" else row + " " + word
		out.append(row)
	return "\n".join(out)
