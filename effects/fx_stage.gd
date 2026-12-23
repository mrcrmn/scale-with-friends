class_name FxStage
extends Node3D
## Bühne der Effekte: hält alle Vorräte (Teilchen, Lichter, Wörter), das Kamerawackeln und die
## Bildschirmebene. Rezepte aus diesen Bausteinen stehen in fx.gd, die Beobachter der Welt in
## fx_watch.gd. Nichts hier verändert den Spielzustand; headless gibt es die Bühne nicht.

const LIGHTS := 4
const WORDS := 10
const HEARING := 26.0         ## m, ab hier wackelt nichts mehr mit
const WARM_FRAMES := 12       ## so lange laufen beim Start winzige Teilchen, damit alle Shader fertig sind

var world: Node
var trauma := Trauma.new()
var squash := FxSquash.new()
var overlay: FxOverlay
var now := 0.0                ## Uhr der Effekte (s seit Weltstart)
var _pools: Array[FxParticles] = []
var _lights: Array[OmniLight3D] = []
var _light_life := PackedVector3Array()   ## je Licht: Rest, Dauer, Stärke
var _words: Array[Label3D] = []
var _word_state: Array[Dictionary] = []
var _gate := FlashGate.new()
var _tilted: Camera3D         ## Kamera, die gerade gekippt gezeichnet wird
var _warm := 0


func _init(game_world: Node) -> void:
	world = game_world
	name = "FxStage"
	process_priority = 1000   # nach Blob und Van, damit Kamera und Positionen stimmen
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	for form: FxParticles.Form in FxParticles.Form.values():
		var p := FxParticles.new(form)
		_pools.append(p)
		add_child(p)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.visible = false
		l.light_specular = 0.3
		add_child(l)
		_lights.append(l)
		_light_life.append(Vector3.ZERO)
	for i in WORDS:
		var w := Label3D.new()
		w.font = UiKit.font(&"title")
		w.font_size = 72
		w.outline_size = 22
		w.outline_modulate = UiKit.INK
		w.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		w.no_depth_test = true
		w.render_priority = 4
		w.outline_render_priority = 3
		w.visible = false
		add_child(w)
		_words.append(w)
		_word_state.append({"t": 0.0, "life": 0.0})
	overlay = FxOverlay.new(_gate)
	add_child(overlay)
	RenderingServer.frame_pre_draw.connect(_tilt_camera)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_tilt_camera):
		RenderingServer.frame_pre_draw.disconnect(_tilt_camera)
	if Fx.stage == self:
		Fx.stage = null


func _process(delta: float) -> void:
	now += delta
	if _warm < WARM_FRAMES:
		_warm_up()
	for p in _pools:
		p.tick(now)
	trauma.strength = FxSettings.amount(&"shake")
	trauma.step(delta)
	_step_lights(delta)
	_step_words(delta)


## Stauchen läuft im Physiktakt: Die Optik der Gegenstände wird zwischen den Takten interpoliert.
func _physics_process(delta: float) -> void:
	squash.step(delta)


# ---------------------------------------------------------------------------
# Bausteine
# ---------------------------------------------------------------------------

## Kamera des eigenen Blobs, wenn er gerade durch sie schaut (sonst null: Laptop, Intro).
func view() -> Camera3D:
	var b: Blob = world.get("local_blob") if is_instance_valid(world) else null
	if b == null or not is_instance_valid(b) or b.camera == null or not b.camera.current:
		return null
	return b.camera


