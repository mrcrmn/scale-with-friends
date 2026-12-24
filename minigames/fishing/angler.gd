class_name Angler
extends RefCounted
## Ablauf an der Rute, ohne Nodes: ausholen, werfen, warten, anschlagen, drillen, keschern. Läuft auf dem
## Rechner dessen, der angelt (RodHand). Was beißt, sagt vorher der Host (expect), was herauskommt, meldet er
## ihm danach. step() gibt zurück, was eben passiert ist; daraus werden Klang, Vibration und Effekte.

enum Phase { READY, WINDUP, FLIGHT, WAIT, BITE, FIGHT, NET }

const WINDUP_S := 1.0            ## so lange bis zum vollen Schwung
const REACH := Vector2(4.5, 24.0)
const FLIGHT_S := Vector2(0.55, 1.25)
const REEL_IN_S := 0.5           ## so lange halten, dann kommt die Pose leer zurück
const NIBBLE_S := 0.45
const TOO_FAR := 34.0            ## m: Boot ist weggefahren
const NET_S := 7.0               ## so lange bleibt der Fisch am Boot
const THRASH := Vector2(0.7, 1.25)
const CALM := Vector2(0.75, 1.05)

var phase := Phase.READY
var power := 0.0                 ## 0 bis 1 beim Ausholen, danach der letzte Wurf
var fight: FishFight
var fish: FishData
var kg := 0.0
var flight := 0.0                ## 0 bis 1
var dip := 0.0                   ## so weit ist die Pose untergetaucht, 0 bis 1
var bite_left := 0.0
var net_left := 0.0
var calm := false                ## der Fisch hält still: jetzt keschern
var helped := false              ## jemand anderes hat ihn gekeschert

var _t := 0.0
var _flight_s := 1.0
var _wet := false
var _wait := INF                 ## s bis zum Biss, INF = der Host hat noch nichts gesagt
var _nibbles: Array[float] = []
var _nibble := 0.0
var _down := false               ## Taste war im letzten Schritt unten
var _held := 0.0
var _seed := 1
var _calm_t := 0.0
var _rng := RandomNumberGenerator.new()


func idle() -> bool:
	return phase == Phase.READY


## Liegt die Schnur im Wasser?
func is_out() -> bool:
	return phase >= Phase.FLIGHT


## Alles einholen und von vorn.
func stop() -> void:
	phase = Phase.READY
	power = 0.0
	flight = 0.0
	dip = 0.0
	fight = null
	fish = null
	_wait = INF
	_nibbles.clear()
	_nibble = 0.0
	_held = 0.0
	calm = false
	helped = false


## Die Pose fliegt: wie weit (m), und ob sie im Wasser landet.
func fly(reach: float, wet: bool) -> void:
	phase = Phase.FLIGHT
	flight = 0.0
	_wet = wet
	_flight_s = lerpf(FLIGHT_S.x, FLIGHT_S.y, clampf(inverse_lerp(REACH.x, REACH.y, reach), 0.0, 1.0))


static func reach_of(swing: float) -> float:
	return lerpf(REACH.x, REACH.y, clampf(swing, 0.0, 1.0))


## Vom Host: Das beißt in so vielen Sekunden.
func expect(what: FishData, weight: float, seconds: float, start_seed: int) -> void:
	if phase != Phase.WAIT and phase != Phase.FLIGHT:
		return
	fish = what
	kg = weight
	_seed = start_seed
	_rng.seed = start_seed
	_wait = maxf(seconds, 0.6)
	_plan_nibbles()


func _plan_nibbles() -> void:
	_nibbles.clear()
	var n := _rng.randi_range(0, 3) if not fish.junk else 0
	for i in n:
		_nibbles.append(_wait * _rng.randf_range(0.25, 0.9))
	_nibbles.sort()


## held: Taste unten. lean: Rute zur Seite (−1 bis 1). reach: Abstand zur Pose (m). net: Kescher gedrückt.
func step(dt: float, held: bool, lean := 0.0, reach := 10.0, net := false) -> Array[StringName]:
	var out: Array[StringName] = []
	var press := held and not _down
	_down = held
	_t += dt
	match phase:
		Phase.READY:
			if press:
				phase = Phase.WINDUP
				power = 0.0
				out.append(&"windup")
		Phase.WINDUP:
			if held:
				power = minf(power + dt / WINDUP_S, 1.0)
			else:
				out.append(&"cast")          # RodHand ruft daraufhin fly()
		Phase.FLIGHT:
			flight += dt / _flight_s
			if flight >= 1.0:
				flight = 1.0
				_held = 0.0
				if _wet:
					phase = Phase.WAIT
					out.append(&"plop")
				else:
					stop()
					out.append(&"dry")
		Phase.WAIT:
			_step_wait(dt, held, press, reach, out)
		Phase.BITE:
			dip = minf(dip + dt * 9.0, 1.0)
			bite_left -= dt
			if press:
				phase = Phase.FIGHT
				fight = FishFight.new(fish, reach, _seed)
				out.append(&"hooked")
			elif bite_left <= 0.0:
				stop()
				out.append(&"missed")
		Phase.FIGHT:
			fight.step(dt, held, lean)
			if fight.ran:
				out.append(&"run")
			match fight.result:
				FishFight.Result.LANDED:
					if fish.needs_net:
						phase = Phase.NET
						net_left = NET_S
						calm = false
						_calm_t = _rng.randf_range(THRASH.x, THRASH.y)
						out.append(&"net")
					else:
						out.append(&"landed")
				FishFight.Result.SNAPPED:
					out.append(&"snap")
				FishFight.Result.SLIPPED:
					out.append(&"slip")
		Phase.NET:
			_step_net(dt, net, out)
	return out


func _step_wait(dt: float, held: bool, press: bool, reach: float, out: Array[StringName]) -> void:
	_wait -= dt
	_nibble = maxf(_nibble - dt, 0.0)
	dip = 0.45 * sin(_nibble / NIBBLE_S * PI)
	if not _nibbles.is_empty() and _wait <= _nibbles[-1] and _wait > 0.0:
		_nibbles.pop_back()
		_nibble = NIBBLE_S
		out.append(&"nibble")
	if press and _nibble > 0.0:
		_wait += 3.0                      # zu früh: Er kommt wieder, aber später
		_nibble = 0.0
		_held = -INF
		out.append(&"early")
	_held = _held + dt if held else 0.0
	if _held > REEL_IN_S or reach > TOO_FAR:
		stop()
		out.append(&"reeled" if reach <= TOO_FAR else &"far")
	elif _wait <= 0.0:
		phase = Phase.BITE
		bite_left = fish.bite_s
		out.append(&"bite")


## Großer Fisch am Boot: Wer ihn allein keschert, muss einen ruhigen Augenblick erwischen.
func _step_net(dt: float, net: bool, out: Array[StringName]) -> void:
	net_left -= dt
	_calm_t -= dt
	if _calm_t <= 0.0:
		calm = not calm
		var span := CALM if calm else THRASH
		_calm_t = _rng.randf_range(span.x, span.y)
		out.append(&"calm" if calm else &"thrash")
	if net and calm:
		out.append(&"landed")
	elif net or net_left <= 0.0:
		phase = Phase.FIGHT
		fight.escape_net()
		out.append(&"net_miss")
		out.append(&"run")


## Jemand anderes hält den Kescher: klappt immer.
func help_net() -> bool:
	if phase != Phase.NET:
		return false
	helped = true
	return true
