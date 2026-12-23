class_name DesertRack
extends FindSpot
## Carls letztes Mining-Rack, bis zur Hüfte im Sand. Vier Schrauben mit dem Akkuschrauber lösen, die Blende
## fällt herunter, dahinter steckt die Karte. Die Leuchte blinkt noch: Die Solarplatte arbeitet.

const REACH := 2.6
const SCREW_TIME := 1.1        ## s je Schraube mit dem einfachen Akkuschrauber
const OUT := 0.075             ## so weit dreht sich eine Schraube heraus (m)
const CARD := Basis(Vector3.RIGHT, PI * 0.5)   ## im Steckplatz: hochkant, Kontakte unten

var _model: Node3D
var _cover: Node3D
var _screws: Array[Node3D] = []
var _led: MeshInstance3D
var _pennant: Node3D
var _in_slot: Node3D
var _homes: Array[Transform3D] = []
var _falls: Array[Dictionary] = []      ## lose Teile im Flug: {node, vel, spin, floor, end}
var _time := randf() * 10.0
var _axis := Vector3.FORWARD


func _ready() -> void:
	_model = _take(&"wuestenrack")
	_cover = _model.get_node("Blende")
	for i in FindLog.SCREWS:
		_screws.append(_model.get_node("Schraube%d" % (i + 1)))
		_homes.append(_screws[i].transform)
	_led = ModelLib.meshes(_model.get_node("Led"))[0]
	_pennant = _model.get_node("Wimpel")
	var slant := _cover.basis.orthonormalized()
	_axis = slant * Vector3.FORWARD
	print_on(_model, "brand", "HODL-O-MATIC", Color("f3e7cf"), Vector3.FORWARD, Vector3.UP, slant)
	print_on(_cover, "label", tr("WARRANTY VOID IF OPENED"), Palette.INK)
	var dune := _take(&"sandwehe")
	var valley: ValleyLayout = world.valley
	var tint := valley.color(global_position.x, global_position.z)
	for mi in ModelLib.meshes(dune):
		ModelLib.paint(mi, {"tint": Palette.mat(tint)})
	_in_slot = ItemVisual.build(ItemDB.get_item(FindPlan.FINDS[id].item))
	_model.add_child(_in_slot)
	_in_slot.transform = Transform3D(slant * CARD, _point(_model, "slot"))
	var body := _body()
	_box(body, Vector3(0.82, 2.3, 0.82), Transform3D(slant, _cover.position - slant * Vector3(0, 0.45, -0.40)))
	add_child(body)
	_show_now()


func interaction_prompt(blob: Node) -> String:
	if taken or blob.get("carried"):
		return ""
	if done():
		return tr("E: Take the graphics card")
	var inv: Inventory = blob.inventory
	if inv.best_tool(&"screwdriver", true):
		return tr("Hold LMB: Unscrew the cover (%d/%d)") % [stage, FindLog.SCREWS]
	return tr("Select the cordless drill") if inv.has_tool(&"screwdriver") else tr("Something still blinks in there. You'll need a cordless drill.")


func work_time() -> float:
	return SCREW_TIME


## Der Akkuschrauber läuft an, Rost rieselt.
func start_work() -> void:
	Sfx.play("drill", next_screw(), -4.0, 0.9)
	if Fx._on():
		Fx.stage.burst(FxParticles.Form.DOT, 8, next_screw(), {"colors": [Color("8a5a3a"), Color("b9764a")], "dir": global_basis * Vector3.FORWARD,
			"spread": 0.5, "speed": Vector2(0.4, 1.2), "gravity": 6.0, "life": Vector2(0.4, 0.8), "size": Vector2(0.012, 0.028), "ground": global_position.y})


## Wo gerade geschraubt wird (Welt).
func next_screw() -> Vector3:
	return (_model.global_transform * _homes[mini(stage, FindLog.SCREWS - 1)]).origin


