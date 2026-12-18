class_name Neighbors
extends Node3D
## Sichtbare Reaktion der Nachbarschaft auf den Fußabdruck der Garage (nur Deko):
## Stufe 1 ein Zettel neben dem Tor, Stufe 2 Schilder im Vorgarten von Nr. 42,
## Stufe 3 eine kleine Protestgruppe am Rand der Einfahrt.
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
		if s != stage:
			_apply(s, true)
	if _crowd.visible:
		_t += delta
		for i in _residents.size():
			var r := _residents[i]
			# Hüpfen und Schild schwenken, jeder ein wenig versetzt
			r.position.y = absf(sin(_t * 3.2 + i * 1.7)) * 0.12
			(r.get_node("Sign") as Node3D).rotation.z = sin(_t * 2.1 + i) * 0.18


func _read_stage() -> int:
	if Game.sim == null:
		return 0
	var s := Game.sim.sites.get_site(SITE)
	if s.is_empty() or not s.has("footprint"):
		return 0
	return (s.footprint as Footprint).stage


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
	root.position = Vector3(2.75, 1.55, Garage.INNER.z * 0.5 + Garage.WALL + 0.02)
	root.rotation.z = -0.06
	root.add_child(Shapes.box(Vector3(0.62, 0.5, 0.012), Palette.WHITE, 0.004))
	for x: float in [-0.24, 0.24]:
		root.add_child(Shapes.at(Shapes.box(Vector3(0.16, 0.05, 0.016), Palette.TAPE, 0.004), Vector3(x, 0.24, 0.002), Vector3(0, 0, x * 1.4)))
	var l := Shapes.label(tr("Dear neighbor,\nthe humming\nkeeps us up.\nPlease!"), 15, Palette.INK)
	l.outline_size = 0
	l.position = Vector3(0, -0.01, 0.012)
	root.add_child(l)
	return root


## Schilder auf Pfosten im Vorgarten des Nachbarhauses, zur Straße und zur Garage gedreht
func _build_signs() -> Node3D:
	var root := Node3D.new()
	root.name = "Signs"
	var front := -0.6 + 5.0   # Vorderseite des Wohnhauses
	var spots := [
		[Vector3(-10.6, 0, front + 2.4), 0.35, tr("My kid dreams\nin 50 Hz"), Color("ffe1dc")],
		[Vector3(-6.4, 0, front + 3.4), 0.7, tr("Fans off\nafter 10!"), Color("fff0bf")],
		[Vector3(-8.6, 0, front + 6.2), 0.5, tr("We were here\nfirst"), Color("dcf5e9")],
	]
	for spot: Array in spots:
		var sign_root := Node3D.new()
		sign_root.position = spot[0]
		sign_root.rotation.y = spot[1]
		sign_root.add_child(Shapes.at(Shapes.cylinder(0.05, 1.5, Palette.WOOD), Vector3(0, 0.75, -0.04)))
		sign_root.add_child(Shapes.at(Shapes.box(Vector3(1.35, 0.78, 0.05), spot[3], 0.03), Vector3(0, 1.3, 0)))
		var l := Shapes.label(spot[2], 32, Palette.INK)
		l.outline_size = 0
		l.position = Vector3(0, 1.3, 0.03)
		sign_root.add_child(l)
		root.add_child(sign_root)
	return root


## Drei Anwohner mit Protestschildern am Rand der Einfahrt, mit Blick aufs Tor
func _build_crowd() -> Node3D:
	var root := Node3D.new()
	root.name = "Crowd"
	var texts := [tr("NO HUM\nZONE"), tr("SLEEP IS\nA RIGHT"), tr("UNPLUG\nTHE CLOUD")]
	var spots := [Vector3(-3.4, 0, 9.0), Vector3(-4.4, 0, 10.6), Vector3(-3.3, 0, 12.2)]
	var door := Vector3(0, 0, Garage.INNER.z * 0.5 + Garage.WALL)
	for i in spots.size():
		var holder := Node3D.new()   # bleibt stehen und schaut zum Tor; das Kind hüpft
		holder.position = spots[i]
		root.add_child(holder)
		holder.basis = Basis.looking_at(door - spots[i], Vector3.UP, true)
		var r := _resident(RESIDENT_COLORS[i % RESIDENT_COLORS.size()], texts[i])
		holder.add_child(r)
		_residents.append(r)
	# Thermoskanne auf dem Rasen: sie bleiben länger
	root.add_child(Shapes.at(Shapes.cylinder(0.08, 0.3, Color("8ec5e8")), Vector3(-4.0, 0.15, 11.6)))
	return root


## Einfacher Anwohner-Blob: Körper, Augen, Schild am Stiel (Blickrichtung +Z)
func _resident(color: Color, text: String) -> Node3D:
	var r := Node3D.new()
	var body := Shapes.sphere(0.42, color)
	body.scale = Vector3(1.0, 1.15, 0.95)
	body.position.y = 0.48
	r.add_child(body)
	for x: float in [-0.13, 0.13]:
		r.add_child(Shapes.at(Shapes.sphere(0.06, Palette.INK), Vector3(x, 0.62, 0.38)))
	# grimmige Augenbrauen
	for x: float in [-0.13, 0.13]:
		r.add_child(Shapes.at(Shapes.box(Vector3(0.13, 0.03, 0.03), Palette.INK, 0.01), Vector3(x, 0.72, 0.39), Vector3(0, 0, -signf(x) * 0.35)))
	var sign_root := Node3D.new()
	sign_root.name = "Sign"
	sign_root.position = Vector3(0.36, 0.5, 0.1)
	sign_root.add_child(Shapes.at(Shapes.cylinder(0.025, 1.2, Palette.WOOD), Vector3(0, 0.6, 0)))
	sign_root.add_child(Shapes.at(Shapes.box(Vector3(0.78, 0.48, 0.04), Palette.WHITE, 0.02), Vector3(0, 1.3, 0.03)))
	# Beschriftung vorn und hinten, damit man sie auch von der Straße aus liest
	for side: float in [1.0, -1.0]:
		var l := Shapes.label(text, 22, Color("d1495b"))
		l.outline_size = 0
		l.double_sided = false
		l.position = Vector3(0, 1.3, 0.03 + side * 0.025)
		l.rotation.y = 0.0 if side > 0.0 else PI
		sign_root.add_child(l)
	r.add_child(sign_root)
	return r
