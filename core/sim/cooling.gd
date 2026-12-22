class_name Cooling
extends RefCounted
## Wärmebilanz eines Raums (Garage, Halle): Abwärme der Technik gegen Wände, offenes Tor, Ventilatoren und Klima.
## Die Raumtemperatur läuft exponentiell auf ihr Gleichgewicht zu (stabil bei großen Schritten).

## Wärmeleitwerte in kW pro Kelvin Temperaturunterschied nach draußen
const K_WALLS := 0.08
const K_DOOR := 0.35
const K_FAN_OPEN := 0.25    ## je Frostbyte-Ventilator bei offenem Tor
const K_FAN_CLOSED := 0.04  ## je Frostbyte-Ventilator bei geschlossenem Tor (wälzt nur um)
const MAX_FANS := 2         ## mehr Ventilatoren bringen nichts mehr, die stärksten zählen
## Wärmekapazität des Raums in kWh pro Kelvin (Zeitkonstante = Kapazität / Leitwert)
const HEAT_CAPACITY := 0.35
## Billiges Split-Klimagerät ohne Inverter: Der Kompressor läuft ganz oder gar nicht
## und zieht dabei immer die volle Leistung (deshalb wirft er neben dem Server die Sicherung).
## Geräte mit Inverter laufen genau so stark, dass der Raum auf AC_TARGET bleibt.
const AC_COOL_KW := 3.5
const AC_POWER_KW := 1.0
const AC_TARGET := 24.0
## Schalthysterese um AC_TARGET: an ab +HYST, aus ab −HYST
const AC_HYST := 1.0
const FAN_POWER_KW := 0.05
## Ruhestrom eines Klimageräts als Anteil der Volllast
const STANDBY := 0.05
## Werte der ersten beiden Geräte (Frostbyte, CoolKing). Sie gelten für jedes Gerät, von dem nur die
## Art bekannt ist (alte Spielstände, Tests). Alle anderen bringen ihre Werte mit (DeviceData).
const STANDARD := {
	&"fan": {"kind": &"fan", "cool_kw": 0.0, "power_kw": FAN_POWER_KW, "airflow": 1.0, "noise": Footprint.NOISE_FAN, "inverter": false},
	&"ac": {"kind": &"ac", "cool_kw": AC_COOL_KW, "power_kw": AC_POWER_KW, "airflow": 0.0, "noise": Footprint.NOISE_AC, "inverter": false},
}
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
## Laufende (mit Strom versorgte) Geräte mit ihren Werten wie in STANDARD, setzt die Simulation
var units: Array = []
## Anzahl der laufenden Ventilatoren und Klimageräte; beim Setzen sind es Standardgeräte
var fans: int:
	get: return _of_kind(&"fan").size()
	set(n): _set_standard(&"fan", n)
var ac_units: int:
	get: return _of_kind(&"ac").size()
	set(n): _set_standard(&"ac", n)
## Auslastung der Klimageräte 0–1 aus dem letzten Schritt (für den Stromverbrauch),
## ohne und mit Inverter
var ac_load := 0.0
var inverter_load := 0.0
## Kompressor läuft gerade
var ac_on := false
var critical := false
var outside := 18.0


## Außentemperatur: Tiefpunkt um 5 Uhr, Höchstwert um 17 Uhr; offset für Wetter.
static func outside_temp(hour: float, offset := 0.0) -> float:
	return 18.0 - 6.0 * cos(TAU * (hour - 5.0) / 24.0) + offset


func _of_kind(kind: StringName) -> Array:
	return units.filter(func(u: Dictionary) -> bool: return u.kind == kind)


func _set_standard(kind: StringName, count: int) -> void:
	units = units.filter(func(u: Dictionary) -> bool: return u.kind != kind)
	for i in count:
		units.append(STANDARD[kind])


