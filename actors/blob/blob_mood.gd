class_name BlobMood
extends RefCounted
## Mimik eines Blobs ohne Szene: wählt aus der Lage eine Stimmung und gleitet weich zu ihrer
## Haltung (Lider, Brauen, Pupillen, Mund). Dazu Blinzeln. BlobModel stellt die Teile danach.

enum Mood { HAPPY, JOY, STRAIN, SCARED, DIZZY, ANGRY, SLEEP }

const FALL_SCARE := 7.0        ## m/s abwärts: ab hier erschrickt der Blob
const STRAIN_MIN := 0.08       ## Anstrengung beim Tragen, ab der er die Zähne zusammenbeißt
const JOY_SPEED := 1.15        ## Tempo im Verhältnis zum Gehen: Rennen macht Spaß
const BLINK_TIME := 0.13
const RATE := 14.0

## up/low: Lider 0 offen bis 1 zu; brow: Brauen heben (m); tilt: Brauen kippen
## (positiv = innen hoch, besorgt; negativ = innen tief, grimmig); pupil: Größe
const POSES := {
	Mood.HAPPY: {"mouth": &"MouthSmile", "up": 0.0, "low": 0.0, "brow": 0.0, "tilt": 0.0, "pupil": 1.0},
	Mood.JOY: {"mouth": &"MouthOpen", "up": 0.0, "low": 0.42, "brow": 0.018, "tilt": 0.12, "pupil": 1.08},
	Mood.STRAIN: {"mouth": &"MouthGrit", "up": 0.36, "low": 0.45, "brow": -0.016, "tilt": -0.38, "pupil": 0.92},
	Mood.SCARED: {"mouth": &"MouthOh", "up": 0.0, "low": 0.0, "brow": 0.034, "tilt": 0.34, "pupil": 0.7},
	Mood.DIZZY: {"mouth": &"MouthWavy", "up": 0.34, "low": 0.2, "brow": 0.012, "tilt": 0.3, "pupil": 0.85},
	Mood.ANGRY: {"mouth": &"MouthGrit", "up": 0.42, "low": 0.12, "brow": -0.022, "tilt": -0.55, "pupil": 0.9},
	Mood.SLEEP: {"mouth": &"MouthSmile", "up": 1.0, "low": 1.0, "brow": 0.006, "tilt": 0.16, "pupil": 1.0},
}

var mood := Mood.HAPPY
var up := 0.0
var low := 0.0
var brow := 0.0
var tilt := 0.0
var pupil := 1.0
var mouth := &"MouthSmile"
var pop := 1.0                 ## Mund: springt beim Wechsel kurz auf (Skalierung)
var _cheer := 0.0
var _blink := 2.0
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	_blink = _rng.randf_range(0.5, 4.0)


## Stimmung aus der Lage; die stärkste gewinnt.
static func mood_for(ragdoll: bool, fall_speed: float, strain: float, speed_ratio: float, cheering: bool, dizzy := false) -> Mood:
	if ragdoll:
		return Mood.DIZZY
	if fall_speed > FALL_SCARE:
		return Mood.SCARED
	if strain > STRAIN_MIN:
		return Mood.STRAIN
	if dizzy:
		return Mood.DIZZY
	if cheering or speed_ratio > JOY_SPEED:
		return Mood.JOY
	return Mood.HAPPY


## Für ein paar Sekunden freuen (neuer Hut, Absprung).
func cheer(seconds: float) -> void:
	_cheer = maxf(_cheer, seconds)


func cheering() -> bool:
	return _cheer > 0.0


## Lidschluss 0..1 des Blinzelns zu diesem Zeitpunkt.
func blink_amount() -> float:
	if _blink >= 0.0:
		return 0.0
	return sin(clampf(-_blink / BLINK_TIME, 0.0, 1.0) * PI)


func step(delta: float, want: Mood) -> void:
	mood = want
	_cheer = maxf(_cheer - delta, 0.0)
	var p: Dictionary = POSES[want]
	var k := 1.0 - exp(-RATE * delta)
	up = lerpf(up, p.up, k)
	low = lerpf(low, p.low, k)
	brow = lerpf(brow, p.brow, k)
	tilt = lerpf(tilt, p.tilt, k)
	pupil = lerpf(pupil, p.pupil, k)
	if mouth != p.mouth:
		mouth = p.mouth
		pop = 1.35
	pop = lerpf(pop, 1.0, k)
	_blink -= delta
	if _blink < -BLINK_TIME:
		# Ab und zu doppelt
		_blink = 0.09 if _rng.randf() < 0.18 else _rng.randf_range(1.6, 5.0)
