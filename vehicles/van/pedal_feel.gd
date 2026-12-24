class_name PedalFeel
extends RefCounted
## Was der Fahrer in L2 und R2 spürt, ohne Nodes. Das Gas geht leicht und hat kurz vor dem Ende eine Kante: Wer
## sie durchdrückt, tritt den Kickdown (Gearbox.KICK_PEDAL liegt genau dahinter). Die Bremse wird zum Ende hin
## härter. Am Begrenzer und im Burnout rattert das Gas. Das ABS spürt man nur bei einer Vollbremsung auf rutschigem
## Boden (Schotter, Erde, Gras, Sand); auf trockenem Asphalt regelt es unbemerkt.
## Die Wege stammen aus Marcos Demo „Auto“; Effekte wie in TriggerModes, für TriggerFeel.want().

## Widerstand 0–1 je Zehntel des Wegs
const GAS: Array[float] = [0.0, 0.12, 0.12, 0.12, 0.12, 0.25, 0.25, 0.25, 0.9, 0.35]
const GAS_BACK: Array[float] = [0.0, 0.12, 0.12, 0.12, 0.12, 0.25, 0.25, 0.25, 0.35, 0.35]   ## rückwärts gibt es keinen Kickdown
const BRAKE: Array[float] = [0.0, 0.12, 0.18, 0.27, 0.36, 0.45, 0.54, 0.62, 0.71, 0.8]
## Rattern: [ab diesem Weg, Stärke, Tempo]
const LIMITER := [0.1, 0.75, 0.2]
const ABS := [0.2, 0.55, 0.1]
const ABS_PEDAL := 0.9           ## so weit muss die Bremse durchgetreten sein
const SLIPPERY := 0.8            ## Grip darunter ist rutschig (Schotter 0,78, Erde 0,74, Asphalt um 1,05)
const KICK := [0.1, 1.0, 0.3]
const KICK_S := 0.18             ## so lange schlägt der Trigger beim Zurückschalten
const RATTLE_S := 0.15           ## Begrenzer und ABS flackern, das Rattern überbrückt die Lücken

var gas := _zones(GAS)           ## Effekt für das Pedal, das gerade beschleunigt
var brake := _zones(BRAKE)       ## und für das andere
var _gear := 1
var _kick := 0.0
var _limiter := 0.0
var _abs := 0.0


## Ein Physikschritt. pedal: Gas 0–1, limited: Begrenzer oder Burnout, sliding: das ABS regelt.
## Rückgabe: Stoß für Rumble.play() als [schwach, stark, Sekunden], leer = keiner
func step(dt: float, gear: int, pedal: float, limited: bool, sliding: bool) -> Array:
	_kick = maxf(_kick - dt, 0.0)
	_limiter = RATTLE_S if limited and pedal > 0.1 else maxf(_limiter - dt, 0.0)
	_abs = RATTLE_S if sliding else maxf(_abs - dt, 0.0)
	var bump := []
	if gear > 0 and _gear > 0 and gear != _gear:
		if gear < _gear and pedal > Gearbox.KICK_PEDAL:
			_kick = KICK_S
			bump = [0.5, 0.8, KICK_S]
		elif gear > _gear and pedal > 0.3:
			bump = [0.15, 0.35 * pedal, 0.07]
	_gear = gear
	if _kick > 0.0:
		gas = _rattle(KICK)
	elif _limiter > 0.0:
		gas = _rattle(LIMITER)
	else:
		gas = _zones(GAS if gear > 0 else GAS_BACK)
	brake = _rattle(ABS) if _abs > 0.0 else _zones(BRAKE)
	return bump


## Spürt der Fahrer das ABS, das an einem Rad mit diesem Grip gerade regelt?
static func felt(pedal: float, grip: float) -> bool:
	return pedal >= ABS_PEDAL and grip < SLIPPERY


static func _zones(way: Array[float]) -> Dictionary:
	return {"kind": TriggerModes.Kind.ZONES, "values": PackedFloat32Array(way)}


static func _rattle(how: Array) -> Dictionary:
	return {"kind": TriggerModes.Kind.VIBRATE, "values": PackedFloat32Array(how)}
