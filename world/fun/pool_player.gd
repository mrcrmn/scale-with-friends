class_name PoolPlayer
extends Node3D
## Bedienung am Billardtisch für den eigenen Blob: eigene Kamera (hinter der Weißen, von oben, oder
## zuschauend), Maus dreht den Queue, LMB halten lädt die Stärke, loslassen stößt, RMB schaut von oben,
## E tritt vom Tisch zurück. Solange läuft der Blob von selbst an den Platz hinter dem Queue. Was man
## getrunken hat, führt die Hand (Tipsy.aim_sway).
## Am DualSense mit adaptiven Triggern gibt der Weg von R2 die Stärke vor: Er wird immer schwerer, und schlagartig
## losgelassen stößt er (TriggerPull). Andere Pads laden wie die Maus über die Zeit.

enum Look {WATCH, AIM, TOP}

const ENTER := 4.2                        ## so nah muss man beim Anstoß stehen, um gleich am Tisch zu sein
const TURN := 0.55                        ## Maus dreht den Queue langsamer als den Kopf
const TURN_FINE := 0.22                   ## … mit Shift und beim Laden noch langsamer
const PAD_TURN := 1.3                     ## rad/s bei vollem Stick
const PAD_FINE := 0.16                    ## … mit dem linken Stick: ein Hauch
const LOAD_S := 1.35                      ## bis zur vollen Stärke, danach wieder zurück
const LEAST := 0.04
const HEAVY := 0.9                        ## Widerstand von R2 am Anschlag
const SWAY := 0.0062                      ## rad, die eine nüchterne Hand schwankt
const SWAY_POWER := 0.035                 ## Anteil der Stärke
const AIM_FOV := 58.0
const WATCH_FOV := 56.0
const TOP_HALF := Vector2(1.26, 0.92)     ## so viel vom Tisch muss von oben ins Bild
const FLY_OUT := 0.4
const AFTER := 0.7                        ## s nach dem Stoß, bis die Kamera zurückgeht
const OVER_S := 3.2                       ## so lange bleibt man nach der Partie am Tisch
const WALK := 0.85                       ## Anteil des Gehtempos um den Tisch
const ROOM := 1.7                         ## so weit bleibt man beim Zuschauen von dem weg, der stößt (m)

var view: PoolView
var blob: Blob                            ## null = nicht am Tisch
var angle := 0.0                          ## gewünschte Richtung ohne Zittern
var loading := -1.0                       ## s, seit LMB gehalten wird; < 0 = lädt nicht
var pull := TriggerPull.new()             ## Stärke aus dem Weg von R2
var top := false
var panel: PoolPanel

var _cam: Camera3D
var _snap := 0.0                          ## 0..1 seit dem letzten Wechsel der Ansicht: erst gleiten, dann folgen
var _look := Look.WATCH
var _top_up := Vector3.FORWARD
var _guide: MeshInstance3D
var _lines := ImmediateMesh.new()
var _turn_key := -1                       ## Zug, für den schon vorgezielt ist
var _game_no := 0                         ## Partie, bei der man schon an den Tisch geholt wurde
var _since := 0.0                         ## s seit dem letzten eigenen Stoß
var _over_t := 0.0
var _body := -1                           ## was vom eigenen Körper gerade zu sehen ist
var _time := 0.0
var _entered := 0.0                       ## s am Tisch


func _init(v: PoolView) -> void:
	view = v
	name = "Spieler"
	process_priority = 30                 # nach den Händen


func _ready() -> void:
	_guide = MeshInstance3D.new()
	_guide.mesh = _lines
	_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_guide.material_override = m
	add_child(_guide)
	view.sync.updated.connect(_on_updated)
	if not Args.is_headless():
		var layer := CanvasLayer.new()
		layer.layer = 5   # wie das HUD: über dem Rauschbild
		panel = PoolPanel.new(view)
		layer.add_child(panel)
		add_child(layer)


func is_on() -> bool:
	return blob != null


## Darf der eigene Spieler gerade zielen?
func my_turn() -> bool:
	return view.sync.game.may_shoot(view.sync.me()) and view.sync.game.pause <= 0.0