## Boden unter einem Punkt (Höhe), damit Münzen und Konfetti liegen bleiben.
func ground_below(pos: Vector3, reach := 4.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.1, pos + Vector3.DOWN * reach, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else pos.y - reach


## Farbe für Teilchen: gleiche Umrechnung wie alle 3D-Farben des Spiels, linear für den Shader.
static func paint(c: Color, lit := true) -> Color:
	return (Palette.natural(c) if lit else c).srgb_to_linear()


## Teilchenstoß. Alles außer Form, Zahl und Ort ist freiwillig:
## colors (Array[Color]), speed, life, size (Vector2 von–bis), dir + spread (0 = Strahl, 1 = Kugel),
## gravity, ground (Höhe), box (halbe Maße des Startbereichs), delay, over (s, über die sie verteilt starten).
func burst(form: FxParticles.Form, count: int, pos: Vector3, o := {}) -> void:
	var share := FxSettings.amount(&"particles")
	if share <= 0.0:
		return
	count = maxi(roundi(count * share), 1)
	var colors: Array = o.get("colors", [Color.WHITE])
	var lit := form != FxParticles.Form.SPARK and form < FxParticles.Form.RING
	var speed: Vector2 = o.get("speed", Vector2(1.0, 2.0))
	var life: Vector2 = o.get("life", Vector2(0.5, 0.9))
	var size: Vector2 = o.get("size", Vector2(0.05, 0.1))
	var dir: Vector3 = (o.get("dir", Vector3.UP) as Vector3).normalized()
	var spread: float = o.get("spread", 0.5)
	var box: Vector3 = o.get("box", Vector3.ZERO)
	var gravity: float = o.get("gravity", 0.0)
	var ground: float = o.get("ground", pos.y - 50.0)
	var delay: float = o.get("delay", 0.0)
	var over: float = o.get("over", 0.0)
	var alpha: float = o.get("alpha", 1.0)
	var pool := _pools[form]
	for i in count:
		var any := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var way := (dir * (1.0 - spread) + any * spread).normalized()
		var at := pos + Vector3(randf_range(-box.x, box.x), randf_range(-box.y, box.y), randf_range(-box.z, box.z))
		var c := paint(colors[randi() % colors.size()], lit)
		c.a = alpha
		pool.emit(now + delay + (randf() * over if over > 0.0 else 0.0), at, way * randf_range(speed.x, speed.y),
			randf_range(life.x, life.y), randf_range(size.x, size.y), c, gravity, ground)


## Welle am Boden.
func wave(pos: Vector3, color: Color, radius: float, time := 0.45, delay := 0.0) -> void:
	burst(FxParticles.Form.RING, 1, pos + Vector3.UP * 0.03, {"colors": [color], "speed": Vector2.ZERO,
		"life": Vector2(time, time), "size": Vector2(radius, radius), "delay": delay})


## Kurzer Lichtblitz an einem Ort (höchstens drei je Sekunde).
func flash(pos: Vector3, color: Color, energy := 3.0, reach := 4.0, time := 0.22) -> void:
	energy *= FxSettings.amount(&"flash")
	if energy <= 0.01 or not _gate.allow(Time.get_ticks_msec() / 1000.0):
		return
	var pick := 0
	for i in LIGHTS:
		if _light_life[i].x < _light_life[pick].x:
			pick = i
	var l := _lights[pick]
	l.global_position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.visible = true
	_light_life[pick] = Vector3(time, time, energy)


## Aufsteigendes Wort oder Zahl in der Welt.
func word(text: String, pos: Vector3, color := UiKit.BUTTER, size := 0.24, life := 1.2) -> void:
	if FxSettings.amount(&"particles") <= 0.0:
		return
	var pick := 0
	for i in WORDS:
		if _word_state[i].life <= 0.0:
			pick = i
			break
		if _word_state[i].t > _word_state[pick].t:
			pick = i
	var w := _words[pick]
	w.text = text
	w.modulate = Color(color.r * 1.15, color.g * 1.15, color.b * 1.15)   # hebt den Tonwert über die Belichtung
	w.position = pos
	w.pixel_size = size / 72.0
	w.scale = Vector3.ONE * 0.01
	w.visible = true
	_word_state[pick] = {"t": 0.0, "life": life, "pos": pos}


## Wackeln. Mit Ort wird es zur Ferne hin schwächer.
func shake(amount: float, pos := Vector3.INF) -> void:
	if pos != Vector3.INF:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var near := 1.0 - clampf(cam.global_position.distance_to(pos) / HEARING, 0.0, 1.0)
		amount *= near * near
	trauma.add(amount)
	Rumble.hit(amount)


## Kurzer Stoß im Blickfeld (Grad); die Kamera des Blobs federt von selbst zurück.
func punch(degrees: float) -> void:
	var cam := view()
	if cam:
		cam.fov = clampf(cam.fov - degrees * FxSettings.amount(&"shake"), 50.0, 110.0)


# ---------------------------------------------------------------------------
# Ablauf
# ---------------------------------------------------------------------------

## Direkt vor dem Zeichnen nur das Bild kippen: Der Kamera-Node selbst bleibt still, also auch
## das Fadenkreuz und alles, was über die Blickrichtung zielt.
func _tilt_camera() -> void:
	var cam := view() if trauma.active() else null
	if _tilted and is_instance_valid(_tilted) and _tilted != cam:
		RenderingServer.camera_set_transform(_tilted.get_camera_rid(), _tilted.get_camera_transform())
	_tilted = cam
	if cam:
		var t := trauma.tilt()
		var turn := Basis.from_euler(Vector3(t.x, t.y, t.z))
		var xf := cam.get_camera_transform()
		RenderingServer.camera_set_transform(cam.get_camera_rid(), Transform3D(xf.basis * turn, xf.origin))


func _step_lights(delta: float) -> void:
	for i in LIGHTS:
		var s := _light_life[i]
		if s.x <= 0.0:
			continue
		s.x -= delta
		_light_life[i] = s
		var k := clampf(s.x / s.y, 0.0, 1.0)
		_lights[i].light_energy = s.z * k * k
		_lights[i].visible = s.x > 0.0


func _step_words(delta: float) -> void:
	for i in WORDS:
		var s := _word_state[i]
		if s.life <= 0.0:
			continue
		s.t += delta
		var k: float = s.t / s.life
		var w := _words[i]
		if k >= 1.0:
			w.visible = false
			s.life = 0.0
			continue
		# Aufploppen mit Überschwung, dann langsamer werdend nach oben
		var pop := 1.0 + 1.6 * exp(-s.t * 13.0) * sin(s.t * 26.0) - exp(-s.t * 24.0)
		w.scale = Vector3.ONE * maxf(pop, 0.01)
		w.position = s.pos + Vector3.UP * 0.55 * (1.0 - pow(1.0 - k, 2.5))
		var fade := 1.0 - smoothstep(0.7, 1.0, k)
		w.modulate.a = fade
		w.outline_modulate.a = fade


## Shader beim Laden übersetzen statt beim ersten Knall: jede Form einmal winzig vor die Kamera.
func _warm_up() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position - cam.global_basis.z * 1.5
	if _warm == 0:
		for p in _pools:
			p.emit(now, at, Vector3.ZERO, 0.25, 0.002, Color(0.5, 0.5, 0.5, 0.1), 0.0, at.y - 1.0)
		_lights[0].global_position = at + Vector3.UP * 30.0
		_lights[0].visible = true
		_lights[0].light_energy = 0.001
		_words[0].text = "·"
		_words[0].pixel_size = 0.00001
		_words[0].position = at
		_words[0].visible = true
	_warm += 1
	if _warm == WARM_FRAMES:
		_lights[0].visible = _light_life[0].x > 0.0
		_words[0].visible = _word_state[0].life > 0.0
