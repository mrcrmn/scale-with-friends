class_name StackPlayer
extends GameSeat
## Bedienung am Pfannkuchenturm. Am Zug lässt LMB die Lage fallen; sonst hält LMB im Koop den Teller
## ruhig, im Duell rüttelt F einmal am Tisch. Maus schaut um den Turm herum, RMB von oben. E tritt
## zurück, X steigt aus.

enum Look {TOWER, ABOVE, FALL}

const TURN_ROUND := 0.25                  ## Maus: so viel langsamer als der Kopf
const ROUND := 0.75                       ## rad, so weit schaut man zur Seite
const HOME := -0.72                       ## Blick schräg auf beide Achsen des Krans (rad ab +Z)
const GAP := 0.07                         ## … und nach der Partie zwischen den Hockern hindurch
const AWAY := 45.0                        ## s nach der Partie, bis man von selbst zurücktritt

var panel: StackPanel
var peek := false
var side := 0.0                           ## eigener Blickwinkel dazu

var _use := false
var _game_no := 0
var _over_t := 0.0


func _init(s: StackSync) -> void:
	super(s)
	name = "Spieler"


func _ready() -> void:
	sync.updated.connect(_on_updated)
	if not Args.is_headless():
		var layer := CanvasLayer.new()
		layer.layer = 5   # wie das HUD: über dem Rauschbild
		panel = StackPanel.new(sync)
		layer.add_child(panel)
		add_child(layer)


func my_turn() -> bool:
	return (sync.game as StackMatch).may_drop(sync.me())


func _on_updated() -> void:
	var g: StackMatch = sync.game
	if g.playing() and g.game_no != _game_no:
		_game_no = g.game_no
		_over_t = 0.0
		if g.state.has(sync.me()) and sync.near(sync.me()):
			enter(sync.world.local_blob)
	if panel:
		panel.on_updated()


func _on_enter() -> void:
	peek = false
	side = 0.0
	_use = false
	_over_t = 0.0


func _on_leave() -> void:
	sync.hold(false)


func _stays(delta: float) -> bool:
	var g: StackMatch = sync.game
	if not g.state.has(sync.me()):
		return false
	if g.over():
		_over_t += delta
	return _over_t < AWAY and (g.playing() or g.over())


func _turn(by: Vector2) -> void:
	side = clampf(side + by.x * TURN_ROUND, -ROUND, ROUND)


func _press(ev: InputEvent) -> bool:
	var g: StackMatch = sync.game
	if ev.is_action_pressed("use"):
		press()
	elif ev.is_action_released("use"):
		_use = false
	elif ev.is_action_pressed("aim"):
		peek = true
	elif ev.is_action_released("aim"):
		peek = false
	elif ev.is_action_pressed("drop"):
		if g.playing():
			sync.shake()
		elif sync.may_choose(sync.me()):
			sync.choose(g.next_mode())
	elif ev.is_action_pressed("inspect"):
		sync.leave()
	else:
		return false
	return true


func press() -> void:
	if my_turn():
		sync.drop()                       # erst wieder drücken, dann halten
	elif sync.game.over():
		if _over_t > 1.5:
			sync.start()
	else:
		_use = true


func _play(delta: float) -> void:
	var g: StackMatch = sync.game
	if InputDevice.grabbed() and InputDevice.on_pad():
		_turn(Vector2(PadLook.shape(InputDevice.shared().right_stick()).x * 6.0 * delta, 0))
	sync.hold(_use and g.playing() and g.mode == StackMatch.COOP and g.current() != sync.me())


func _walk() -> Array:
	var post: Array = sync.post_of(sync.me())
	if post.is_empty():
		return []
	return [sync.place.to_global(post[0]), sync.place.to_global(post[1]) - blob.global_position]


func _camera() -> Array:
	var g: StackMatch = sync.game
	var place: StackPlace = sync.place
	var high := StackPlace.PLATE + (place.tower._lift if g.fallen.is_empty() else 0.4)
	var a := HOME + side
	var out := Vector3(sin(a), 0, cos(a))
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var how := Look.TOWER
	var fov := 50.0
	if g.over() and not place.tower.busy():
		how = Look.FALL
		var tall := g.tower.height()
		out = Vector3.BACK.rotated(Vector3.UP, GAP + side * 0.25)
		from = out * (4.3 + tall * 0.7) + Vector3.UP * (1.7 + tall * 0.35)
		to = Vector3.UP * (0.7 + tall * 0.42)
	elif peek:
		how = Look.ABOVE
		from = out * 0.55 + Vector3.UP * (high + StackTowerView.LIFT + 1.75)
		to = Vector3.UP * high
		fov = 48.0
	else:
		from = out * 3.05 + Vector3.UP * (high + 1.05)
		to = Vector3.UP * (high + 0.16)
	return [how, place.global_transform * Transform3D(Basis.looking_at(to - from), from), fov, 7.0]
