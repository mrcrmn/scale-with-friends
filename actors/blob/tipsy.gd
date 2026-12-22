class_name Tipsy
extends RefCounted
## Rausch ohne Szene: Schlucke gehen erst in den Magen und wirken mit Verzögerung, der Pegel sinkt
## langsam wieder. Daraus folgen Stufe, Schlingern beim Laufen, träge Lenkung und Zittern beim Zielen.
## Der eigene Blob trinkt mit start_sip(); Mitspieler bekommen nur die Stufe aus dem Netz (follow).

enum Stage { SOBER, BUZZED, TIPSY, WASTED }

const LIMITS: Array[float] = [0.2, 0.5, 0.8]   ## ab hier beginnt die nächste Stufe
const HOLD := 0.04              ## so weit muss der Pegel unter die Grenze, bis die Stufe wieder fällt
const BLACKOUT_AT := 1.0
const BLACKOUT_REST := 0.45     ## Pegel nach dem Filmriss
const BLACKOUT_TIME := 4.5      ## s dunkler Bildschirm
const ABSORB_TIME := 20.0       ## s, bis ein Bier ganz wirkt
const BEER := 0.25              ## Pegel durch ein Bier
const SOBER_TIME := 360.0       ## s von voll bis nüchtern
const WATER_TIME := 60.0        ## s doppelter Abbau nach einem Glas Wasser
const SIP_TIME := 1.15
const SWALLOW_AT := 0.62        ## s nach dem Ansetzen: ab hier zählt der Schluck
const EASE := 0.7               ## Stufen je Sekunde, mit denen sich die Wirkung ändert

# Wirkung je Stufe, dazwischen fließend
const STAGGER: Array[float] = [0.0, 6.0, 18.0, 35.0]     ## Grad Schlingern beim Laufen
const LURCH: Array[float] = [0.0, 0.04, 0.14, 0.3]       ## Tempo schwankt um diesen Anteil
const LAG: Array[float] = [0.0, 0.08, 0.18, 0.3]         ## s, die das Lenkrad nachhängt
const PULL: Array[float] = [0.0, 0.05, 0.16, 0.3]        ## Zug am Lenkrad, voll gegenlenken gewinnt immer
const AIM: Array[float] = [1.0, 0.6, 1.9, 3.6]           ## Zittern beim Zielen, nüchtern = 1 („The Peak“)
const ROLL: Array[float] = [0.0, 1.2, 3.6, 7.5]          ## Grad Kamerarollen
const STUMBLE_EVERY := 11.0     ## s Laufen in der letzten Stufe, im Schnitt bis zum Hinfallen
const HICCUP := Vector2(6.0, 14.0)

var level := 0.0                ## 0 nüchtern bis 1 Filmriss (nur beim eigenen Blob genau)
var stomach := 0.0              ## getrunken, wirkt aber noch nicht
var stage := Stage.SOBER
var power := 0.0                ## Stufe als fließende Zahl 0..3, danach richtet sich alles Sichtbare
var blackout := 0.0             ## s dunkler Bildschirm übrig
var rng := RandomNumberGenerator.new()
var _clock := 0.0
var _water := 0.0
var _sip := -1.0                ## s seit dem Ansetzen, −1 = trinkt nicht
var _swallowed := false
var _hiccup_in := 0.0
var _wheel: Array[Vector2] = [] ## letzte Lenkwünsche: (Zeit, Wert)
var _remote := false


func _init(start_seed := -1) -> void:
	if start_seed < 0:
		rng.randomize()
	else:
		rng.seed = start_seed
	_clock = rng.randf_range(0.0, 60.0)   # zwei Betrunkene schwanken nicht im Gleichtakt
	_hiccup_in = rng.randf_range(HICCUP.x, HICCUP.y)


# --- Trinken ------------------------------------------------------------------------------------

## Glas ansetzen. false, solange er noch am letzten Schluck ist oder gerade nichts mitbekommt.
func start_sip() -> bool:
	if _sip >= 0.0 or blackout > 0.0:
		return false
	_sip = 0.0
	_swallowed = false
	return true


## Hingefallen oder Glas weg: Was noch nicht geschluckt ist, zählt nicht.
func cancel_sip() -> void:
	_sip = -1.0


func sipping() -> bool:
	return _sip >= 0.0


## 0..1: wie weit das Glas am Mund ist.
func sip_pose() -> float:
	if _sip < 0.0:
		return 0.0
	return smoothstep(0.0, 0.3, _sip) * (1.0 - smoothstep(SIP_TIME - 0.3, SIP_TIME, _sip))


## Alkohol in den Magen (0,25 = ein Bier), wirkt über die nächsten Sekunden.
func drink(alcohol: float) -> void:
	stomach += maxf(alcohol, 0.0)


## Kaffee: sofort um so viel nüchterner.
func sober_up(amount: float) -> void:
	level = maxf(level - maxf(amount, 0.0), 0.0)


## Geschlafen: Was im Magen war, ist verdaut, und der Pegel um so viel gesunken.
func sleep_off(amount: float) -> void:
	level = maxf(level + stomach - maxf(amount, 0.0), 0.0)
	stomach = 0.0
	blackout = 0.0


## Wasser: Der Pegel sinkt für diese Zeit doppelt so schnell.
func water(seconds := WATER_TIME) -> void:
	_water = maxf(_water, seconds)


