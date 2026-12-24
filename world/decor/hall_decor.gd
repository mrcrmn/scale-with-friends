class_name HallDecor
extends DecorSet
## Einrichtung der Gewerbehalle. Zeigt den Fortschritt: erst Kram des Vormieters, nach dem Mieten die
## ersten Schreibtische, mit Team und Firmenkunden Küche und Besprechung, nach der Series A der Rest.
## Was wo steht, steht in HallPlan. Der Stand kommt nur lesend aus Game.sim, den der Gast spiegelt;
## übertragen wird nichts. Neue Möbel kommen erst, wenn niemand in der Halle ist.

const POLL_S := 1.0
const STATS_S := 2.0
const JOIN_S := 15.0             ## so lange nach dem Beitritt stellt ein Gast sofort um
const PROP_R := 0.3              ## so weit ragt eine Kiste um ihre Mitte
## Wer hier drin steht (lokal), soll keine Möbel in den Bauch bekommen
const BOARD_SPOT := AABB(Vector3(-1.1, -1.5, -0.6), Vector3(2.2, 2.2, 1.2))   ## Platz des fahrbaren Whiteboards
const ROOM := AABB(Vector3(-8.4, -1.0, -6.4), Vector3(16.8, 6.0, 13.2))

var stage := -1
var _plan: Array[Dictionary] = []
var _placed := {}                ## Nummer im Plan → schon gebaut
var _groups: Array[Dictionary] = []   ## {"node": HallGroup, "from", "until", "items"}, entstehen bei Bedarf
var _waiting := false            ## etwas konnte noch nicht aufgestellt werden
var _join_left := JOIN_S         ## Rest der Beitrittszeit, siehe JOIN_S
var _poll := 0.0
var _stats_in := 0.0
var _stats: Label3D              ## Zahlen auf dem Schirm mit den Balken
var _stats_names: Label3D
var _glows: Array[OmniLight3D] = []
var _logo: Node3D
var _logo_sig := 0


func _ready() -> void:
	name = "Einrichtung"
	_plan = HallPlan.items()
	# Erst wenn die Welt steht: ein geladener Spielstand legt seine Kisten nach der Deko ab
	_start.call_deferred()


func _start() -> void:
	if stage < 0:
		_apply(HallPlan.stage_of(Game.sim))


func _process(delta: float) -> void:
	_join_left = maxf(0.0, _join_left - delta)
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_S
		var s := HallPlan.stage_of(Game.sim)
		if stage < 0 or ((s != stage or _waiting) and (_joining() or not _someone_inside())):
			_apply(s)
	_stats_in -= delta
	if _stats_in <= 0.0:
		_stats_in = STATS_S
		if stage >= HallPlan.Stage.TEAM:
			_refresh_stats()
		if stage >= HallPlan.Stage.SERIES_A:
			_refresh_logo()


## Auf einen Schub umstellen. Möbel, an deren Platz gerade eine Kiste liegt, warten samt allem, was auf
## ihnen steht; der nächste Blick in die leere Halle holt sie nach.
func _apply(s: int) -> void:
	stage = s
	var taken := _taken_spots(s)
	for g: Dictionary in _groups.duplicate():
		if s < g.from or s > g.until or (g.node as Node3D).visible:
			continue
		if g.items.any(func(i: int) -> bool: return _in_the_way(_plan[i], taken)):
			g.node.queue_free()   # kommt gleich ohne die verstellten Teile neu
			_groups.erase(g)
			for i: int in g.items:
				_placed.erase(i)
	_waiting = false
	var bundles := {}
	for i in _plan.size():
		var e := _plan[i]
		if _placed.has(i) or s < e.from or s > e.until:
			continue
		if _in_the_way(e, taken):
			_waiting = true
			continue
		var key := Vector2i(e.from, e.until)
		if not bundles.has(key):
			bundles[key] = []
		bundles[key].append(i)
		_placed[i] = true
	for key: Vector2i in bundles:
		var g := HallGroup.new()
		add_child(g)
		var entries: Array[Dictionary] = []
		for i: int in bundles[key]:
			entries.append(_plan[i])
		g.fill(entries)
		_groups.append({"node": g, "from": key.x, "until": key.y, "items": bundles[key]})
	for g: Dictionary in _groups:
		g.node.visible = s >= g.from and s <= g.until
		# Abgeschaltete Körper verlassen die Physik, sonst stieße man an unsichtbare Möbel
		g.node.process_mode = Node.PROCESS_MODE_INHERIT if g.node.visible else Node.PROCESS_MODE_DISABLED
	_show_board(s)
	_show_laptop(s)
	_set_glows(s)
	if _stats:
		_stats.visible = s >= HallPlan.Stage.TEAM
		_stats_names.visible = _stats.visible
	if _logo:
		_logo.visible = s >= HallPlan.Stage.SERIES_A
	_stats_in = 0.0


## Das Whiteboard ist ein eigener Knoten (BoardSync), weil man darauf malen kann.
func _show_board(s: int) -> void:
	for b: Whiteboard in get_tree().get_nodes_in_group("whiteboards"):
		if not b.rolling:
			continue
		var on := s >= HallPlan.Stage.MOVED_IN
		if on and not b.visible and get_tree().get_nodes_in_group("props").any(func(p: Node3D) -> bool:
				return BOARD_SPOT.has_point(b.to_local(p.global_position))):
			_waiting = true
			continue
		b.set_shown(on)


