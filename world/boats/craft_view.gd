class_name CraftView
extends AnimatableBody3D
## Ein Boot, das kein Spieler fährt: Verkehr, Festgemachtes, vor Anker. Zeigt Modell, Leute, Kielwasser, Klang und
## Lichter und ist im Weg wie jedes Boot; bewegt wird es von außen (BoatTraffic).

const PEOPLE := 72.0             ## m: näher steigen Leute ein …
const PEOPLE_OFF := 88.0
const MOVE := 170.0              ## m: weiter weg schaukelt nichts
const JUMP := 2.5                ## m in einem Schritt: gefahren ist das nicht
const SOLID := 45.0              ## m um einen Spieler, sonst ist die Kollision aus
const SAY_NEAR := 34.0
const SAY_EVERY := 19.0          ## s
const SAY_FOR := 5.5
const GLOW := 5.0

var data: Dictionary
var kind: Dictionary
var model: BoatModel
var crew: Array[Sailor] = []
var speed := 0.0
var helm := 0.0                  ## −1…1, 1 = links
var scared := false
var beat := 0.0                  ## Ruderschlag, Paddel, Kurbeln
var _wake: BoatWake
var _sound: BoatSound
var _bubble: Label3D
var _shapes: Array[CollisionShape3D] = []
var _solid := false
var _glow: Array[StandardMaterial3D] = []
var _dim := PackedFloat32Array()
var _light: OmniLight3D
var _index := 0
var _spun := 0.0
var _roll := 0.0


func _init(boat: Dictionary, index: int) -> void:
	data = boat
	kind = FleetPlan.kind_of(boat.kind)
	_index = index
	name = "Boot_%s" % boat.get("id", "%s%d" % [boat.kind, index])
	collision_layer = Boat.LAYER
	collision_mask = 0
	sync_to_physics = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	for b: Array in kind.boxes:
		var box := BoxShape3D.new()
		box.size = b[1]
		var col := CollisionShape3D.new()
		col.shape = box
		col.position = b[0]
		col.disabled = true                    # fest erst am Platz: Sonst schiebt es beim Entstehen an der Garage alles weg
		add_child(col)
		_shapes.append(col)


func _ready() -> void:
	if Args.is_headless():
		return
	model = BoatModel.new(kind.get("file", FleetPlan.FILE), kind.part, PackedStringArray(kind.get("more", [])))
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	var paint: Dictionary = data.get("paint", {})
	if not paint.is_empty():
		var colors := {}
		for m: String in paint:
			colors[m] = Color(paint[m])
		model.repaint(colors)
	CraftDress.on(self)
	for person: Array in data.get("crew", []):
		var wears := []
		for w: String in person[4]:
			wears.append(StringName(w))
		var s := Sailor.new(person[0], Color(person[3]), wears, _index * 7 + crew.size() * 3, Color(person[5]), person[6])
		crew.append(s)
	if data.has("route") and int(kind.get("engine", -1)) != -1 and int(kind.engine) != BoatTuning.Kind.PEDAL:
		_sound = BoatSound.new(int(kind.engine) as BoatTuning.Kind)
		add_child(_sound)
	if data.has("route"):
		_wake = BoatWake.new()
		add_child(_wake)
	_find_glow()


## Leuchtendes Material des Rumpfs: Positionslichter und Fenster, nachts hell.
func _find_glow() -> void:
	for mi: MeshInstance3D in model.parts.values():
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m and m.emission_enabled:
				m = m.duplicate()
				mi.set_surface_override_material(i, m)
				_glow.append(m)
				_dim.append(m.emission_energy_multiplier)
	if not _glow.is_empty() and kind.length > 5.0:
		_light = OmniLight3D.new()
		_light.position = Vector3(0, 2.3, 0.4)
		_light.light_color = Color("ffe2b0")
		_light.omni_range = 7.0
		_light.omni_attenuation = 1.4
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 90.0
		_light.distance_fade_length = 20.0
		_light.visible = false
		add_child(_light)


## Abends an, morgens aus.
func light(level: float) -> void:
	for i in _glow.size():
		_glow[i].emission_energy_multiplier = lerpf(_dim[i], GLOW, level)
	if _light:
		_light.visible = level > 0.0
		_light.light_energy = 0.9 * level


## Kollision nur, wenn ein Spieler in der Nähe ist.
func set_solid(on: bool) -> void:
	if on == _solid:
		return
	_solid = on
	for c in _shapes:
		c.disabled = not on


