class_name Footprint
extends RefCounted
## Fußabdruck eines Standorts: Lärm, Wärme und Strom ergeben einen versteckten Wert,
## den die Nachbarn spüren. Er folgt der Belastung langsam (steigt in etwa einem halben
## Spieltag, sinkt in anderthalb). Ab Schwellen reagieren die Anwohner in Stufen:
## 0 ruhig, 1 Zettel an der Tür, 2 Schilder im Garten, 3 Protest am Gehweg.
## Gegenmaßnahme: ein gesponsertes Straßenfest bringt Wohlwollen, das über Tage verfliegt.
## Wird wegen der Spieler ein Viertel dunkel (ValleyGrid), kommt Ärger dazu, der über Tage verraucht.
## Einzige Folge für die Firma: Unbeliebte warten am Umspannwerk länger auf mehr Anschluss.

const STAGES := 3
## Schwellen des wirksamen Werts (Fußabdruck minus Wohlwollen) für Stufe 1, 2 und 3
const THRESHOLDS: Array[float] = [0.3, 0.55, 0.8]
## So weit muss der Wert unter die Schwelle fallen, bis die Stufe wieder sinkt
const HYSTERESIS := 0.08
## Zeitkonstanten (Spielstunden): Ärger baut sich schneller auf als ab
const RISE_H := 12.0
const FALL_H := 36.0

## Lärm: je Lüfter und je Klimagerät ohne eigenen Wert (Frostbyte, CoolKing) und je kW Serverlast
const NOISE_FAN := 0.12
const NOISE_AC := 0.18
const NOISE_PER_KW := 0.08
## Verstärkung bei offenem Tor und nachts
const DOOR_NOISE := 1.6
const NIGHT_NOISE := 1.4
const NIGHT_FROM := 22.0
const NIGHT_TO := 7.0
## Strom und Abwärme: Bezugsgröße, wächst mit der Wurzel (große Hallen summen nicht linear lauter)
const POWER_REF_KW := 8.0
const NOISE_WEIGHT := 0.6
const POWER_WEIGHT := 0.4

## Straßenfest: so viel Wohlwollen, so lange hält es (linear), so oft geht es
const GOODWILL := 0.35
const GOODWILL_H := 72.0
const PARTY_COOLDOWN_H := 24.0

## Ärger über einen Stromausfall: verfliegt linear in dieser Zeit (voller Wert 1)
const ANGER_H := 48.0

## Wie empfindlich die Nachbarschaft ist (Garage im Wohngebiet 1, Gewerbegebiet deutlich weniger)
var sensitivity := 1.0
var score := 0.0
var goodwill := 0.0
var anger := 0.0
var stage := 0
## Zuletzt berechnete Belastung und ihr Lärmanteil (für Anzeigen)
var pressure := 0.0
var noise := 0.0
## Ab dieser Spielzeit (time_h) geht wieder ein Straßenfest
var party_ready_h := 0.0


func _init(sens := 1.0) -> void:
	sensitivity = sens


static func is_night(hour: float) -> bool:
	return hour >= NIGHT_FROM or hour < NIGHT_TO


## Lärm aus den Eingaben {"device_noise" (Summe der Geräte; sonst zählen "fans" und "acs"),
## "it_kw", "door_open", "hour"} (ohne Empfindlichkeit).
static func noise_of(inputs: Dictionary) -> float:
	var n := float(inputs.get("device_noise", NOISE_FAN * int(inputs.get("fans", 0)) + NOISE_AC * int(inputs.get("acs", 0)))) \
		+ NOISE_PER_KW * maxf(0.0, float(inputs.get("it_kw", 0.0)))
	if bool(inputs.get("door_open", false)):
		n *= DOOR_NOISE
	if is_night(float(inputs.get("hour", 12.0))):
		n *= NIGHT_NOISE
	return n


## Belastung der Nachbarschaft aus Lärm und Stromverbrauch ("power_kw").
func pressure_of(inputs: Dictionary) -> float:
	var power := sqrt(maxf(0.0, float(inputs.get("power_kw", 0.0))) / POWER_REF_KW)
	return (NOISE_WEIGHT * noise_of(inputs) + POWER_WEIGHT * power) * sensitivity


## Ein Schritt über dt Spielstunden. Gibt true zurück, wenn sich die Stufe geändert hat.
func step(dt: float, inputs: Dictionary) -> bool:
	noise = noise_of(inputs) * sensitivity
	pressure = pressure_of(inputs)
	var tau := RISE_H if pressure > score else FALL_H
	score += (pressure - score) * (1.0 - exp(-dt / tau))
	goodwill = maxf(0.0, goodwill - GOODWILL / GOODWILL_H * dt)
	anger = maxf(0.0, anger - dt / ANGER_H)
	return _update_stage()


## Wert, nach dem die Anwohner reagieren
func effective() -> float:
	return score + anger - goodwill


## Zustimmung der Nachbarschaft 0..1 (1 = alle finden euch toll)
func acceptance() -> float:
	return clampf(1.0 - effective(), 0.0, 1.0)


## Ein Stromausfall geht auf eure Kappe: sofort Ärger dieser Höhe. true, wenn sich die Stufe ändert.
func upset(amount: float) -> bool:
	anger = maxf(anger, amount)
	return _update_stage()


## Ein bisschen Wohlwollen obendrauf (Dank für Strom oder einen Gefallen); mehr als ein Straßenfest wird es nicht.
func please(amount: float) -> bool:
	goodwill = maxf(goodwill, minf(goodwill + amount, GOODWILL))
	return _update_stage()


func can_party(time_h: float) -> bool:
	return time_h >= party_ready_h


## Straßenfest gesponsert: Wohlwollen auffrischen. false, solange das letzte zu frisch ist.
func sponsor_party(time_h: float) -> bool:
	if not can_party(time_h):
		return false
	goodwill = GOODWILL
	party_ready_h = time_h + PARTY_COOLDOWN_H
	_update_stage()
	return true


## Stufe direkt setzen (Debug: --footprint); der Wert springt mit, damit sie hält.
func force_stage(s: int) -> void:
	stage = clampi(s, 0, STAGES)
	goodwill = 0.0
	anger = 0.0
	score = THRESHOLDS[stage - 1] + 0.05 if stage > 0 else 0.0


func _update_stage() -> bool:
	var e := effective()
	var s := stage
	while s < STAGES and e >= THRESHOLDS[s]:
		s += 1
	while s > 0 and e < THRESHOLDS[s - 1] - HYSTERESIS:
		s -= 1
	if s == stage:
		return false
	stage = s
	return true


func to_dict() -> Dictionary:
	return {"score": score, "goodwill": goodwill, "anger": anger, "stage": stage, "pressure": pressure, "noise": noise,
		"party_ready_h": party_ready_h}


func load_dict(d: Dictionary) -> void:
	score = float(d.get("score", 0.0))
	goodwill = float(d.get("goodwill", 0.0))
	anger = float(d.get("anger", 0.0))
	stage = clampi(int(d.get("stage", 0)), 0, STAGES)
	pressure = float(d.get("pressure", 0.0))
	noise = float(d.get("noise", 0.0))
	party_ready_h = float(d.get("party_ready_h", 0.0))
