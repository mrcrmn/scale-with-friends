class_name CoinMarket
extends RefCounted
## Kurs des Blobcoins und Ertrag beim Schürfen. Mining ist das Ventil für Rechenleistung, die gerade
## niemand braucht: weit weniger als bediente Nutzer bringen, aber mehr als eine leerlaufende Karte.
## Der Kurs pendelt um seinen Normalwert und springt ab und zu. Abends (teurer Strom) oder bei
## schwachem Kurs frisst der Strom den Ertrag auf, vor allem bei durstigen Karten.
## Eigener Zufall, damit das Schürfen den übrigen Spielablauf eines Seeds nicht verändert.

## Ertrag je CE-Stunde bei Normalkurs in Euro, vor GameSim.ECON_SCALE
const REWARD := 0.06
## Ab dieser eigenen Rechenleistung (CE) halbiert die gestiegene Schwierigkeit den Ertrag je CE
const DIFFICULTY_CE := 800.0
## Anzeigekurs bei Normalwert (€ je Coin)
const BASE_PRICE := 42.0
const PULL := 0.05       ## Zug zurück zum Normalwert je Stunde
const NOISE := 0.09      ## Schwankung je Stunde (logarithmisch)
const JUMP_CHANCE := 0.02
const JUMP := 0.45
const LIMIT := 1.1       ## Grenze des logarithmischen Kurses: rund ein Drittel bis das Dreifache
const HISTORY_H := 24

var rng := RandomNumberGenerator.new()
## Kurse der letzten Stunden als Faktor zum Normalwert, neuester zuletzt
var history: Array[float] = [1.0]
var _log := 0.0
var _acc := 0.0


func _init(seed_value := 1) -> void:
	rng.seed = hash("blobcoin%d" % seed_value)


## Faktor zum Normalkurs
func factor() -> float:
	return exp(_log)


func price() -> float:
	return BASE_PRICE * factor()


## Ertrag je Stunde (vor ECON_SCALE) für so viel Rechenleistung; je mehr, desto weniger bringt jede CE.
func income_per_hour(ce: float) -> float:
	var used := maxf(ce, 0.0)
	return REWARD * factor() * used * DIFFICULTY_CE / (DIFFICULTY_CE + used)


## Kursänderung gegenüber dem ältesten Wert im Verlauf (0,2 = 20 % mehr)
func trend() -> float:
	return factor() / history[0] - 1.0


## Lässt den Kurs laufen; gibt bei einem Sprung [{type: coin_jump, change}] zurück.
func step(dt_h: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	_acc += dt_h
	while _acc >= 1.0:
		_acc -= 1.0
		var before := factor()
		_log += -_log * PULL + rng.randfn(0.0, NOISE)
		var jump := rng.randf() < JUMP_CHANCE
		if jump:
			_log += JUMP * (1.0 if rng.randf() < 0.5 else -1.0)
		_log = clampf(_log, -LIMIT, LIMIT)
		history.append(factor())
		while history.size() > HISTORY_H:
			history.pop_front()
		if jump:
			evs.append({"type": &"coin_jump", "change": factor() / before - 1.0, "price": price()})
	return evs


func to_dict() -> Dictionary:
	return {"log": _log, "acc": _acc, "history": history.duplicate(), "rng_state": rng.state}


func load_dict(d: Dictionary) -> void:
	_log = clampf(float(d.get("log", 0.0)), -LIMIT, LIMIT)
	_acc = clampf(float(d.get("acc", 0.0)), 0.0, 1.0)
	rng.state = int(d.get("rng_state", rng.state))
	history.assign((d.get("history", []) as Array).map(func(v: Variant) -> float: return maxf(float(v), 0.01)))
	if history.is_empty():
		history = [factor()]
