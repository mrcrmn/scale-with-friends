class_name RoadBuilder
extends Node3D
## Baut das Straßennetz (RoadNetwork) als Meshes: Fahrbahn als Band über dem eingeebneten
## Gelände, gestrichelte Mittellinie, bei Landstraßen weiße Randlinien, bei Ortsstraßen
## Bordsteine. An Kreuzungen Straßenschilder und Wegweiser (Ziele aus Signposts); der Text kommt über Label3D und
## tr(), nichts ist ins Bild gebacken. Reine Optik: Gefahren wird auf dem Terrain3D-Boden.

const LIFT := 0.05             ## Fahrbahn über dem Gelände
const LINE_LIFT := 0.065
const SAMPLE := 2.0            ## Abstand der Querschnitte
const DASH := 2.0
const DASH_PERIOD := 4.5
const LINE_WIDTH := 0.16
const EDGE_WIDTH := 0.14
const EDGE_INSET := 0.3
const CURB_WIDTH := 0.25
const CURB_HEIGHT := 0.08
const SIGN_GREEN := Color("5f9f86")
const SIGN_POLE := Color("8c8aa0")
const FINGER := Color("ffe08a")    ## Wegweiser
const FONT_SIZE := 52
const LABEL_PIXEL := 0.004         ## wie Shapes.label
const POLE := 2.3                  ## Masthöhe; Straßenschilder sitzen oben drauf
const BLADE_LOW := POLE + 0.17     ## Schild der abzweigenden Straße
const BLADE_HIGH := POLE + 0.5     ## Schild der Hauptstraße (quer dazu)
const FINGER_Y := 1.85
const FINGER_STEP := 0.4         ## Abstand der Wegweiser übereinander
const FINGER_TARGETS := 2        ## Ziele je Richtung auf einem Wegweiser

var net: RoadNetwork
var layout: ValleyLayout
var posts: Signposts             ## Ziele der Wegweiser (null = nur die Straßenziele "to")


func _init(valley: ValleyLayout, signposts: Signposts = null) -> void:
	posts = signposts
	layout = valley
	net = valley.roads
	name = "Strassen"


func _ready() -> void:
	for ri in net.roads.size():
		_build_road(ri)
	for ji in net.junctions.size():
		var j: Dictionary = net.junctions[ji]
		if j.link:
			_link_sign(j, ji)
		else:
			_junction_signs(j, ji)


# --- Fahrbahn und Markierungen --------------------------------------------------------

## Bereich der Straße, der gebaut wird: Einmündungen beginnen erst am Rand der Hauptstraße.
func _span(ri: int) -> Vector2:
	var r: Dictionary = net.roads[ri]
	var s0 := 0.0
	var s1: float = r.length
	for ji in net.junctions.size():
		var j: Dictionary = net.junctions[ji]
		if j.link or j.host == ri or ri not in j.roads:
			continue
		var host_half: float = net.roads[j.host].half
		var s: float = net.nearest_on(ri, j.pos).s
		if s < 1.0:
			s0 = host_half
		else:
			s1 = r.length - host_half
	return Vector2(s0, s1)