## Luftbewegung im Raum in Frostbyte-Ventilatoren: die stärksten MAX_FANS zusammen.
func airflow() -> float:
	var flows := _of_kind(&"fan").map(func(u: Dictionary) -> float: return u.airflow)
	flows.sort()
	return flows.slice(-MAX_FANS).reduce(func(sum: float, f: float) -> float: return sum + f, 0.0)


## Kühlleistung der laufenden Klimageräte in kW, ohne oder mit Inverter.
func capacity(inverter: bool) -> float:
	var sum := 0.0
	for u: Dictionary in _of_kind(&"ac"):
		if bool(u.inverter) == inverter:
			sum += float(u.cool_kw)
	return sum


## Wärmeleitwert nach draußen in kW/K.
func conductance() -> float:
	if door_open:
		return k_walls + k_door + K_FAN_OPEN * airflow()
	return k_walls + K_FAN_CLOSED * airflow()


## Rückt die Raumtemperatur vor. heat_kw ist die Abwärme im Raum (Technik und Ventilatoren).
func step(dt_h: float, heat_kw: float, outside_c: float) -> void:
	outside = outside_c
	var k := conductance()
	var q_ac := 0.0
	var cap := capacity(false)
	if cap > 0.0:
		if temp >= AC_TARGET + AC_HYST:
			ac_on = true
		elif temp <= AC_TARGET - AC_HYST:
			ac_on = false
		q_ac = cap if ac_on else 0.0
	else:
		ac_on = false
	ac_load = 1.0 if ac_on else 0.0
	var fade := exp(-k * dt_h / heat_capacity)
	var cap_inverter := capacity(true)
	if cap_inverter > 0.0 and fade < 1.0:
		# So viel, dass der Raum am Ende des Schritts genau AC_TARGET hat (stabil bei jeder Schrittweite)
		var want := (AC_TARGET - temp * fade) / (1.0 - fade)
		inverter_load = clampf((heat_kw - q_ac - (want - outside_c) * k) / cap_inverter, 0.0, 1.0)
		q_ac += cap_inverter * inverter_load
	elif cap_inverter <= 0.0:
		inverter_load = 0.0
	var t_eq := outside_c + (heat_kw - q_ac) / k
	temp = t_eq + (temp - t_eq) * fade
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


## Auslastung eines Geräts 0–1 (Ventilatoren laufen immer voll).
func load_of(unit: Dictionary) -> float:
	if unit.kind != &"ac":
		return 1.0
	return inverter_load if unit.inverter else ac_load


## Was ein Gerät gerade aus der Steckdose zieht, in kW.
func draw_kw(unit: Dictionary) -> float:
	return float(unit.power_kw) * maxf(load_of(unit), STANDBY)


## Stromaufnahme der Kühlung in kW.
func power_kw() -> float:
	return units.reduce(func(sum: float, u: Dictionary) -> float: return sum + float(u.power_kw) * load_of(u), 0.0)


## Strom der Ventilatoren in kW: Er bleibt als Wärme im Raum.
func fan_heat_kw() -> float:
	return _of_kind(&"fan").reduce(func(sum: float, u: Dictionary) -> float: return sum + float(u.power_kw), 0.0)


## Lärm der laufenden Geräte (für Footprint).
func noise() -> float:
	return units.reduce(func(sum: float, u: Dictionary) -> float: return sum + float(u.noise), 0.0)


## Power Usage Effectiveness: Gesamtstrom durch IT-Strom (1,0 ideal).
static func pue(it_kw: float, cooling_kw: float) -> float:
	if it_kw <= 0.001:
		return 1.0
	return (it_kw + cooling_kw) / it_kw


func to_dict() -> Dictionary:
	return {"temp": temp, "door_open": door_open, "critical": critical, "ac_load": ac_load, "inverter_load": inverter_load}


func load_dict(d: Dictionary) -> void:
	temp = float(d.get("temp", temp))
	door_open = bool(d.get("door_open", door_open))
	critical = bool(d.get("critical", critical))
	ac_load = float(d.get("ac_load", ac_load))
	inverter_load = float(d.get("inverter_load", inverter_load))