## An den Tisch treten: Kamera und Eingabe übernehmen.
func enter(b: Blob) -> void:
	if blob or b == null or not b.input_enabled or b.phone_open or b.vehicle or b.is_ragdoll() or b.carried:
		return
	blob = b
	blob.input_enabled = false
	blob.capture_mouse(true)
	blob.bot = true
	blob.bot_wish = Vector3.ZERO
	blob.mirror_view = true               # blendet die Arme der Ich-Ansicht aus
	_turn_key = -1
	_body = -1
	_entered = 0.0
	_over_t = 0.0
	_since = INF
	loading = -1.0
	pull.cancel()
	top = false
	if _cam == null:
		_cam = Camera3D.new()
		_cam.top_level = true
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
		_cam.global_transform = b.camera.global_transform
		_cam.fov = b.camera.fov
	_cam.near = 0.03
	_cam.far = b.camera.far
	_cam.cull_mask = b.camera.cull_mask
	_cam.current = true
	_snap = 0.0
	if view.sync.world.hud:
		view.sync.world.hud.visible = false


## Zurücktreten; die Partie läuft weiter, man kommt mit E wieder her.
func leave() -> void:
	if blob == null:
		return
	var b := blob
	blob = null
	loading = -1.0
	pull.cancel()
	view.sync.aims.erase(view.sync.me())
	_lines.clear_surfaces()
	_show_lamp(true)
	if not is_instance_valid(b):
		_drop_cam()
		return
	b.bot = false
	b.bot_wish = Vector3.ZERO
	b.mirror_view = false
	b.look_pitch = -0.35
	if b.visual and b.visual.model:
		b.visual.model.set_shadow_only(false)     # Stand wie set_first_person(false); Blob schaltet gleich um
	var from := _cam.global_transform
	var fov := _cam.fov
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		if _cam and is_instance_valid(b) and blob == null:
			var to := b.camera.global_transform
			var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
			_cam.global_transform = Transform3D(Basis(q), from.origin.lerp(to.origin, k))
			_cam.fov = lerpf(fov, b.camera.fov, k), 0.0, 1.0, FLY_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func() -> void:
		if blob:
			return   # schon wieder am Tisch
		_drop_cam()
		if is_instance_valid(b):
			b.camera.current = true
			b.input_enabled = true
		if view.sync.world.hud:
			view.sync.world.hud.visible = true)


func _drop_cam() -> void:
	if _cam:
		_cam.queue_free()
		_cam = null


func _exit_tree() -> void:
	if blob and is_instance_valid(blob):
		blob.bot = false
		blob.mirror_view = false
		blob.input_enabled = true
		if blob.camera:
			blob.camera.current = true
	blob = null


## Anstoß: Wer mitspielt und in der Nähe steht, ist gleich am Tisch.
func _on_updated() -> void:
	var game := view.sync.game
	if game.playing() and game.game_no != _game_no:
		_game_no = game.game_no
		var b: Blob = view.sync.world.local_blob
		if game.match_state.has(view.sync.me()) and b and b.global_position.distance_to(view.global_position) < ENTER:
			enter(b)
	if panel:
		panel.on_updated()


# --- Eingabe ------------------------------------------------------------------------------------

