class_name SleepLapse
extends RefCounted
## Der Zeitraffer einer Nacht: welche Spielstunde nach wie vielen echten Sekunden gezeigt wird. Host und
## Gäste rechnen dasselbe aus Beginn und Länge, deshalb läuft der Himmel überall gleich.

const FALL_ASLEEP := 1.3       ## s, bis die Augen zu sind; die Uhr steht so lange
const LENGTH := Vector2(5.0, 10.0)   ## s Zeitraffer für ein kurzes Nickerchen und für eine ganze Nacht
const LONGEST := DayClock.HOURS - SleepRoster.FROM + SleepRoster.UNTIL

var from := 0.0                ## Uhrzeit beim Einschlafen
var hours := 0.0               ## so viele Spielstunden bis zum Aufstehen
var t := 0.0                   ## echte Sekunden seit dem Einschlafen


func _init(hour: float) -> void:
	from = hour
	hours = SleepRoster.hours_left(hour)


## Echte Sekunden vom Einschlafen bis zum Morgen.
func length() -> float:
	return FALL_ASLEEP + lerpf(LENGTH.x, LENGTH.y, clampf(hours / LONGEST, 0.0, 1.0))


func step(delta: float) -> void:
	t = minf(t + delta, length())


## Anteil der Nacht, der jetzt vorbei sein soll: läuft sanft an und aus.
func share() -> float:
	var x := clampf((t - FALL_ASLEEP) / (length() - FALL_ASLEEP), 0.0, 1.0)
	return lerpf(x, smoothstep(0.0, 1.0, x), 0.75)


## Verschlafene Spielstunden bis jetzt.
func slept() -> float:
	return hours * share()


func hour() -> float:
	return fposmod(from + slept(), DayClock.HOURS)


func is_over() -> bool:
	return t >= length()


## So viele Takte der Simulation fehlen noch, wenn sie schon done Stunden dieser Nacht gerechnet hat.
func ticks_due(done: float, tick_h: float) -> int:
	return maxi(0, ceili((slept() - done) / tick_h - 0.0001)) if tick_h > 0.0 else 0
