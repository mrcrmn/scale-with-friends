class_name Neighbors
extends Node3D
## Sichtbare Reaktion der Nachbarschaft auf den Fußabdruck der Garage (nur Deko):
## Stufe 1 ein Zettel neben dem Tor, Stufe 2 Schilder im Vorgarten von Nr. 42,
## Stufe 3 eine kleine Protestgruppe mit Transparent am Rand der Einfahrt.
## Zettel, Schilder und Transparent sind Teile aus street.glb, die Texte Label3D mit tr().
## Haben die Spieler ein Viertel in den Stromausfall getrieben (Footprint.anger), stehen andere Sprüche drauf.
## Liest die Stufe aus Game.sim; Gäste spiegeln den Stand, also sehen alle dasselbe.

const SITE := &"garage"
const POLL_S := 1.0
## Farben der Anwohner (gedeckter als die Spieler-Blobs, damit man sie nicht verwechselt)
const RESIDENT_COLORS: Array[Color] = [Color("e9c46a"), Color("a7c4a0"), Color("d4a5c9")]

var stage := -1
var _poll := 0.0
var _t := 0.0
var _note: Node3D
var _signs: Node3D
var _crowd: Node3D
var _residents: Array[Node3D] = []
var _spots: Array[TalkSpot] = []
var _models: Array[BlobModel] = []
var _mood := BlobMood.new()
var _outage := false
var _texts: Array[Array] = []       ## [Label3D, Spruch zum Brummen, Spruch zum Stromausfall]


func _ready() -> void:
	name = "Neighbors"
	_note = _build_note()
	_signs = _build_signs()
	_crowd = _build_crowd()
	for n: Node3D in [_note, _signs, _crowd]:
		n.visible = false
		add_child(n)
	_apply(_read_stage(), false)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_S
		var s := _read_stage()
		_reword()
		if s != stage:
			_apply(s, true)
	if _crowd.visible:
		_t += delta
		_mood.step(delta, BlobMood.Mood.ANGRY)
		for m in _models:
			m.set_face(_mood)
		for i in _residents.size():
			var r := _residents[i]
			# Hüpfen und Schild schwenken, jeder ein wenig versetzt
			r.position.y = absf(sin(_t * 3.2 + i * 1.7)) * 0.12
			var rest := _spots[i].global_rotation.y
			r.rotation.y = lerp_angle(r.rotation.y, angle_difference(rest, _spots[i].facing(rest)), minf(delta * 6.0, 1.0))
			var sign_root: Node3D = r.get_node("Sign")
			sign_root.rotation.z = sin(_t * 2.1 + i) * 0.18
			_grab(_models[i], sign_root)


func _read_stage() -> int:
	if Game.sim == null:
		return 0
	var s := Game.sim.sites.get_site(SITE)
	if s.is_empty() or not s.has("footprint"):
		return 0
	return (s.footprint as Footprint).stage


## Sprüche nach dem Anlass: das Brummen oder der Stromausfall
func _reword() -> void:
	var s := Game.sim.sites.get_site(SITE) if Game.sim else {}
	var on := s.has("footprint") and (s.footprint as Footprint).anger > 0.1
	if on == _outage:
		return
	_outage = on
	for t in _texts:
		(t[0] as Label3D).text = t[2] if on else t[1]


func _apply(s: int, animate: bool) -> void:
	stage = s
	_show(_note, s >= 1, animate)
	_show(_signs, s >= 2, animate)
	_show(_crowd, s >= 3, animate)


