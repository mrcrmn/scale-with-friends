class_name Fireworks
extends Node3D
## Feuerwerk über einem Ort: Raketen steigen, platzen und sinken glühend herab. Hat eigene Vorräte an
## Teilchen, damit die Effekte des Spiels (Fx) daneben nicht leer laufen. Meldet sich selbst ab.

const COLORS := [[Color("ffcf5a"), Color("fff2c4")], [Color("ff6b6b"), Color("ffc0a8")], [Color("6fd6ff"), Color("e8fbff")],
	[Color("8ff0a4"), Color("f0ffd0")], [Color("d59bff"), Color("ffd9ff")]]
const POOLS := 4                                ## so viele Blüten können gleichzeitig stehen
const RISE_S := 1.05
const SPARKS := 110

var seconds := 18.0
var width := 28.0
var colors: Array = COLORS.duplicate()
var _pools: Array[FxParticles] = []
var _trails: FxParticles
var _now := 0.0
var _next := 0.0
var _shot := 0
var _booms: Array[Dictionary] = []              ## {"at", "pos", "i"}


func _init(time_s: float, brand: Array[Color]) -> void:
	name = "Fireworks"
	seconds = time_s
	if brand.size() == 2:
		colors.push_front([brand[0].lightened(0.15), brand[1].lightened(0.2)])


func _ready() -> void:
	for i in POOLS:
		var p := FxParticles.new(FxParticles.Form.SPARK)
		add_child(p)
		_pools.append(p)
	_trails = FxParticles.new(FxParticles.Form.DOT)
	add_child(_trails)
	# Die Teilchen rechnen in Weltkoordinaten und tragen ihre Startwerte in der Matrix: Ihr Node darf nie mitwandern
	for p: FxParticles in _pools + [_trails]:
		p.top_level = true
		p.global_transform = Transform3D()


func _process(delta: float) -> void:
	_now += delta
	if _now < seconds and _now >= _next:
		_launch()
		var finale := _now > seconds - 4.0
		_next = _now + (randf_range(0.18, 0.4) if finale else randf_range(0.4, 0.9))
	for b: Dictionary in _booms.duplicate():
		if _now >= b.at:
			_booms.erase(b)
			_burst(b.pos, b.i)
	for p in _pools:
		p.tick(_now)
	_trails.tick(_now)
	if _now > seconds + 5.0:
		queue_free()


func _launch() -> void:
	var from := global_position + global_basis.x * randf_range(-width, width) * 0.5
	var to := from + Vector3(randf_range(-3, 3), randf_range(17.0, 28.0), randf_range(-3, 3))
	for k in 16:                                 # Schweif: Funken entlang der Bahn, die nacheinander aufleuchten
		var t := k / 16.0
		_trails.emit(_now + t * RISE_S, from.lerp(to, 1.0 - pow(1.0 - t, 1.8)), Vector3(randf_range(-0.2, 0.2), -0.6, randf_range(-0.2, 0.2)), 0.5,
			0.16, FxStage.paint(Color("ffd08a"), false), 0.0, -100.0)
	Sfx.play("whoosh", from, -8.0, randf_range(1.2, 1.5))
	_booms.append({"at": _now + RISE_S, "pos": to, "i": _shot})
	_shot += 1


func _burst(pos: Vector3, i: int) -> void:
	var share := FxSettings.amount(&"particles")
	Sfx.play("pop", pos, 4.0, randf_range(0.5, 0.75))
	Sfx.play("sparkle", pos, -4.0, randf_range(0.8, 1.1))
	if share <= 0.0:
		return
	var pair: Array = colors[i % colors.size()]
	var pool := _pools[i % _pools.size()]
	var ring := i % 3 == 1                       # jede dritte Blüte ist ein Ring um einen Kern
	var turn := Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6)))
	for k in roundi(SPARKS * share):
		var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var speed := randf_range(9.0, 10.5)
		if ring and k % 3 > 0:
			var a := TAU * k / (SPARKS * share)
			dir = turn * Vector3(cos(a), 0.0, sin(a))
			speed = 12.0
		elif k % 4 == 0:
			speed *= 0.45
		pool.emit(_now, pos, dir * speed, randf_range(1.5, 2.5), randf_range(0.42, 0.72), FxStage.paint(pair[k % 2], false), 2.6, -100.0)
	if Fx.stage:
		Fx.stage.flash(pos, pair[0], 5.0, 40.0, 0.5)
