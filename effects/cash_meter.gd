class_name CashMeter
extends RefCounted
## Geldanzeige, die mitzählt: Die gezeigte Zahl läuft dem Kontostand hinterher, und Einnahmen
## sammeln sich, bis sie ein paar Münzen wert sind. Große Einmalbeträge werfen sofort viele.

const COUNT_TIME := 0.7       ## s, bis die Anzeige fast am Ziel ist
const TRICKLE_GAP := 7.0      ## s zwischen zwei Münzwürfen aus laufenden Einnahmen
const BIG_SHARE := 0.04       ## Anteil am Konto, ab dem ein Betrag „groß“ ist …
const BIG_MIN := 1500.0       ## … mindestens aber so viel
const MAX_COINS := 24

var shown := 0.0
var _cash := 0.0
var _saved := 0.0             ## Einnahmen seit dem letzten Münzwurf
var _wait := TRICKLE_GAP
var _known := false


## Kontostand melden, jedes Bild. Gibt zurück, wie viele Münzen jetzt fliegen sollen.
func step(cash: float, dt: float) -> int:
	if not _known:
		_known = true
		_cash = cash
		shown = cash
		return 0
	var gain := cash - _cash
	_cash = cash
	shown = lerpf(shown, cash, 1.0 - exp(-dt * 4.0 / COUNT_TIME))
	if absf(shown - cash) < maxf(absf(cash) * 0.0005, 0.5):
		shown = cash
	_wait = maxf(_wait - dt, 0.0)
	if gain <= 0.0:
		return 0
	if gain >= maxf(absf(cash) * BIG_SHARE, BIG_MIN):
		_saved = 0.0
		_wait = TRICKLE_GAP
		return MAX_COINS
	_saved += gain
	if _wait > 0.0 or _saved < 1.0:
		return 0
	_wait = TRICKLE_GAP
	var coins := clampi(1 + int(log(_saved) / log(10.0)), 1, 5)
	_saved = 0.0
	return coins
