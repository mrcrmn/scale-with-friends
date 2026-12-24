class_name CurlingPlayer
extends GameSeat
## Bedienung auf der Curlingbahn. Am Zug: Maus oder rechter Stick zielt, A/D schiebt den Ansatz zur
## Seite, LMB halten holt aus (das Tempo pendelt), loslassen schiebt. Rollt der eigene Stuhl, läuft der
## Blob von selbst mit; LMB halten wischt. RMB schaut auf die Ringe. E tritt zurück, X steigt aus.

enum Look {AIM, ROLL, HOUSE, WAIT}

const AIM_TURN := 0.16                        ## Maus: so viel langsamer als der Kopf
const PAD_AIM := 0.22                    ## rad/s bei vollem Stick
const SLIDE := 0.8                        ## m/s seitlich
const LOAD_S := 1.5                       ## bis zum vollen Tempo, danach wieder zurück
const LEAST := 0.05
const SWAY := 0.006                       ## rad, die eine nüchterne Hand schwankt
const AWAY := 45.0                        ## s nach der Partie, bis man von selbst zurücktritt

var x := 0.0
var angle := 0.0
var loading := -1.0                       ## s, seit LMB gehalten wird; < 0 = lädt nicht
var peek := false
var panel: CurlingPanel

var _shot := -1
var _game_no := 0
var _over_t := 0.0
var _use := false


func _init(s: CurlingSync) -> void:
	super(s)
	name = "Spieler"


func _ready() -> void:
	sync.updated.connect(_on_updated)
	if not Args.is_headless():
		var layer := CanvasLayer.new()
		layer.layer = 5   # wie das HUD: über dem Rauschbild
		panel = CurlingPanel.new(sync)
		layer.add_child(panel)
		add_child(layer)


func my_turn() -> bool:
	return (sync.game as CurlMatch).may_push(sync.me())


func power_now() -> float:
	return pingpong(loading / LOAD_S, 1.0) if loading >= 0.0 else 0.0


## Kann ich gerade wischen? Eigene Seite, Stuhl rollt.
func my_chair() -> bool:
	var g: CurlMatch = sync.game
	return g.rolling and g.side_of(sync.me()) == g.pushing_side()


## Neue Partie: Wer mitspielt und in der Nähe steht, ist gleich dabei.
func _on_updated() -> void:
	var g: CurlMatch = sync.game
	if g.playing() and g.game_no != _game_no:
		_game_no = g.game_no
		_over_t = 0.0
		if g.state.has(sync.me()) and sync.near(sync.me()):
			enter(sync.world.local_blob)
	if panel:
		panel.on_updated()


func _on_enter() -> void:
	loading = -1.0
	peek = false
	_use = false
	_over_t = 0.0


func _on_leave() -> void:
	loading = -1.0
	sync.aims.erase(sync.me())
	sync.sweep(false)


func _stays(delta: float) -> bool:
	var g: CurlMatch = sync.game
	if not g.state.has(sync.me()):
		return false
	if g.over():
		_over_t += delta
	return _over_t < AWAY and (g.playing() or g.over())


func _back() -> bool:
	if loading >= 0.0:
		loading = -1.0                    # Ausholen abbrechen, ohne zu schieben
		return true
	return false


func _turn(by: Vector2) -> void:
	if my_turn():
		angle = clampf(angle + by.x * AIM_TURN * (0.45 if loading >= 0.0 else 1.0), -ChairSheet.ANGLE, ChairSheet.ANGLE)


func _press(ev: InputEvent) -> bool:
	if ev.is_action_pressed("use"):
		press()
	elif ev.is_action_released("use"):
		release()
	elif ev.is_action_pressed("aim"):
		peek = true
	elif ev.is_action_released("aim"):
		peek = false
	elif ev.is_action_pressed("drop"):
		if sync.may_choose(sync.me()):
			sync.choose(sync.game.next_mode())
	elif ev.is_action_pressed("inspect"):
		sync.leave()
	else:
		return false
	return true


