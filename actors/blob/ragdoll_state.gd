class_name RagdollState
extends RefCounted
## Ablauf eines Ragdolls ohne Physik: wann der Blob zappeln darf und wann er wieder aufsteht.

enum Phase { OFF, FLOPPY, GETTING_UP }

const MIN_TIME := 0.9          ## so lange bleibt man mindestens liegen
const MAX_TIME := 6.0          ## spätestens dann steht man auf, auch wenn man noch rollt
const REST_SPEED := 0.7        ## m/s, darunter gilt der Körper als ruhig
const REST_TIME := 0.5         ## so lange ruhig, dann steht man von selbst auf
const GETUP_TIME := 0.4        ## Aufrichten dauert so lange
const WIGGLE_COOLDOWN := 0.55  ## Abstand zwischen zwei Zappel-Hüpfern
const FALL_SPEED := 11.0       ## m/s Aufprallgeschwindigkeit, ab der ein Sturz umwirft

var phase := Phase.OFF
var time := 0.0
var rest := 0.0
var getup := 0.0
var wiggle_cd := 0.0


func start() -> void:
	phase = Phase.FLOPPY
	time = 0.0
	rest = 0.0
	getup = 0.0
	wiggle_cd = 0.3


func active() -> bool:
	return phase != Phase.OFF


## Ein Schritt. speed = Geschwindigkeit des Rumpfs, wants_up = Spieler drückt Springen.
## Gibt true zurück, sobald der Blob in diesem Schritt fertig aufgestanden ist.
func step(dt: float, speed: float, wants_up := false) -> bool:
	match phase:
		Phase.FLOPPY:
			time += dt
			wiggle_cd = maxf(wiggle_cd - dt, 0.0)
			rest = rest + dt if speed < REST_SPEED else 0.0
			var settled := rest >= REST_TIME
			var asked := wants_up and speed < REST_SPEED * 3.0
			if time >= MAX_TIME or (time >= MIN_TIME and (settled or asked)):
				phase = Phase.GETTING_UP
				getup = 0.0
		Phase.GETTING_UP:
			getup += dt
			if getup >= GETUP_TIME:
				phase = Phase.OFF
				return true
	return false


## 0..1 während des Aufrichtens.
func getup_amount() -> float:
	if phase != Phase.GETTING_UP:
		return 0.0
	return clampf(getup / GETUP_TIME, 0.0, 1.0)


## Springen während des Liegens: erst zappeln, nach MIN_TIME aufstehen.
func can_wiggle() -> bool:
	return phase == Phase.FLOPPY and wiggle_cd <= 0.0 and time < MIN_TIME


func wiggled() -> void:
	wiggle_cd = WIGGLE_COOLDOWN


static func fall_knocks_over(impact_speed: float) -> bool:
	return impact_speed >= FALL_SPEED
