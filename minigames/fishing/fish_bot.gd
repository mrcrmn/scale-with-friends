class_name FishBot
extends RefCounted
## Spielt die Rute von selbst (Prüfläufe, Vorführung, Balancing). skill 0 bis 1: Reaktion, Gefühl für die
## Schnur und Gegenhalten. Liefert je Schritt {"held", "lean", "net"} für Angler.step().

var skill := 0.7
var swing := 0.6                 ## so weit holt er aus

var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _reel := false
var _lean := 0.0
var _see := 0.0                  ## Spannung, wie er sie wahrnimmt (hinkt nach)
var _lapse := 0.0                ## s, in denen er gerade nicht aufpasst


func _init(how_good := 0.7, start_seed := 1) -> void:
	skill = clampf(how_good, 0.0, 1.0)
	_rng.seed = start_seed


func step(dt: float, a: Angler) -> Dictionary:
	_wait -= dt
	match a.phase:
		Angler.Phase.READY:
			_reel = false
			if _wait <= 0.0:
				return _keys(true)
		Angler.Phase.WINDUP:
			_wait = 0.4
			return _keys(a.power < swing)
		Angler.Phase.WAIT:
			_wait = lerpf(1.1, 0.25, skill) * _rng.randf_range(0.7, 1.3)
			_see = 0.2
		Angler.Phase.BITE:
			return _keys(_wait <= 0.0)
		Angler.Phase.FIGHT:
			return _fight(dt, a.fight)
		Angler.Phase.NET:
			if a.calm and _wait <= 0.0:
				_wait = 0.4
				return _keys(false, 0.0, _rng.randf() < 0.35 + 0.6 * skill)
			if not a.calm:
				_wait = lerpf(0.6, 0.15, skill)
	return _keys(false)


func _fight(dt: float, f: FishFight) -> Dictionary:
	var lag := lerpf(0.45, 0.08, skill)
	_see = lerpf(_see, f.tension, 1.0 - exp(-dt / lag))
	var limit := lerpf(0.86, 0.9, skill)
	if _lapse <= 0.0 and _rng.randf() < dt * (1.0 - skill) * 0.55:
		_lapse = _rng.randf_range(0.5, 1.3)
	if _lapse > 0.0:
		_lapse -= dt
		return _keys(_reel, _lean)
	if _reel and (_see > limit or f.strain > lerpf(0.75, 0.3, skill)):
		_reel = false
	elif not _reel and _see < limit - lerpf(0.2, 0.32, skill) and f.strain < 0.4:
		_reel = true
	_lean = move_toward(_lean, -signf(f.side) * skill, dt * lerpf(0.8, 3.0, skill))
	return _keys(_reel, _lean)


func _keys(held: bool, lean := 0.0, net := false) -> Dictionary:
	return {"held": held, "lean": lean, "net": net}


## Ein ganzer Drill im Zeitraffer: {"result", "time", "distance"}
static func play(fish: FishData, from: float, how_good: float, start_seed: int) -> Dictionary:
	var bot := FishBot.new(how_good, start_seed)
	var f := FishFight.new(fish, from, start_seed)
	while not f.over() and f.time < 180.0:
		var k := bot._fight(1.0 / 60.0, f)
		f.step(1.0 / 60.0, k.held, k.lean)
	return {"result": f.result, "time": f.time, "distance": f.distance}