## flat: Lage auf dem Wasserspiegel. Schaukeln, Krängung und Trimm kommen hier dazu.
func ride(flat: Transform3D, near: bool, dt: float) -> void:
	if _solid and flat.origin.distance_to(global_position) > JUMP:
		set_solid(false)                       # versetzt (Beitritt, Rückkehr): nichts mitreißen, _settle_all() macht es wieder fest
	if not near:
		global_transform = flat
		return
	var tilt := Boat.sway(flat, kind.length, kind.beam)
	var lean := 0.0
	var nose := 0.0
	match data.kind:
		&"sail":
			if data.has("route"):
				var wind := Waves.air
				var way := Vector2(-flat.basis.z.x, -flat.basis.z.z)
				lean = -way.angle_to(wind.normalized() if wind.length() > 0.1 else way) / PI
				lean = signf(lean) * sin(minf(absf(lean), 1.0) * PI) * clampf(wind.length() * 0.05, 0.03, 0.30) * -1.0
		&"runabout":
			nose = 0.075 * smoothstep(1.0, 6.0, speed)
			lean = helm * 0.16 * smoothstep(3.0, 8.0, speed)
		&"skiff":
			nose = 0.03 * smoothstep(0.5, 2.0, speed)
	_roll = lerpf(_roll, lean, 1.0 - exp(-1.6 * dt))
	global_transform = flat * tilt * Transform3D(Basis.from_euler(Vector3(nose, 0, _roll)), Vector3(0, nose * 0.8, 0))


## Jedes Bild: Teile, Leute, Klang. far Abstand der Kamera, player Ort des nächsten Spielers.
func show_life(dt: float, far: float, player: Vector3) -> void:
	if model == null:
		return
	beat = fmod(beat + dt * _tempo(), TAU * 64.0)
	if far < BoatModel.FAR_FROM + 6.0:
		_spun = fmod(_spun + dt * speed * 9.0, TAU)
		CraftDress.animate(self, _spun)
	if crew.size() > 0:
		if crew[0].model == null and far < PEOPLE:
			for i in crew.size():
				var p: Array = data.crew[i]
				crew[i].enter(model, Transform3D(Basis(Vector3.UP, p[2]), p[1]))
		elif crew[0].model and far > PEOPLE_OFF:
			for s in crew:
				s.leave()
		if crew[0].model:
			for i in crew.size():
				crew[i].step(dt, {"helm": helm, "beat": beat + (i * 0.6 if data.kind != &"shell" else 0.0), "roll": _roll, "player": player, "scared": scared})
	_talk(far)
	if _sound:
		_sound.run(dt, speed > 0.2 or data.kind != &"skiff", float(kind.rpm) * lerpf(0.42, 1.0, clampf(speed / float(data.pace), 0.0, 1.0)), clampf(speed / float(data.pace), 0.0, 1.0), speed, far)
	if _wake:
		if far < 240.0:
			var churn := 0.55 if _sound and speed > 0.3 else 0.0
			_wake.follow(dt, global_transform, speed, float(kind.aft) * 2.0, kind.beam, kind.mass, churn)
		elif _wake.visible:
			_wake.clear()


func _tempo() -> float:
	match data.kind:
		&"shell": return 2.7 * clampf(speed / 2.0, 0.0, 1.1)
		&"board": return 2.4 * clampf(speed / 0.7, 0.0, 1.0)
		&"pedalo": return 4.6 * clampf(speed / 1.2, 0.0, 1.0)
	return 2.0


## Sprüche: Alle sehen dieselbe Zeile, weil sie an der gemeinsamen Wellenuhr hängt.
func _talk(far: float) -> void:
	var lines: Array = data.get("say", [])
	if lines.is_empty():
		return
	var t := Waves.time + _index * 5.3
	var on := far < SAY_NEAR and fmod(t, SAY_EVERY) < SAY_FOR
	if not on:
		if _bubble:
			_bubble.visible = false
		return
	if _bubble == null:
		_bubble = Shapes.label("", 64, Palette.INK)
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.pixel_size = 0.0042
		_bubble.outline_size = 22
		_bubble.outline_modulate = Color("fbf6ea")
		_bubble.width = 900.0
		_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubble.position = Vector3(0, float(data.get("say_y", 2.5)), 0)
		add_child(_bubble)
	if not _bubble.visible or _bubble.text == "":
		_bubble.text = tr(lines[int(t / SAY_EVERY) % lines.size()])
	_bubble.visible = true


func honk() -> void:
	var h: Array = kind.horn
	if not h.is_empty():
		Sfx.play(h[0], global_position + Vector3.UP, h[1], h[2])


func hide_away(on: bool) -> void:
	if visible == not on:
		return
	visible = not on
	if on:
		set_solid(false)
		if _wake:
			_wake.clear()
		if _sound:
			_sound.run(1.0, false, 0.0, 0.0, 0.0, 999.0)
		for s in crew:
			s.leave()
