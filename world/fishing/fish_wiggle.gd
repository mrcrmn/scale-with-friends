class_name FishWiggle
extends Node
## Ein frischer Fang zappelt noch: Schwanz schlägt, der Körper hüpft an der Stelle. Wird mit der Zeit seltener,
## hört aber nie ganz auf (Kind am Prop, nur Bild).

const CALM_S := 45.0
const SEEN := 22.0

var prop: Prop
var _tail: Node3D
var _axis := Vector3.UP
var _t := 0.0
var _next := 0.2
var _fit := 0.0                  ## s, die der Anfall noch dauert
var _phase := 0.0


func _init(p: Prop) -> void:
	prop = p
	name = "FishWiggle"


func _ready() -> void:
	_tail = prop.visual.find_child("Tail_*", true, false)
	if String((prop.visual.get_meta("extras", {}) as Dictionary).get("tail_axis", "y")) == "x":
		_axis = Vector3.RIGHT
	set_process(_tail != null and DisplayServer.get_name() != "headless")


func _process(dt: float) -> void:
	_t += dt
	_next -= dt
	if _next <= 0.0:
		var cam := prop.get_viewport().get_camera_3d()
		var near := cam != null and cam.global_position.distance_to(prop.global_position) < SEEN
		_fit = randf_range(0.35, 0.8)
		_next = _fit + lerpf(0.6, 7.0, clampf(_t / CALM_S, 0.0, 1.0)) * randf_range(0.6, 1.5)
		if near and _t < CALM_S:
			Sfx.play("fish_flap", prop.global_position, -12.0, randf_range(0.9, 1.3))
	_fit = maxf(_fit - dt, 0.0)
	var amount := minf(_fit * 5.0, 1.0)
	_phase += dt * 30.0
	_tail.basis = Basis(_axis, sin(_phase) * 0.6 * amount)
	prop.visual.position.y = absf(sin(_phase * 0.5)) * 0.035 * amount
	prop.visual.rotation = Vector3(sin(_phase * 0.5 + 0.6) * 0.10, sin(_phase * 0.33) * 0.14, sin(_phase * 0.4) * 0.12) * amount