func press() -> void:
	_use = true
	if my_turn():
		loading = 0.0
	elif sync.game.over() and _over_t > 1.0:
		sync.start()


func release() -> void:
	_use = false
	if loading >= 0.0 and my_turn():
		var power := power_now()
		loading = -1.0
		if power >= LEAST:
			var a := aim_angle()
			sync.push(x, a, power)
	loading = -1.0


## Richtung samt Zittern der Hand: wer etwas getrunken hat, zielt schlechter.
func aim_angle() -> float:
	var sway := sin(_time * 1.3) * 0.6 + sin(_time * 2.9 + 1.0) * 0.4
	var drunk := blob.tipsy.aim_sway(_time).x * 0.5 if blob else 0.0
	return clampf(angle + sway * SWAY + drunk, -ChairSheet.ANGLE, ChairSheet.ANGLE)


func _play(delta: float) -> void:
	var g: CurlMatch = sync.game
	if my_turn():
		if _shot != g.game_no * 1000 + g.shot:
			_shot = g.game_no * 1000 + g.shot
			x = 0.0
			angle = 0.0
			loading = -1.0
			peek = false
		if InputDevice.grabbed():
			x = clampf(x + Input.get_axis("move_left", "move_right") * SLIDE * delta, -ChairSheet.SHIFT, ChairSheet.SHIFT)
			if InputDevice.on_pad():
				angle = clampf(angle + PadLook.shape(InputDevice.shared().right_stick()).x * PAD_AIM * delta, -ChairSheet.ANGLE, ChairSheet.ANGLE)
		if loading >= 0.0:
			loading += delta
		sync.aim(x, aim_angle(), power_now())
	else:
		loading = -1.0
	sync.sweep(_use and my_chair())


func _walk() -> Array:
	var post: Array = sync.post_of(sync.me())
	if post.is_empty():
		return []
	var place: CurlingPlace = sync.place
	var at := place.to_global(CurlingPlace.local(post[0]))
	return [at, place.to_global(CurlingPlace.local(post[1])) - blob.global_position]


# --- Kamera -------------------------------------------------------------------------------------

func look() -> Look:
	var g: CurlMatch = sync.game
	if peek or g.over():
		return Look.HOUSE
	if g.rolling:
		var c := g.sheet.live_chair()
		return Look.HOUSE if c and (not c.on() or c.p.y > 10.6) else Look.ROLL
	if g.pause > 0.0:
		return Look.HOUSE
	return Look.AIM if my_turn() else Look.WAIT


func _camera() -> Array:
	var place: CurlingPlace = sync.place
	var g: CurlMatch = sync.game
	var how := look()
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var fov := 55.0
	match how:
		Look.AIM:
			from = Vector3(x * 0.8 + 1.38, 2.15, 1.75)     # über die Schulter: Stuhl und Pfeil bleiben frei
			to = Vector3(x * 0.4 + sin(angle) * 5.0 - 0.35, 0.1, -4.4)
			fov = 58.0
		Look.ROLL:
			var c := g.sheet.live_chair()
			from = Vector3(c.p.x * 0.45, 2.15, -c.p.y + 3.1)
			to = Vector3(c.p.x * 0.7, 0.3, -c.p.y - 2.2)
			fov = 58.0
		Look.HOUSE:
			var late := clampf(((-g.sheet.live_chair().p.y if g.sheet.live_chair() else -13.0) + 15.3) / 5.0, 0.0, 1.0) if g.rolling else 0.0
			from = Vector3(0.0, 2.5, -9.5 + late * 0.9)
			to = Vector3(0.0, 0.0, -13.0 + late * 0.4)
			fov = 56.0
		Look.WAIT:
			from = Vector3(-1.25, 1.75, -4.6)
			to = Vector3(0.25, 0.75, 0.2)
			fov = 50.0
	return [how, place.global_transform * Transform3D(Basis.looking_at(to - from), from), fov, 9.0]
