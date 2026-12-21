class_name Viewmodel
extends Node3D
## Blob-Ärmchen in First-Person, hängt an der Kamera. Hält das gewählte Werkzeug,
## greift beim Tragen nach vorn, schwingt beim Laufen und hängt Blickbewegungen nach.

## Lachgas-Maske in Kamerakoordinaten: Hand daran, Weg von unten bis vors Gesicht
const MASK_HAND := Vector3(-0.09, -0.2, -0.3)
const MASK_REST := Vector3(-0.2, -0.42, -0.4)
const MASK_FACE := Vector3(0.0, -0.17, -0.26)
const MASK_SCALE := 0.8

var color := Color.WHITE
var bob_amount := 0.0      ## 0..1.5 aus der Laufgeschwindigkeit
var carry_pose := 0.0      ## 0..1
var carry_strain := 0.0    ## zittern bei schwerer Last
var grounded := true
var gas: GasBoost          ## Lachgas: Maske vors Gesicht, dicke Hände

var _hands: Array[Node3D] = []
var _open: Array[MeshInstance3D] = []
var _grip: Array[MeshInstance3D] = []
var _tool_anchor: Node3D
var _tool: Node3D
var _tool_uid := -1
var _sway := Jiggle.new(140.0, 13.0)
var _poke := Jiggle.new(200.0, 14.0)
var _gear: GasGear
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
		if _tool:
			ItemVisual.show_fill(_tool, item)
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
	ItemVisual.show_fill(_tool, item)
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
	var mask := gas.mask_pose() if gas else 0.0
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
		if gas:
			_hands[i].scale = Vector3.ONE * (1.0 + 0.22 * gas.level)
		if i == 0 and mask > 0.0:
			# Linke Hand zieht die Maske vors Gesicht
			_hands[i].position = pos.lerp(MASK_HAND, mask)
			_hands[i].rotation = _hands[i].rotation.lerp(Vector3(0.5, 0.2, 0.5), mask)
	_hold_mask(mask)


## Maske in der linken Hand, Schlauch zur Flasche in der rechten.
func _hold_mask(pose: float) -> void:
	if pose <= 0.0 or _tool == null:
		if _gear:
			if is_instance_valid(_gear.bottle):
				_gear.bottle.queue_free()
			_gear.queue_free()
			_gear = null
		return
	if _gear == null:
		if not ModelShelf.has(GasGear.FILE, &"lachgas_maske_hand"):
			return
		_gear = GasGear.new(&"lachgas_maske_hand", true)
		add_child(_gear)
		_gear.add_child(_gear.mask)
		_tool_anchor.add_child(_gear.bottle)
		_gear.bottle.scale = _tool.scale
		_disable_shadows(_gear)
		_disable_shadows(_gear.bottle)
	_gear.mask.transform = Transform3D(Basis().scaled(Vector3.ONE * MASK_SCALE), MASK_REST.lerp(MASK_FACE, pose))
	_tool.visible = false   # solange die Flasche ohne aufgerollten Schlauch zeigen
	_gear.stretch()