func _show(n: Node3D, on: bool, animate: bool) -> void:
	if n.visible == on:
		return
	n.visible = on
	if on and animate:
		n.scale = Vector3.ONE * 0.2
		create_tween().tween_property(n, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Zettel mit Klebeband rechts neben dem Garagentor
func _build_note() -> Node3D:
	var root := Node3D.new()
	root.name = "Note"
	root.position = Vector3(2.75, 1.55, Garage.INNER.z * 0.5 + Garage.WALL + 0.012)
	root.rotation.z = -0.06
	root.add_child(Instances.single(&"note"))
	_write(root, tr("Dear neighbor,\nthe humming\nkeeps us up.\nPlease!"), 15, Palette.INK, Vector3(-0.02, -0.01, 0.008), false,
		tr("Dear neighbor,\nmay we have\nour power\nback? Please!"))
	return root


## Schilder auf Pflöcken im Vorgarten des Nachbarhauses, zur Straße und zur Garage gedreht
func _build_signs() -> Node3D:
	var root := Node3D.new()
	root.name = "Signs"
	var front := -0.6 + 5.0   # Vorderseite des Wohnhauses
	var spots := [
		[Vector3(-10.6, 0, front + 2.4), 0.35, tr("My kid dreams\nin 50 Hz"), Color("ffe1dc"), tr("Dinner was\ncold. Again.")],
		[Vector3(-6.4, 0, front + 3.4), 0.7, tr("Fans off\nafter 10!"), Color("fff0bf"), tr("Honk if you\nhave light")],
		[Vector3(-8.6, 0, front + 6.2), 0.5, tr("We were here\nfirst"), Color("dcf5e9"), tr("My freezer\nremembers")],
	]
	for spot: Array in spots:
		var sign_root := Node3D.new()
		sign_root.position = spot[0]
		sign_root.rotation.y = spot[1]
		sign_root.add_child(Instances.single(&"yard_sign", spot[3]))
		_write(sign_root, spot[2], 32, Palette.INK, Vector3(0, 1.3, 0.027), false, spot[4])
		root.add_child(sign_root)
	return root


## outage: Spruch nach einem Stromausfall
func _write(parent: Node3D, text: String, size: int, color: Color, at: Vector3, back := false, outage := "") -> void:
	var l := Shapes.label(text, size, color)
	l.outline_size = 0
	l.double_sided = false
	l.position = at
	l.rotation.y = PI if back else 0.0
	parent.add_child(l)
	if outage != "":
		_texts.append([l, text, outage])


## Drei Anwohner mit Protestschildern am Rand der Einfahrt, mit Blick aufs Tor
func _build_crowd() -> Node3D:
	var root := Node3D.new()
	root.name = "Crowd"
	var texts := [tr("NO HUM\nZONE"), tr("SLEEP IS\nA RIGHT"), tr("UNPLUG\nTHE CLOUD")]
	var dark := [tr("LIGHTS\nPLEASE"), tr("I COOK BY\nCANDLE"), tr("UNPLUG\nTHE CLOUD")]
	var spots := [Vector3(-3.4, 0, 9.0), Vector3(-4.4, 0, 10.6), Vector3(-3.3, 0, 12.2)]
	var door := Vector3(0, 0, Garage.INNER.z * 0.5 + Garage.WALL)
	for i in spots.size():
		var holder := Node3D.new()   # bleibt stehen und schaut zum Tor; das Kind hüpft
		holder.position = spots[i]
		root.add_child(holder)
		holder.basis = Basis.looking_at(door - spots[i], Vector3.UP, true)
		var r := _resident(RESIDENT_COLORS[i % RESIDENT_COLORS.size()], texts[i], dark[i])
		holder.add_child(r)
		var spot := TalkSpot.new(&"protest", "protest/%d" % i, i)
		spot.rotation.y = PI         # vorn ist dort −Z, die Gruppe schaut nach +Z
		holder.add_child(spot)
		_spots.append(spot)
		_residents.append(r)
	# Transparent hinter der Gruppe, von Einfahrt und Straße aus zu lesen
	var banner := Node3D.new()
	banner.position = Vector3(-5.9, 0, 10.9)
	banner.rotation.y = PI * 0.5 + 0.12
	banner.add_child(Instances.single(&"banner", Color("ffd3ca")))
	for back in [false, true]:
		_write(banner, tr("QUIET NIGHTS\nFOR MAIN STREET"), 52, Color("d1495b"), Vector3(0, 1.28, -0.055 if back else 0.055), back,
			tr("POWER TO\nTHE PEOPLE"))
	root.add_child(banner)
	# Thermoskanne auf dem Rasen: sie bleiben länger
	var flask := Instances.single(&"thermos", Color("8ec5e8"))
	flask.position = Vector3(-4.0, 0, 11.6)
	flask.rotation.y = 0.6
	root.add_child(flask)
	return root


## Anwohner mit grimmigem Blick, der ein Schild am Stiel hochhält (Blickrichtung +Z)
func _resident(color: Color, text: String, outage: String) -> Node3D:
	var r := Node3D.new()
	var m := BlobModel.new(color)
	m.rotation.y = PI   # Blobs schauen nach -Z
	m.arms[1].rotation.z = 0.25   # der freie Arm hängt
	r.add_child(m)
	_models.append(m)
	var sign_root := Node3D.new()
	sign_root.name = "Sign"
	sign_root.position = Vector3(0.62, 0.3, 0.16)
	sign_root.add_child(Instances.single(&"protest_sign"))
	# Beschriftung vorn und hinten, damit man sie auch von der Straße aus liest
	for back in [false, true]:
		_write(sign_root, text, 22, Color("d1495b"), Vector3(0, 1.3, 0.008 if back else 0.052), back, outage)
	r.add_child(sign_root)
	_grab(m, sign_root)
	return r


## Die linke Hand umfasst den Stiel des Schilds und geht beim Schwenken mit.
func _grab(m: BlobModel, sign_root: Node3D) -> void:
	var grip := Grips.of_model("street.glb", &"protest_sign")
	var arm := m.arms[0]
	var stick := (m.transform * arm.transform).affine_inverse() * sign_root.transform
	arm.reach(stick * HandShape.mirrored(grip.item).affine_inverse(), Vector3(-0.8, -0.5, -0.4))
	arm.pose_fingers(grip.fingers)
