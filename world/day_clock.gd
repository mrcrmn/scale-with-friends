class_name DayClock
extends RefCounted
## Spieluhr ohne Nodes: Stunden 0–24, ein Spieltag dauert minutes_per_day Echtzeit-Minuten.
## Der Host führt die Uhr, Gäste gleichen sich mit sync_to() an seine Zeit an.

const HOURS := 24.0
## Ab dieser Abweichung (in Stunden) springt die Uhr, darunter wird weich angeglichen.
const SNAP_HOURS := 0.25
## Anteil der Abweichung, der pro Abgleich korrigiert wird.
const NUDGE := 0.5
const DAWN := 5.5
const DUSK := 21.5

var hours: float = 9.0
var minutes_per_day: float = 20.0
var running: bool = true
var day: int = 1


func _init(start_hours: float = 9.0, day_minutes: float = 20.0) -> void:
	hours = fposmod(start_hours, HOURS)
	minutes_per_day = day_minutes


## Spielstunden pro Echtzeit-Sekunde.
func rate() -> float:
	if minutes_per_day <= 0.0:
		return 0.0
	return HOURS / (minutes_per_day * 60.0)


func advance(dt: float) -> void:
	if not running:
		return
	var h := hours + dt * rate()
	while h >= HOURS:
		h -= HOURS
		day += 1
	hours = h


## Rückt um Spielstunden vor (für die Simulation, unabhängig von der Echtzeit).
func advance_hours(h: float) -> void:
	if not running or h <= 0.0:
		return
	var t := hours + h
	while t >= HOURS:
		t -= HOURS
		day += 1
	hours = t


## Spielstunden seit Mitternacht von Tag 1.
func total_hours() -> float:
	return (day - 1) * HOURS + hours


## Kürzester Weg von a nach b auf dem 24-Stunden-Kreis (−12 bis +12).
static func wrapped_delta(a: float, b: float) -> float:
	return fposmod(b - a + HOURS * 0.5, HOURS) - HOURS * 0.5


## Gleicht an die Zeit des Hosts an. Gibt true zurück, wenn gesprungen wurde.
func sync_to(remote_hours: float, remote_day: int = -1) -> bool:
	if remote_day >= 0:
		day = remote_day
	var d := wrapped_delta(hours, remote_hours)
	if absf(d) > SNAP_HOURS:
		hours = fposmod(remote_hours, HOURS)
		return true
	hours = fposmod(hours + d * NUDGE, HOURS)
	return false


func is_night() -> bool:
	return hours < DAWN or hours >= DUSK


## Uhrzeit als „HH:MM“.
func clock_text() -> String:
	var total := int(floor(hours * 60.0)) % 1440
	return "%02d:%02d" % [total / 60, total % 60]