## Pegel sofort setzen (Startargument --drunk, Tests).
func set_stage(s: int) -> void:
	s = clampi(s, Stage.SOBER, Stage.WASTED)
	level = 0.0 if s == Stage.SOBER else LIMITS[s - 1] + 0.12
	stomach = 0.0
	stage = s as Stage
	power = s


# --- Ablauf -------------------------------------------------------------------------------------

## Ein Schritt. moving: Er läuft gerade selbst. Gibt zurück, was gerade passiert ist:
## &"sip" (geschluckt), &"stage" (Stufe gewechselt), &"hiccup", &"stumble", &"blackout".
func step(dt: float, moving := false) -> Array[StringName]:
	var out: Array[StringName] = []
	_clock += dt
	blackout = maxf(blackout - dt, 0.0)
	if _sip >= 0.0:
		_sip += dt
		if _sip >= SWALLOW_AT and not _swallowed:
			_swallowed = true
			out.append(&"sip")
		if _sip >= SIP_TIME:
			_sip = -1.0
	if not _remote:
		_digest(dt)
		if level >= BLACKOUT_AT:
			level = BLACKOUT_REST
			stomach = 0.0
			blackout = BLACKOUT_TIME
			cancel_sip()
			out.append(&"blackout")
		var now := _stage_for(level)
		if now != stage:
			stage = now
			out.append(&"stage")
		if stage == Stage.WASTED and moving and blackout <= 0.0 and rng.randf() < dt / STUMBLE_EVERY:
			out.append(&"stumble")
		if stage >= Stage.TIPSY:
			_hiccup_in -= dt
			if _hiccup_in <= 0.0:
				_hiccup_in = rng.randf_range(HICCUP.x, HICCUP.y)
				out.append(&"hiccup")
	power = move_toward(power, stage, EASE * dt)
	return out


## Mitspieler: Stufe aus dem Netz. Pegel und Zufall laufen nur bei ihm selbst.
func follow(s: int) -> void:
	_remote = true
	stage = clampi(s, Stage.SOBER, Stage.WASTED) as Stage


func _digest(dt: float) -> void:
	_water = maxf(_water - dt, 0.0)
	if stomach > 0.0:
		# Mehr im Magen wirkt schneller; solange Nachschub kommt, baut er nichts ab
		var flow := minf(maxf(BEER, stomach) / ABSORB_TIME * dt, stomach)
		stomach -= flow
		if stomach < 0.00001:
			stomach = 0.0
		level += flow
	else:
		level = maxf(level - dt / SOBER_TIME * (2.0 if _water > 0.0 else 1.0), 0.0)


func _stage_for(v: float) -> Stage:
	var s := 0
	for i in LIMITS.size():
		if v >= LIMITS[i] - (HOLD if stage > i else 0.0):
			s = i + 1
	return s as Stage


# --- Wirkung ------------------------------------------------------------------------------------

func sober() -> bool:
	return power <= 0.0


## Laufrichtung (Welt, Länge 0..1), wie er sie wirklich hinbekommt.
func walk(wish: Vector3) -> Vector3:
	return wish.rotated(Vector3.UP, stagger()) if power > 0.0 else wish


## Abweichung von der gewünschten Richtung (rad).
func stagger() -> float:
	return deg_to_rad(_mix(STAGGER)) * _wobble(1.15, 0.0)


## Tempofaktor: Er stolpert los und bremst wieder ab.
func pace() -> float:
	return 1.0 + _mix(LURCH) * (_wobble(1.7, 2.1) - 0.35)


## Lenkwunsch −1..1 → was am Lenkrad ankommt: verspätet und mit einem Zug zur Seite.
func steer(dt: float, wanted: float) -> float:
	if power <= 0.0:
		_wheel.clear()
		return wanted
	var now := (_wheel[-1].x if not _wheel.is_empty() else 0.0) + dt
	_wheel.append(Vector2(now, wanted))
	var at := now - _mix(LAG)
	while _wheel.size() > 1 and _wheel[1].x <= at:
		_wheel.pop_front()
	return clampf(_wheel[0].y + _mix(PULL) * _wobble(0.55, 4.0), -1.0, 1.0)


## Zittern beim Zielen: Versatz in Vielfachen der nüchternen Hand.
func aim_sway(t: float) -> Vector2:
	return Vector2(sin(t * 1.31) * 0.6 + sin(t * 2.93 + 1.0) * 0.4, sin(t * 1.77 + 2.0) * 0.6 + sin(t * 3.41) * 0.4) * _mix(AIM)


## Kamerarollen (rad), vor dem Regler „Drunk camera“.
func roll() -> float:
	return deg_to_rad(_mix(ROLL)) * _wobble(0.8, 1.3)


## Schwanken des Körpers −1..1 je Achse (für den Blob, den andere sehen).
func lean() -> Vector2:
	return Vector2(_wobble(0.95, 0.4), _wobble(0.7, 3.3)) * power / Stage.WASTED


func dizzy() -> bool:
	return stage >= Stage.TIPSY


func _mix(table: Array[float]) -> float:
	var i := clampi(int(power), 0, table.size() - 2)
	return lerpf(table[i], table[i + 1], clampf(power - i, 0.0, 1.0))


## Ruhiges Schwanken −1..1, das sich nicht hörbar wiederholt.
func _wobble(speed: float, phase: float) -> float:
	var t := _clock * speed + phase
	return sin(t) * 0.55 + sin(t * 1.73 + 1.1) * 0.3 + sin(t * 2.91 + 0.4) * 0.15