## Abschnitte auf dieser Straße, in denen andere einmünden (keine Linien, keine Bordsteine).
func _gaps(ri: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for ji in net.junctions.size():
		var j: Dictionary = net.junctions[ji]
		if j.link or j.host != ri:
			continue
		var widest := 0.0
		for bi: int in j.roads:
			if bi != ri:
				widest = maxf(widest, net.roads[bi].half)
		var s: float = net.nearest_on(ri, j.pos).s
		out.append(Vector2(s - widest - 1.5, s + widest + 1.5))
	return out


static func _in_gap(s: float, gaps: Array[Vector2]) -> bool:
	for g in gaps:
		if s >= g.x and s <= g.y:
			return true
	return false


func _build_road(ri: int) -> void:
	var r: Dictionary = net.roads[ri]
	var span := _span(ri)
	var gaps := _gaps(ri)
	var half: float = r.half
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curbs := SurfaceTool.new()
	curbs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_lines := false
	var has_curbs := false

	# Fahrbahn
	var samples := _samples(span.x, span.y, SAMPLE)
	for i in samples.size() - 1:
		_strip(road, ri, samples[i], samples[i + 1], -half, half, LIFT)

	# Mittellinie gestrichelt (Einmündungen beginnen erst hinter der Hauptstraße)
	var s := span.x + (2.0 if span.x > 0.0 else 1.0)
	while s + DASH < span.y:
		if not _in_gap(s, gaps) and not _in_gap(s + DASH, gaps):
			_strip(lines, ri, s, s + DASH * 0.5, -LINE_WIDTH * 0.5, LINE_WIDTH * 0.5, LINE_LIFT)
			_strip(lines, ri, s + DASH * 0.5, s + DASH, -LINE_WIDTH * 0.5, LINE_WIDTH * 0.5, LINE_LIFT)
			has_lines = true
		s += DASH_PERIOD

	for i in samples.size() - 1:
		var a := samples[i]
		var b := samples[i + 1]
		if _in_gap(a, gaps) or _in_gap(b, gaps):
			continue
		if r.kind == RoadNetwork.COUNTRY:
			# Durchgezogene Randlinien
			for side: float in [-1.0, 1.0]:
				var o := side * (half - EDGE_INSET)
				_strip(lines, ri, a, b, o - EDGE_WIDTH * 0.5, o + EDGE_WIDTH * 0.5, LINE_LIFT)
			has_lines = true
		else:
			# Bordsteine: flache Wülste am Rand, nur Optik
			for side: float in [-1.0, 1.0]:
				var inner := side * half
				var outer := side * (half + CURB_WIDTH)
				_strip(curbs, ri, a, b, minf(inner, outer), maxf(inner, outer), LIFT + CURB_HEIGHT)
				_wall(curbs, ri, a, b, inner, LIFT, LIFT + CURB_HEIGHT)
			has_curbs = true

	_add_mesh(road, Palette.ROAD, "Fahrbahn_%s" % r.id)
	if has_lines:
		_add_mesh(lines, Palette.ROAD_LINE, "Linien_%s" % r.id)
	if has_curbs:
		_add_mesh(curbs, Palette.CONCRETE, "Bordstein_%s" % r.id)


static func _samples(s0: float, s1: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := s0
	while s < s1:
		out.append(s)
		s += step
	out.append(s1)
	return out


## Punkt quer zur Straße: o > 0 = links (in Fahrtrichtung), Höhe = Fahrbahn + lift.
func _cross(ri: int, s: float, o: float, lift: float) -> Vector3:
	var p := net.point_at(ri, s)
	var d := net.direction_at(ri, s)
	var left := Vector2(d.y, -d.x)
	var q := p + left * o
	return Vector3(q.x, net.height_on(ri, s) + lift, q.y)


## Flaches Band von s0 bis s1 zwischen den Querabständen o0 und o1.
func _strip(st: SurfaceTool, ri: int, s0: float, s1: float, o0: float, o1: float, lift: float) -> void:
	var a0 := _cross(ri, s0, o0, lift)
	var a1 := _cross(ri, s0, o1, lift)
	var b0 := _cross(ri, s1, o0, lift)
	var b1 := _cross(ri, s1, o1, lift)
	_quad(st, a0, a1, b1, b0)


## Senkrechte Kante (Bordstein-Innenseite) bei Querabstand o.
func _wall(st: SurfaceTool, ri: int, s0: float, s1: float, o: float, y0: float, y1: float) -> void:
	_quad(st, _cross(ri, s0, o, y0), _cross(ri, s1, o, y0), _cross(ri, s1, o, y1), _cross(ri, s0, o, y1))


## Viereck als zwei Dreiecke, Vorderseite nach oben bzw. zur Fahrbahn.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < -0.01:
		n = -n
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)


func _add_mesh(st: SurfaceTool, color: Color, label: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = st.commit()
	mi.material_override = _double_sided(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Material ohne Rückseitenkultur: die Bänder sind je nach Fahrtrichtung andersherum gewickelt.
static func _double_sided(color: Color) -> Material:
	var m: Material = Palette.mat(color).duplicate()
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- Schilder -------------------------------------------------------------------------

## Straßenschilder (und Wegweiser) an jeder Ecke, an der eine Straße abzweigt.
func _junction_signs(j: Dictionary, ji: int) -> void:
	var host: int = j.host
	var host_half: float = net.roads[host].half
	var host_dir := net.direction_at(host, net.nearest_on(host, j.pos).s)
	var first_post: Node3D = null
	for bi: int in j.roads:
		if bi == host:
			continue
		var b: Dictionary = net.roads[bi]
		var sb: float = net.nearest_on(bi, j.pos).s
		var out := net.direction_at(bi, sb)
		var from_end := sb > 1.0
		if from_end:
			out = -out
		# Ecke rechts der abzweigenden Straße, kurz hinter dem Rand der Hauptstraße
		var right := Vector2(-out.y, out.x)
		var pos: Vector2 = j.pos + out * (host_half + 1.6) + right * (float(b.half) + 1.6)
		var post := _post(pos)
		_blade(post, BLADE_HIGH, host_dir, tr(net.roads[host].name), SIGN_GREEN)
		_blade(post, BLADE_LOW, out, tr(b.name), SIGN_GREEN)
		if first_post == null:
			first_post = post
		if posts == null and b.to != "":
			_finger(post, FINGER_Y, out, "%s · %.1f km" % [tr(b.to), b.length / 1000.0])
	# Alle Richtungen der Kreuzung an einem Mast, übereinander
	if posts and first_post:
		_fingers(first_post, posts.exits(ji), -1)


## Wegweiser je Ausfahrt (except = diese Straße auslassen, -1 = keine), von oben nach unten.
func _fingers(post: Node3D, exits: Array[Dictionary], except: int) -> void:
	var y := FINGER_Y
	for ex in exits:
		if ex.road == except:
			continue
		for t: Dictionary in (ex.targets as Array).slice(0, FINGER_TARGETS):
			_finger(post, y, ex.dir, "%s · %s" % [tr(t.name), distance_text(t.dist)])
			y -= FINGER_STEP
			if y < 0.5:
				return


## Entfernung auf Schildern: unter 1 km auf 10 m gerundet, darüber in km.
static func distance_text(m: float) -> String:
	if m < 10.0:
		return "%d m" % roundi(m)
	if m < 950.0:
		return "%d m" % (roundi(m / 10.0) * 10)
	return "%.1f km" % (m / 1000.0)


## Wegweiser kurz vor dem Übergang in die nächste Straße (Main Street → Lakeshore Road).
func _link_sign(j: Dictionary, ji: int) -> void:
	var nxt: int = j.roads[1]
	var b: Dictionary = net.roads[nxt]
	if b.to == "" and posts == null:
		return
	var host: int = j.host
	var dir := net.direction_at(host, net.nearest_on(host, j.pos).s)
	var right := Vector2(-dir.y, dir.x)
	var pos: Vector2 = j.pos - dir * 14.0 + right * (float(net.roads[host].half) + 1.6)
	var post := _post(pos)
	if posts:
		# Nur nach vorn: wer hier steht, kommt von der Hauptstraße
		_fingers(post, posts.exits(ji), host)
	else:
		_finger(post, FINGER_Y, dir, "%s · %.1f km" % [tr(b.to), b.length / 1000.0])
	_blade(post, BLADE_LOW, dir, tr(b.name), SIGN_GREEN)


func _post(pos: Vector2) -> Node3D:
	var post := Node3D.new()
	post.name = "Schild"
	post.position = Vector3(pos.x, layout.height(pos.x, pos.y), pos.y)
	add_child(post)
	post.add_child(Shapes.at(Shapes.cylinder(0.055, POLE, SIGN_POLE), Vector3(0, POLE * 0.5, 0)))
	return post


## Straßenschild: Schild längs zur Straße, Text auf beiden Seiten.
func _blade(post: Node3D, y: float, dir: Vector2, text: String, color: Color) -> void:
	var blade := Node3D.new()
	blade.position.y = y
	blade.rotation.y = atan2(-dir.y, dir.x)
	post.add_child(blade)
	blade.add_child(Shapes.box(Vector3(_text_width(text) + 0.3, 0.3, 0.05), color, 0.04))
	_text(blade, text, Vector3.ZERO)


## Wegweiser: Pfeilschild, das in die Richtung der Straße zeigt.
func _finger(post: Node3D, y: float, dir: Vector2, text: String) -> void:
	var arm := Node3D.new()
	arm.position.y = y
	arm.rotation.y = atan2(-dir.y, dir.x)
	post.add_child(arm)
	var w := _text_width(text) + 0.35
	var board := Shapes.box(Vector3(w, 0.34, 0.05), FINGER, 0.04)
	board.position.x = 0.1 + w * 0.5
	arm.add_child(board)
	# Spitze: um 45° gedrehter Klotz am Ende
	var tip := Shapes.box(Vector3(0.24, 0.24, 0.05), FINGER, 0.03)
	tip.position.x = 0.1 + w
	tip.rotation.z = PI * 0.25
	arm.add_child(tip)
	_text(arm, text, Vector3(0.1 + w * 0.5, 0, 0), Palette.INK)


## Breite eines Schildtexts in Metern (Schriftgröße und Pixelgröße wie in _text).
static func _text_width(text: String) -> float:
	var font: Font = ThemeDB.fallback_font
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x * LABEL_PIXEL


func _text(parent: Node3D, text: String, at: Vector3, color := Palette.WHITE) -> void:
	for back in [false, true]:
		var l := Shapes.label(text, FONT_SIZE, color)
		l.double_sided = false
		l.outline_size = 0
		l.position = at + Vector3(0, 0, -0.03 if back else 0.03)
		if back:
			l.rotation.y = PI
		parent.add_child(l)
