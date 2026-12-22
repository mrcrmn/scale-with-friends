class_name ArcheryTarget
extends Node3D
## Eine Zielscheibe mit Beinen (oder die Boje): läuft dorthin, wo TargetWalk sie zur Uhr des Spiels
## hinstellt, zappelt vor jeder neuen Kennzahl und erschrickt, wenn ein Pfeil sitzt.

const STEP := 5.4              ## Schritte (rad) je Meter
const SWING := 0.62

var index := 0
var model: MeshInstance3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _label: Label3D
var _label_size := 1.0
var _shown := ""
var _phase := 0.0
var _pop := 0.0                ## Schild hüpft bei neuer Kennzahl
var _shock := 0.0              ## 1..0 nach einem Treffer
var _run := 0.0
var _t := 0.0
var _prop: Node3D


func _init(i: int) -> void:
	index = i
	var buoy := i == TargetWalk.BUOY
	name = "Buoy" if buoy else "Target%d" % i
	model = ModelShelf.take(BowRig.FILE, &"Buoy" if buoy else StringName("Target%d" % i))
	add_child(model)
	rotation.y = TargetWalk.yaw(i)
	if not buoy:
		for part: String in ["LegL", "LegR"]:
			_legs.append(model.get_node("%s%d" % [part, i]))
		for part: String in ["ArmL", "ArmR"]:
			_arms.append(model.get_node("%s%d" % [part, i]))
	var texts: Dictionary = (model.get_meta("extras", {}) as Dictionary).texts
	_label = ArcheryRange.lettering(model, texts["name" if buoy else "kpi"], "NORTH STAR METRIC" if buoy else "MMMMMM", &"title", Palette.INK)
	_label_size = _label.pixel_size


## Stand zur Uhr des Spiels. Gibt true zurück, wenn sich die Kennzahl gerade geändert hat.
func show_at(salt: int, clock: float, dt: float) -> bool:
	_t += dt
	position = TargetWalk.center(index, salt, clock)
	_shock = maxf(_shock - dt * 1.6, 0.0)
	if index == TargetWalk.BUOY:
		model.rotation = Vector3(0.05 * sin(clock * 1.1) + _shock * 0.2 * sin(_t * 9.0), 0.0, 0.07 * sin(clock * 0.9 + 1.0) + _shock * 0.12 * sin(_t * 7.0))
		return false
	var way := TargetWalk.offset(index, salt, clock) - TargetWalk.offset(index, salt, clock - 0.03)
	var speed := absf(way) / 0.03
	_run = lerpf(_run, clampf(speed / 1.5, 0.0, 1.0), 1.0 - exp(-dt * 14.0))
	_phase += (speed * STEP + (22.0 if speed < 0.2 else 0.0)) * dt
	var nerves := TargetWalk.nerves(index, clock)
	var fidget := maxf(nerves * 0.4, _shock)
	var lean := -signf(way) * 0.16 * _run
	model.rotation = Vector3(-0.35 * _shock * sin(_t * 26.0) * _shock, 0.0, lean + 0.05 * nerves * sin(_t * 34.0))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var step := sin(_phase + PI * i)
		_legs[i].rotation = Vector3(fidget * 0.5 * maxf(step, 0.0), 0.0, SWING * step * _run - lean)
		var fling := maxf(_run * 0.75, _shock)
		_arms[i].rotation = Vector3(0.0, 0.0, s * (0.08 + fling * (1.7 + 0.5 * sin(_t * 19.0 + i * 1.7)) + nerves * 0.35 * absf(sin(_t * 23.0 + i))))
	_pop = maxf(_pop - dt * 2.6, 0.0)
	_label.pixel_size = _label_size * (1.0 + 0.3 * _pop)
	var kpi := TargetWalk.kpi(index, salt, clock)
	if kpi == _shown:
		return false
	var first := _shown == ""
	_shown = kpi
	_label.text = kpi
	_pop = 1.0
	return not first


## Pfeil sitzt: kurz erschrecken.
func startle() -> void:
	_shock = 1.0


## Pfeil in der Scheibe (at: rechts und hoch von der Mitte), im Modell dieser Figur.
func spot(at: Vector2) -> Vector3:
	return Vector3(at.x, at.y, 0.012 + 0.008 * TargetWalk.ring(index, at.length()))
