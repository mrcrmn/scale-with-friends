class_name Rumble
extends RefCounted
## Vibration des Gamepads: nur wenn eins in der Hand liegt und der Regler in den Einstellungen es will.

## Merker für den Test: letzter Stoß als [schwach, stark, Sekunden]
static var last: Array = []


static func play(weak: float, strong: float, seconds: float) -> void:
	var dev := InputDevice.shared()
	var how := FxSettings.amount(&"rumble")
	if not dev.pad or how <= 0.0:
		return
	last = [clampf(weak * how, 0.0, 1.0), clampf(strong * how, 0.0, 1.0), seconds]
	Input.start_joy_vibration(dev.id, last[0], last[1], seconds)


## Kleiner Tick, wenn etwas einrastet
static func tick() -> void:
	play(0.35, 0.0, 0.05)


## Satter Schlag, wenn etwas sitzt
static func thump() -> void:
	play(0.4, 0.55, 0.12)


## Akkuschrauber: Das Pad surrt so lange, und der Trigger rattert unter dem Finger mit.
static func drill(seconds: float) -> void:
	play(0.55, 0.2, seconds)
	TriggerFeel.want("use", TriggerModes.effect(&"vibrate", 0.8, 0.1), seconds)


## Aufprall: amount wie beim Kamerawackeln, 0 bis 1
static func hit(amount: float) -> void:
	if amount >= 0.12:
		play(amount * 0.6, amount, 0.1 + amount * 0.25)