func show_stage(n: int, from: Blob = null) -> void:
	var before := stage
	stage = n
	turning = 0.0
	if from == null or n <= before:
		_show_now()
		return
	for i in range(before, mini(n, FindLog.SCREWS)):
		var s := _screws[i]
		s.transform = _homes[i].translated(_axis * OUT)
		_drop(s, _axis * randf_range(0.7, 1.2) + Vector3(randf_range(-0.4, 0.4), 1.1, 0), Vector3(randf_range(4, 9), 0, randf_range(-8, 8)))
		Sfx.play("screw", s.global_position, -2.0, 1.15)
		Sfx.play("clack", s.global_position, -8.0, 1.5)
	if done():
		_drop(_cover, _axis * 0.75 + Vector3.UP * 0.25, Vector3(-2.6, 0, 0.5))
		Sfx.play("set_light", global_position + Vector3.UP, 0.0, 0.8)
		Sfx.play("sparkle", global_position + Vector3.UP, -6.0)
		if Fx._on():
			Fx.stage.burst(FxParticles.Form.PUFF, 14, _in_slot.global_position, {"colors": Fx.DUST_SAND, "dir": global_basis * _axis, "spread": 0.6,
				"speed": Vector2(0.5, 1.6), "life": Vector2(0.6, 1.1), "size": Vector2(0.12, 0.28), "ground": global_position.y})
			Fx.stage.burst(FxParticles.Form.STAR, 7, _in_slot.global_position, {"colors": Fx.GOLD, "dir": global_basis * _axis, "spread": 0.7,
				"speed": Vector2(0.8, 1.8), "gravity": 1.5, "life": Vector2(0.7, 1.1), "size": Vector2(0.05, 0.11)})


func show_taken(finder: Blob) -> void:
	taken = true
	stage = FindLog.SCREWS
	if finder == null:
		_show_now()
		return
	_in_slot.visible = false
	Sfx.play("latch", _in_slot.global_position, -1.0)
	Sfx.play("power_down", global_position, -6.0, 1.2)
	var card := ItemVisual.build(ItemDB.get_item(FindPlan.FINDS[id].item))
	add_child(card)
	card.position = to_local(_in_slot.global_position)
	launch(card, _axis * 0.62 + Vector3.UP * 0.12, finder)


## Ohne Bewegung in den gespeicherten Zustand.
func _show_now() -> void:
	_falls.clear()
	for i in _screws.size():
		_screws[i].transform = _homes[i]
		_screws[i].visible = i >= stage
	_cover.visible = true
	if done():
		_cover.transform = _lying(_cover)
	_in_slot.visible = not taken


## Blende liegt schräg im Sand vor dem Rack.
func _lying(_n: Node3D) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(1.32, 0.35, 0.0)), _ground(Vector2(0.18, -0.98)) + Vector3.UP * 0.09)


func _drop(n: Node3D, vel: Vector3, spin: Vector3) -> void:
	_falls.append({"node": n, "vel": vel, "spin": spin})


func _live(dt: float) -> void:
	_time += dt
	_pennant.rotation.y = sin(_time * 1.7) * 0.35 + sin(_time * 4.3) * 0.12
	# Zwei kurze Blinker, dann Pause; ohne Karte bleibt sie aus
	var beat := fmod(_time, 2.4)
	_led.visible = not taken and (beat < 0.12 or beat > 0.3 and beat < 0.42)
	if turning > 0.0 and stage < FindLog.SCREWS:
		_screws[stage].transform = _homes[stage].translated(_axis * OUT * turning).rotated_local(Vector3.BACK, _time * 22.0)
	for f in _falls.duplicate():
		_fall(f, dt)


## Kleiner Fallkörper ohne Physik: einmal hüpfen, dann liegen bleiben.
func _fall(f: Dictionary, dt: float) -> void:
	var n: Node3D = f.node
	f.vel += Vector3.DOWN * 9.8 * dt
	n.position += f.vel * dt
	n.basis = Basis.from_euler((f.spin as Vector3) * dt) * n.basis
	var floor_y := _ground(Vector2(n.position.x, n.position.z)).y + (0.09 if n == _cover else 0.015)
	if n.position.y > floor_y or f.vel.y > 0.0:
		return
	n.position.y = floor_y
	if f.has("hit"):
		_falls.erase(f)
		if n == _cover:
			var rest := _lying(n)
			rest.origin.x = n.position.x
			create_tween().tween_property(n, "transform", rest, 0.12)
		return
	f.hit = true
	f.vel = Vector3(f.vel.x * 0.4, 0.9, f.vel.z * 0.4)
	f.spin *= 0.5
	Sfx.play("thud" if n == _cover else "clack", n.global_position, -6.0 if n == _cover else -14.0, 1.1)
