class_name FxDemo
extends Node
## --fx-demo [name]: führt alle Effekte der Reihe nach vor dem eigenen Blob vor (oder immer wieder
## nur den einen) und nennt sie in der Konsole. Mit --screenshot trifft --shot-at 3.x den Moment:
## Der erste Effekt startet nach START Sekunden, jeder weitere GAP Sekunden später.

const START := 3.0
const GAP := 2.6

var world: Node
var stage: FxStage
var _only: String
var _wait := START
var _next := 0
var _names: Array[String] = ["step", "land", "flop", "impact", "crate", "screw", "rack", "server", "gpu", "online",
	"breaker", "reset", "door", "steam", "trail", "crash", "cash", "stamp", "goal", "big", "huge", "bad", "run"]


func _init(game_world: Node, fx_stage: FxStage, only: String) -> void:
	world = game_world
	stage = fx_stage
	_only = only
	name = "FxDemo"


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = GAP
	var what := _only if _only != "" else _names[_next % _names.size()]
	_next += 1
	print("FX-DEMO ", what)
	_show(what)


func _show(what: String) -> void:
	var b: Blob = world.local_blob
	var fwd := Basis(Vector3.UP, b.look_yaw) * Vector3.FORWARD
	var at := b.global_position + fwd * 2.4
	at.y = stage.ground_below(at + Vector3.UP)
	var ground: int = world.surface_at(at, null)
	var rack: Rack = world.racks[0]
	var feet: Array[Vector3] = [b.global_position]
	match what:
		"step":
			for i in 5:
				get_tree().create_timer(i * 0.24).timeout.connect(func() -> void: Fx.step(at + fwd * i * 0.6, ground, 1.0, false))
		"land":
			Fx.land(at, 10.0, ground)
		"flop":
			Fx.flop(at + Vector3.UP * 0.4, 9.0)
		"impact":
			for i in 3:
				var p: Prop = world.spawn_prop(world.make_item([&"kiste_server", &"karton_gpu", &"server_racklord_2u"][i]),
					Transform3D(Basis(Vector3.UP, 0.3 * i), at + Vector3(0.9 * (i - 1), 1.1 + 0.4 * i, 0.0)))
				get_tree().create_timer(GAP - 0.1).timeout.connect(func() -> void:
					if is_instance_valid(p):
						world.remove_prop(p))
		"crate":
			var data := ItemDB.get_item(&"kiste_server") as CrateData
			Fx.crate(at + Vector3.UP * data.size.y * 0.5, data.color, data.size)
		"screw":
			for i in 4:
				get_tree().create_timer(i * 0.45).timeout.connect(func() -> void:
					Fx.screw(get_viewport().get_visible_rect().size * Vector2(0.38 + 0.08 * i, 0.55)))
		"rack":
			Fx.rack_built(rack)
		"server":
			Fx.server_seated(rack, 20, 2)
		"gpu":
			Fx.gpu_seated(rack, 20, 2)
		"online":
			Fx.rack_online(rack, true)
		"breaker":
			var box: BreakerBox = world.garage.breaker
			Sfx.play("breaker", box.global_position, 2.0)
			Fx.breaker_trip(box.global_position, -box.global_basis.z)
		"reset":
			Fx.breaker_reset(world.garage.breaker.global_position, -world.garage.breaker.global_basis.z)
		"door":
			Fx.door_end(at, 3.4, true)
		"steam":
			Fx.steam(at + Vector3.UP * 0.6)
		"trail":
			var side := fwd.cross(Vector3.UP)
			for i in 40:
				get_tree().create_timer(i * 0.03).timeout.connect(func() -> void:
					Fx.trail(at + fwd * 2.0 + side * (i * 0.25 - 5.0), side * 9.0, Van.Surface.SAND))
		"crash":
			Fx.crash(at + Vector3.UP * 0.7, -fwd * 9.0, true)
		"cash":
			stage.overlay.coins(CashMeter.MAX_COINS, get_viewport().get_visible_rect().size * Vector2(0.5, 0.2), 170.0)
			Sfx.play("cash_big", null, -4.0)
		"stamp":
			Fx.milestone({"type": &"order_placed"}, feet)
		"goal":
			Fx.step_done(b.global_position)
		"big":
			Fx.milestone({"type": &"training_done", "name": "Blobby v1 Base"}, feet)
		"huge":
			Fx.milestone({"type": &"seed_closed", "amount": 250000.0}, feet)
		"release":
			Fx.milestone({"type": &"model_released", "name": "Blobby v2 Large"}, feet)
		"bad":
			Fx.milestone({"type": &"overheat"}, feet)
		"run":
			for action: String in ["move_forward", "sprint"]:
				Input.action_press(action)
				get_tree().create_timer(GAP - 0.4).timeout.connect(func() -> void: Input.action_release(action))
		"panel":
			(world.get_node("SettingsPanel") as SettingsPanel).open()
