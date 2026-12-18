class_name MinigameInput
extends RefCounted
## Sammelt rohe Eingaben (Mausbewegung, Tasten) zwischen zwei Physikschritten und
## macht daraus das Eingabe-Dictionary der Minigame-Logik. Ohne Szene testbar.

## Mausgeschwindigkeit in Pixel pro Sekunde, die volle Korrektur (1,0) ergibt
const MOUSE_FULL := 700.0
## Wie schnell die Mauskorrektur abklingt, wenn die Maus stillsteht
const MOUSE_DECAY := 14.0

var _mouse := Vector2.ZERO      ## seit dem letzten Schritt gesammelte Pixel
var _smoothed := Vector2.ZERO
var _press := false
var _rotate := 0
var held := false               ## Haupttaste gehalten (schieben/absenken)
var keys := Vector2.ZERO        ## Tastatur: x rechts, y hoch (je -1..1)


func add_mouse(relative: Vector2) -> void:
	_mouse += relative


func press() -> void:
	_press = true


func rotate(direction: int) -> void:
	_rotate += signi(direction)


## Liefert die Eingabe für einen Schritt der Länge dt und leert die Sammler.
func take(dt: float) -> Dictionary:
	var speed := Vector2(_mouse.x, -_mouse.y) / maxf(dt, 0.0001) / MOUSE_FULL
	_mouse = Vector2.ZERO
	# Glätten, damit einzelne Mausereignisse pro Frame nicht zappeln
	_smoothed = _smoothed.lerp(speed, 1.0 - exp(-dt * MOUSE_DECAY))
	var move := (_smoothed + keys).clamp(-Vector2.ONE, Vector2.ONE)
	var d := MinigameLogic.input(move, 1.0 if held else 0.0, _press, clampi(_rotate, -1, 1))
	_press = false
	_rotate = 0
	return d
