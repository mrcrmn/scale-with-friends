class_name Viewmodel
extends Node3D
## Blob-Ärmchen in First-Person, hängt an der Kamera. Hält das gewählte Werkzeug,
## greift beim Tragen nach vorn, schwingt beim Laufen und hängt Blickbewegungen nach.

var color := Color.WHITE
var bob_amount := 0.0      ## 0..1.5 aus der Laufgeschwindigkeit
var carry_pose := 0.0      ## 0..1
var carry_strain := 0.0    ## zittern bei schwerer Last
var grounded := true

var _hands: Array[Node3D] = []
var _open: Array[MeshInstance3D] = []
var _grip: Array[MeshInstance3D] = []
var _tool_anchor: Node3D
var _tool: Node3D
var _tool_uid := -1
var _sway := Jiggle.new(140.0, 13.0)
var _poke := Jiggle.new(200.0, 14.0)
var _phase := 0.0
var _time := 0.0


func _init(c: Color) -> void:
	color = c
	name = "Viewmodel"


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		add_child(hand)
		_hands.append(hand)
	_tool_anchor = Node3D.new()
	_hands[1].add_child(_tool_anchor)
	_tool_anchor.position = Vector3(-0.02, 0.05, -0.04)
	_build_hands()


## Je Seite eine offene Hand und eine Faust (für Werkzeug); sichtbar ist immer nur eine.
func _build_hands() -> void:
	for m in _open + _grip:
		m.free()
	_open.clear()
	_grip.clear()
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		for grip: bool in [false, true]:
			var m := BlobModel.hand(color, side, grip)
			_hands[i].add_child(m)
			(_grip if grip else _open).append(m)
	_show_grip()


func _show_grip() -> void:
	var busy := carry_pose > 0.5   # beide Hände an der Last: Werkzeug steckt weg
	if _tool:
		_tool.visible = not busy
	for i in _hands.size():
		var holds := i == 1 and _tool != null and not busy
		_grip[i].visible = holds
		_open[i].visible = not holds


## Neue Blob-Farbe für Ärmchen und Hände.
func recolor(c: Color) -> void:
	color = c
	if not _hands.is_empty():
		_build_hands()


## Blickbewegung (Maus-Delta in Radiant) lässt die Ärmchen nachschwingen.
func look_kick(dx: float, dy: float) -> void:
	_sway.kick(Vector3(dx, dy, 0.0) * 6.0)


## Kurzes Vorstoßen, z. B. beim Benutzen oder Aufheben.
func poke(strength := 1.0) -> void:
	_poke.kick(Vector3(0, 0, -3.0 * strength))


## Werkzeug in der rechten Hand anzeigen (null = leere Hand).
func show_item(item: ItemInstance) -> void:
	var uid := item.uid if item else -1
	if uid == _tool_uid:
		return
	_tool_uid = uid
	if _tool:
		_tool.queue_free()
		_tool = null
	if item == null or item.data == null:
		return
	_tool = ItemVisual.build(item.data)
	var longest := maxf(item.data.size.x, maxf(item.data.size.y, item.data.size.z))
	_tool.scale = Vector3.ONE * clampf(0.2 / longest, 0.6, 1.4)
	_tool_anchor.add_child(_tool)
	_disable_shadows(_tool)
	_poke.kick(Vector3(0, -2.0, 0))


func _disable_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_shadows(c)


func _process(delta: float) -> void:
	_time += delta
	if grounded:
		_phase += delta * (4.0 + bob_amount * 7.5)
	var sway := _sway.step(delta)
	var poke_v := _poke.step(delta)
	var bob := Vector3(sin(_phase) * 0.018, -absf(cos(_phase)) * 0.022, 0) * minf(bob_amount, 1.3)
	var breathe := Vector3(0, sin(_time * 2.1) * 0.004, 0)
	var shake := Vector3(sin(_time * 53.0), cos(_time * 41.0), 0) * 0.006 * carry_strain
	var fall := Vector3(0, 0.03, 0) if not grounded else Vector3.ZERO
	_show_grip()
	for i in _hands.size():
		var sgn := -1.0 if i == 0 else 1.0
		var rest := Vector3(sgn * 0.27, -0.27, -0.5)
		var hold := Vector3(sgn * 0.3, -0.2, -0.58)
		# Leere linke Hand etwas tiefer, rechte hält das Werkzeug ins Bild
		if i == 0 and carry_pose < 0.01:
			rest.y -= 0.04
		var pos := rest.lerp(hold, carry_pose)
		var step_off := bob * (1.0 if i == 1 else -1.0)
		pos += step_off + breathe + shake + fall + Vector3(-sway.x * 0.04, sway.y * 0.04, 0)
		if i == 1:
			pos += poke_v * 0.04
		_hands[i].position = pos
		# Beim Tragen drehen sich die Handflächen nach innen
		_hands[i].rotation = Vector3(0.15 + carry_pose * 0.35, sgn * 0.25 * (1.0 - carry_pose * 0.5), sgn * (0.1 - carry_pose * 1.1))
