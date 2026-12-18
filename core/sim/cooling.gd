class_name Cooling
extends RefCounted
## Wärmebilanz eines Raums (Garage, Halle): Abwärme der Technik gegen Wände, offenes Tor, Ventilatoren und Klima.
## Die Raumtemperatur läuft exponentiell auf ihr Gleichgewicht zu (stabil bei großen Schritten).

## Wärmeleitwerte in kW pro Kelvin Temperaturunterschied nach draußen
const K_WALLS := 0.08
const K_DOOR := 0.35
const K_FAN_OPEN := 0.25    ## je Ventilator bei offenem Tor
const K_FAN_CLOSED := 0.04  ## je Ventilator bei geschlossenem Tor (wälzt nur um)
const MAX_FANS := 2         ## mehr Ventilatoren bringen nichts mehr
## Wärmekapazität des Raums in kWh pro Kelvin (Zeitkonstante = Kapazität / Leitwert)
const HEAT_CAPACITY := 0.35
## Billiges Split-Klimagerät ohne Inverter: Der Kompressor läuft ganz oder gar nicht
## und zieht dabei immer die volle Leistung (deshalb wirft er neben dem Server die Sicherung).
const AC_COOL_KW := 3.5
const AC_POWER_KW := 1.0
const AC_TARGET := 24.0
## Schalthysterese um AC_TARGET: an ab +HYST, aus ab −HYST
const AC_HYST := 1.0
const FAN_POWER_KW := 0.05
## Ab hier drosseln die GPUs, bei THROTTLE_FULL laufen sie mit THROTTLE_MIN
const THROTTLE_START := 30.0
const THROTTLE_FULL := 40.0
const THROTTLE_MIN := 0.5
## Notabschaltung und Wiederanlauf
const CRITICAL := 45.0
const RECOVER := 40.0

## Werte dieses Raums (Garage = Konstanten, die Halle setzt eigene)
var k_walls := K_WALLS
var k_door := K_DOOR
var heat_capacity := HEAT_CAPACITY

var temp := 20.0
var door_open := false
## Laufende (mit Strom versorgte) Ventilatoren und Klimageräte, setzt die Simulation
var fans := 0
var ac_units := 0
## Auslastung der Klimageräte 0–1 aus dem letzten Schritt (für den Stromverbrauch)
var ac_load := 0.0
## Kompressor läuft gerade
var ac_on := false
var critical := false
var outside := 18.0


## Außentemperatur: Tiefpunkt um 5 Uhr, Höchstwert um 17 Uhr; offset für Wetter.
static func outside_temp(hour: float, offset := 0.0) -> float:
	return 18.0 - 6.0 * cos(TAU * (hour - 5.0) / 24.0) + offset


## Wärmeleitwert nach draußen in kW/K.
func conductance() -> float:
	var n := mini(fans, MAX_FANS)
	if door_open:
		return k_walls + k_door + K_FAN_OPEN * n
	return k_walls + K_FAN_CLOSED * n


## Rückt die Raumtemperatur vor. heat_kw ist die Abwärme im Raum (Technik und Ventilatoren).
func step(dt_h: float, heat_kw: float, outside_c: float) -> void:
	outside = outside_c
	var k := conductance()
	var q_ac := 0.0
	var cap := AC_COOL_KW * ac_units
	if cap > 0.0:
		if temp >= AC_TARGET + AC_HYST:
			ac_on = true
		elif temp <= AC_TARGET - AC_HYST:
			ac_on = false
		q_ac = cap if ac_on else 0.0
	else:
		ac_on = false
	ac_load = 1.0 if ac_on else 0.0
	var t_eq := outside_c + (heat_kw - q_ac) / k
	temp = t_eq + (temp - t_eq) * exp(-k * dt_h / heat_capacity)
	if not critical and temp >= CRITICAL:
		critical = true
	elif critical and temp <= RECOVER:
		critical = false


## Gleichgewichtstemperatur bei gegebener Abwärme (für Anzeigen und Tests).
func equilibrium(heat_kw: float, outside_c: float) -> float:
	return outside_c + heat_kw / conductance()


## Leistungsfaktor der GPUs wegen Hitze (1 = volle Leistung, 0 = Notabschaltung).
func throttle_factor() -> float:
	if critical:
		return 0.0
	if temp <= THROTTLE_START:
		return 1.0
	var f := clampf((temp - THROTTLE_START) / (THROTTLE_FULL - THROTTLE_START), 0.0, 1.0)
	return lerpf(1.0, THROTTLE_MIN, f)


func is_throttling() -> bool:
	return throttle_factor() < 0.999


## Stromaufnahme der Kühlung in kW.
func power_kw() -> float:
	return FAN_POWER_KW * fans + AC_POWER_KW * ac_units * ac_load


## Power Usage Effectiveness: Gesamtstrom durch IT-Strom (1,0 ideal).
static func pue(it_kw: float, cooling_kw: float) -> float:
	if it_kw <= 0.001:
		return 1.0
	return (it_kw + cooling_kw) / it_kw


func to_dict() -> Dictionary:
	return {"temp": temp, "door_open": door_open, "critical": critical, "ac_load": ac_load}


func load_dict(d: Dictionary) -> void:
	temp = float(d.get("temp", temp))
	door_open = bool(d.get("door_open", door_open))
	critical = bool(d.get("critical", critical))
	ac_load = float(d.get("ac_load", ac_load))