## Der Laptop ist ein eigener Knoten (Hall.laptop), weil GaragOS darauf läuft. Er steht da, sobald sein Tisch steht.
func _show_laptop(s: int) -> void:
	var laptop := Laptop.at_site(get_tree(), Hall.SITE)
	if laptop:
		laptop.set_shown(range(_plan.size()).any(func(i: int) -> bool:
			return _placed.has(i) and _plan[i].get("laptop", false) and s >= _plan[i].from and s <= _plan[i].until))


## Kollisionsboxen (als [Lage, Maße]) der Möbel dieses Schubs, in denen gerade eine Kiste liegt.
func _taken_spots(s: int) -> Array:
	var props: Array[Vector3] = []
	for p: Node in get_tree().get_nodes_in_group("props"):
		if p is Node3D and ROOM.has_point(to_local((p as Node3D).global_position)):
			props.append(to_local((p as Node3D).global_position))
	var out := []
	if props.is_empty():
		return out
	for e: Dictionary in _plan:
		if e.solid == Vector3.ZERO or s < e.from or s > e.until:
			continue
		var spot: AABB = AABB(e.solid_at - Vector3(e.solid.x, 0, e.solid.z) * 0.5, e.solid).grow(PROP_R)
		var back: Transform3D = e.xf.affine_inverse()
		if props.any(func(p: Vector3) -> bool: return spot.has_point(back * p)):
			out.append([back, spot])
	return out


## Steht der Eintrag selbst an einem verstellten Platz oder auf einem Möbel, das dort wartet?
static func _in_the_way(e: Dictionary, taken: Array) -> bool:
	for t: Array in taken:
		var p: Vector3 = t[0] * e.xf.origin
		var spot: AABB = t[1]
		if spot.grow(-PROP_R + 0.06).has_point(Vector3(p.x, spot.get_center().y, p.z)):
			return true
	return false


func _set_glows(s: int) -> void:
	for i in HallPlan.GLOWS.size():
		var g: Array = HallPlan.GLOWS[i]
		if s >= g[1] and i >= _glows.size():
			var l := OmniLight3D.new()
			l.position = g[0]
			l.omni_range = g[2]
			l.light_color = Color("ffd9a0")
			l.light_energy = 0.55
			l.light_specular = 0.2
			l.distance_fade_enabled = true
			l.distance_fade_begin = 25.0
			l.distance_fade_length = 8.0
			add_child(l)
			_glows.append(l)
		if i < _glows.size():
			_glows[i].visible = s >= g[1]


## Ein Gast kennt den Stand der Firma erst kurz nach dem Beitritt. Bis dahin zählt nicht, wer in der
## Halle steht: Beim Host sind die Möbel ja längst da.
func _joining() -> bool:
	return Game.mirror and _join_left > 0.0


func _someone_inside() -> bool:
	for group: StringName in [&"blobs", &"vehicles"]:
		for n: Node in get_tree().get_nodes_in_group(group):
			if n is Node3D and ROOM.has_point(to_local((n as Node3D).global_position)):
				return true
	return false


## Echte Zahlen der Firma auf der Monitorwand.
func _refresh_stats() -> void:
	if _stats == null:
		var at := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(7.94 - 0.0735, 1.595, -1.58))
		_stats_names = HallGroup.label("", 0.055, Color("aab4cc"))
		_stats = HallGroup.label("", 0.092, Color("f2f4f8"))
		for l: Label3D in [_stats_names, _stats]:
			l.transform = at
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			add_child(l)
		_stats_names.position.y += 0.058
		_stats.position.y -= 0.022
	var m := Game.sim.market
	var c := Game.sim.clients
	_stats_names.text = "%s        %s" % [tr("USERS"), tr("MRR")]
	_stats.text = "%s   %s" % [Fmt.compact(m.users), Fmt.money_short(m.mrr() + c.mrr())]


## Firmenname und Logo auf den Holzlamellen über den Racks; neu, sobald sich der Auftritt ändert.
func _refresh_logo() -> void:
	var b := Game.sim.brand
	var sig := hash([b.company, b.primary, b.secondary])
	if _logo != null and sig == _logo_sig:
		return
	_logo_sig = sig
	if _logo:
		_logo.queue_free()
	_logo = Node3D.new()
	_logo.position = Vector3(0, 3.68, -5.84)
	add_child(_logo)
	const EM := 0.62
	const ROOM_W := 4.5
	var wide := minf(ROOM_W, b.company.length() * EM * 0.56)
	var title := HallGroup.label(b.company, minf(EM, ROOM_W / maxf(1.0, b.company.length() * 0.56)), HallTexts.PAPER)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.visibility_range_end = 60.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector3(-(wide + 1.0) * 0.5 + 1.0, 0.0, 0.03)
	_logo.add_child(title)
	var mark := BrandSign.logo(b, 0.8)
	mark.position = Vector3(-(wide + 1.0) * 0.5 + 0.4, 0.0, 0.03)
	_logo.add_child(mark)