func _input(ev: InputEvent) -> void:
	# Ohne gefangene Maus (Einstellungen offen, Fenster gewechselt) gehört die Eingabe den anderen
	if blob == null or not InputDevice.grabbed():
		return
	if ev is InputEventMouseMotion:
		turn(-PadLook.mouse((ev as InputEventMouseMotion).relative).x)
	elif ev.is_action_pressed("interact") or ev.is_action_pressed("pause"):
		if charging():
			loading = -1.0                # Laden abbrechen, ohne zu stoßen
			pull.cancel()
		else:
			leave()
	elif ev.is_action_pressed("use"):
		press(PadMap.pressed(ev, "use"))
	elif ev.is_action_released("use"):
		release()
	elif ev.is_action_pressed("aim"):
		look_down(true)
	elif ev.is_action_released("aim"):
		look_down(false)
	elif not (ev is InputEventMouse or ev is InputEventKey or ev is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()


## Klick ins Fenster fängt die Maus wieder ein.
func _unhandled_input(ev: InputEvent) -> void:
	if blob and ev is InputEventMouseButton and ev.is_pressed() and not InputDevice.grabbed():
		blob.capture_mouse(true)
		get_viewport().set_input_as_handled()


## Queue drehen; dx wie bei der Kamera (links positiv).
func turn(dx: float) -> void:
	if my_turn():
		angle = wrapf(angle - dx * (TURN_FINE if charging() or Input.is_action_pressed("sprint") else TURN), -PI, PI)


## LMB: Stärke laden. Wer nicht dran ist, nimmt stattdessen einen Schluck.
func press(on_pad := false) -> void:
	if my_turn():
		if not (on_pad and by_pull()):
			loading = 0.0
	elif blob.held_item() and blob.held_item().data is DrinkData:
		blob.use()


func release() -> void:
	if loading < 0.0:
		return
	var power := power_now()
	loading = -1.0
	_shoot(power)


func _shoot(power: float) -> bool:
	if not my_turn() or power <= LEAST or not view.sync.shoot(angle_now(), power):
		return false
	_since = 0.0
	return true


## Bestimmt der Weg von R2 die Stärke?
func by_pull() -> bool:
	return InputDevice.grabbed() and TriggerFeel.works("use")


## Holt man gerade aus?
func charging() -> bool:
	return loading >= 0.0 or pull.power > 0.0


## R2 am DualSense: Widerstand spüren lassen, Weg auswerten. true = gerade gestoßen
func _pull_trigger(delta: float) -> bool:
	if loading >= 0.0 or not by_pull():
		pull.cancel()
		return false
	TriggerFeel.want("use", TriggerModes.effect(&"slope", HEAVY, TriggerPull.START))
	var power := pull.step(InputDevice.shared().trigger(PadMap.trigger_of("use") as JoyAxis), delta)
	return power >= 0.0 and _shoot(_by_hand(power))


func look_down(on: bool) -> void:
	top = on
	if on:
		_top_up = Vector3(0, 0, -1.0 if _at_table().z >= 0.0 else 1.0)


## Stärke, mit der es jetzt losginge: läuft hoch und wieder zurück, mit R2 am DualSense folgt sie dem Finger.
func power_now() -> float:
	return _by_hand(pull.power if loading < 0.0 else pingpong(loading / LOAD_S, 1.0))


func _by_hand(power: float) -> float:
	return clampf(power * (1.0 + _hand().y * SWAY_POWER), 0.0, 1.0)


## Richtung samt Zittern der Hand.
func angle_now() -> float:
	return wrapf(angle + _hand().x * SWAY, -PI, PI)


func _hand() -> Vector2:
	return blob.tipsy.aim_sway(_time) if blob else Vector2.ZERO


func _at_table() -> Vector3:
	return view.to_local(blob.global_position)


# --- Ablauf -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if blob == null:
		return
	_time += delta
	_entered += delta
	_since += delta
	var game := view.sync.game
	if not is_instance_valid(blob) or blob.is_ragdoll() or blob.vehicle or not game.match_state.has(view.sync.me()):
		leave()
		return
	if not game.playing():
		_over_t += delta
		if _over_t > OVER_S:
			leave()
			return
	else:
		_over_t = 0.0
	if my_turn():
		_begin_turn()
		# Rechter Stick grob, linker fein
		var pad := InputDevice.shared()
		var way := PadLook.shape(pad.right_stick()).x * PAD_TURN + PadLook.shape(pad.left_stick()).x * PAD_FINE
		if way != 0.0:
			turn(-way / TURN * delta)
		if loading >= 0.0:
			loading += delta
		if not _pull_trigger(delta):
			view.sync.aim(angle_now(), power_now())
	else:
		loading = -1.0
		pull.cancel()
	_show_guide()
	_move_camera(delta)
	_show_body()


## Neuer Zug: Der Queue zeigt schon auf eine eigene Kugel, möglichst eine freie.
func _begin_turn() -> void:
	var game := view.sync.game
	var key := game.game_no * 1000000 + game.match_state.round_no * 1000 + game.shot
	if key == _turn_key:
		return
	_turn_key = key
	_snap = 0.0
	var white := game.table.pos[PoolTable.WHITE]
	var best := INF
	for i in PoolRules.targets(game.table, game.side_of(view.sync.me())):
		var d := game.table.pos[i] - white
		var hidden := int(game.table.trace(d.angle()).ball) != i
		var far := d.length() + (3.0 if hidden else 0.0)
		if far < best:
			best = far
			angle = d.angle()


func _physics_process(_delta: float) -> void:
	if blob == null or not is_instance_valid(blob):
		return
	var here3 := _at_table()
	var here := Vector2(here3.x, here3.z)
	var goal := here
	var face := -here
	if view.shooter() == view.sync.me():
		goal = PoolView.stand(view.sync.game.table.pos[PoolTable.WHITE], angle)
		face = Vector2.from_angle(angle)
	elif view.holder() != view.sync.me() and here.length() > 0.1:
		goal = _room_for_others(here)
	var way := PoolView.walk(here, goal) - here
	var wish := Vector3(way.x, 0.0, way.y) if here.distance_to(goal) > 0.08 else Vector3.ZERO
	blob.bot_wish = view.global_basis.orthonormalized() * wish.limit_length(0.5) / 0.5 * WALK
	var look := view.global_basis.orthonormalized() * Vector3(face.x, 0.0, face.y)
	blob.look_yaw = lerp_angle(blob.look_yaw, atan2(-look.x, -look.z), 0.12)
	blob.look_pitch = lerpf(blob.look_pitch, -0.45, 0.1)


## Platz beim Zuschauen: auf dem Laufweg, und wer gerade stößt, bekommt Raum und steht nicht im Bild.
func _room_for_others(here: Vector2) -> Vector2:
	var half := PoolView.OUT + Vector2.ONE * PoolView.RING
	var visual := view.arms.visual_of(view.holder()) if view.holder() != 0 else null
	if visual:
		var there := view.to_local(visual.global_position)
		var at := Vector2(there.x, there.z)
		if here.distance_to(at) < ROOM:
			var a := (at / half).angle()
			return PoolView.on_ring(a + 1.25 * (1.0 if angle_difference(a, (here / half).angle()) >= 0.0 else -1.0))
	if absf(here.x) > half.x + 0.3 or absf(here.y) > half.y + 0.3:
		return PoolView.round_corner(here.clamp(-half, half))
	return here


# --- Bild ---------------------------------------------------------------------------------------

func _wanted_look() -> Look:
	if top:
		return Look.TOP
	return Look.AIM if my_turn() or _since < AFTER else Look.WATCH


func _move_camera(delta: float) -> void:
	var want := _wanted_look()
	if want != _look:
		_look = want
		_snap = 0.0
	_snap = minf(_snap + delta / 0.7, 1.0)
	var goal := camera_goal(want)
	var fov: float = [WATCH_FOV, AIM_FOV, top_fov()][want]
	var k := 1.0 - exp(-delta * lerpf(5.0, 26.0 if want == Look.AIM else 9.0, _snap * _snap))
	var to := view.global_transform * goal
	var q := _cam.global_basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
	_cam.global_transform = Transform3D(Basis(q), _cam.global_position.lerp(to.origin, k))
	_cam.fov = lerpf(_cam.fov, fov, k)
	_show_lamp(want != Look.TOP and _cam.global_position.y - view.global_position.y < PoolView.LAMP_Y + 0.5)


## Kameralage in Koordinaten des Tischs.
func camera_goal(what: Look) -> Transform3D:
	var white := view.white()
	match what:
		Look.TOP:
			return Transform3D(Basis(), Vector3(0.0, view.top_height(), 0.0)).looking_at(Vector3(0.0, 0.0, 0.0), _top_up)
		Look.AIM:
			var d := PoolView.way(angle_now() if my_turn() else view.aim_angle())
			var roll := blob.tipsy.roll() * FxSettings.amount(&"sway")
			# Steht der Queue steil (Bande oder Kugel dahinter), schaut man von weiter oben darüber
			var steep := maxf(view.rise() - 0.11, 0.0)
			var from := white - d * (0.7 - minf(steep * 0.4, 0.2)) + Vector3.UP * (0.4 + minf(steep * 1.7, 0.75))
			var xf := Transform3D(Basis(), from).looking_at(white + d * maxf(0.42 - steep * 0.5, 0.12) + Vector3.UP * 0.02)
			return xf.rotated_local(Vector3.FORWARD, roll)
	var at := _at_table()
	var out := Vector2(at.x, at.z)
	out = out.normalized() if out.length() > 0.1 else Vector2(0, 1)
	var from := Vector3(at.x, 2.0, at.z) + Vector3(out.x, 0.0, out.y) * 0.12
	return Transform3D(Basis(), from).looking_at(Vector3(0.0, PoolView.CLOTH - 0.12, 0.0).lerp(white, 0.22))


## Bildwinkel, mit dem der ganze Tisch auch in schmalen Fenstern zu sehen ist.
func top_fov() -> float:
	var size := get_viewport().get_visible_rect().size
	var half := maxf(TOP_HALF.y, TOP_HALF.x * size.y / maxf(size.x, 1.0))
	return rad_to_deg(atan(half / (view.top_height() - PoolView.RAIL))) * 2.0


func _show_lamp(on: bool) -> void:
	for c in view.lamp.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = on


## Eigener Körper: beim Zielen nur die Arme am Queue, von oben ganz, sonst nur sein Schatten.
func _show_body() -> void:
	# Wer selbst zielt, sieht von sich nur Arme und Queue: Von oben verdeckte der Körper sonst eine Tasche
	var what := 1 if view.holder() == view.sync.me() else (2 if _look == Look.TOP else 0)
	var model := blob.visual.model
	# In den ersten Momenten blendet der Blob selbst noch zwischen seinen Ansichten um
	if model == null or what == _body and _entered > 0.6:
		return
	_body = what
	model.set_shadow_only(what < 2)
	if what == 1:
		for a in model.arms:
			a.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# --- Ziellinie ----------------------------------------------------------------------------------

const LINE := Color(1.0, 0.98, 0.9, 0.75)
const MARK := Color(1.0, 0.95, 0.75, 0.42)
const BAD := Color(1.0, 0.42, 0.34, 0.95)


func _show_guide() -> void:
	_lines.clear_surfaces()
	if not my_turn():
		return
	var game := view.sync.game
	var table := game.table
	var targets := PoolRules.targets(table, game.side_of(view.sync.me()))
	var white := table.pos[PoolTable.WHITE]
	var a := angle_now()
	var hit := table.trace(a)
	var ok: bool = hit.ball < 0 or hit.ball in targets
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in targets if not PoolRules.is_open(table) else ([] as Array[int]):     # offen: fast jede ist erlaubt
		_ring(table.pos[i], PoolTable.R + 0.012, 0.005, MARK)
	var dir := Vector2.from_angle(a)
	_dashes(white + dir * (PoolTable.R + 0.01), hit.at - dir * PoolTable.R, LINE)
	_ring(hit.at, PoolTable.R - 0.004, 0.004, LINE if ok else BAD)
	if hit.ball >= 0:
		var from: Vector2 = table.pos[hit.ball]
		_strip(from + hit.way * (PoolTable.R + 0.006), from + hit.way * 0.24, 0.0045, LINE if ok else BAD, 0.0)
		if (hit.after as Vector2).length() > 0.5 and dir.dot(hit.way) < 0.995:
			_strip(hit.at + hit.after * PoolTable.R, hit.at + hit.after * 0.13, 0.003, Color(LINE, 0.45), 0.0)
	_lines.surface_end()


func _dashes(a: Vector2, b: Vector2, c: Color) -> void:
	var far := a.distance_to(b)
	if (b - a).dot(Vector2.from_angle(angle_now())) <= 0.0:
		return
	var n := maxi(roundi(far / 0.05), 1)
	for i in n:
		_strip(a.lerp(b, float(i) / n), a.lerp(b, (i + 0.6) / n), 0.003, c)


## Streifen auf dem Tuch; end: Deckkraft am Ende im Verhältnis zum Anfang.
func _strip(a: Vector2, b: Vector2, half: float, c: Color, end := 1.0) -> void:
	var n := (b - a).normalized().orthogonal() * half
	var tail := Color(c, c.a * end)
	for v: Array in [[a - n, c], [a + n, c], [b + n, tail], [a - n, c], [b + n, tail], [b - n, tail]]:
		_lines.surface_set_color(v[1])
		_lines.surface_add_vertex(PoolView.on_cloth(v[0], 0.003))


func _ring(at: Vector2, r: float, wide: float, c: Color) -> void:
	for k in 24:
		var a := Vector2.from_angle(k * TAU / 24.0)
		var b := Vector2.from_angle((k + 1) * TAU / 24.0)
		for p: Vector2 in [a * r, a * (r + wide), b * (r + wide), a * r, b * (r + wide), b * r]:
			_lines.surface_set_color(c)
			_lines.surface_add_vertex(PoolView.on_cloth(at + p, 0.003))
