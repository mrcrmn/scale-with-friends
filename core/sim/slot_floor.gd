class_name SlotFloor
extends RefCounted
## Automaten im Casino auf dem Host: Einsatz abbuchen, Walzen würfeln, Gewinn gutschreiben,
## sobald sie stehen (sonst verrät der Kontostand das Ergebnis). Je Automat läuft eine Drehung.
## Gespielt wird nur mit Geld, das da ist; Kredit nimmt der Automat nicht.

const MACHINES := 3
const SPIN_SECONDS := 2.9      ## echte Sekunden, bis alle Walzen stehen (SlotMachineVisual)
const CATEGORY := &"casino"
const TEXT := "The Lucky Token"

var rng := RandomNumberGenerator.new()
## Laufende Drehungen: Automat → {"left": s, "bet", "win" (Euro), "payout" (Einsätze)}
var running := {}
## Zuletzt gezeigte Walzen je Automat (für neu verbundene Mitspieler)
var stops := {}


func _init() -> void:
	rng.randomize()   # nicht aus dem Spielstand: Neu laden sagt den nächsten Gewinn nicht voraus


func is_free(machine: int) -> bool:
	return machine >= 0 and machine < MACHINES and not running.has(machine)


## Dreht. Ergebnis: {"ok", "reason"} bzw. {"ok", "machine", "bet", "stops", "payout"}
func play(machine: int, bet: int, ledger: Ledger, t: float) -> Dictionary:
	if machine < 0 or machine >= MACHINES or not SlotLogic.BETS.has(bet):
		return {"ok": false, "reason": "This machine does not take that bet"}
	if running.has(machine):
		return {"ok": false, "reason": "The reels are still spinning"}
	if ledger.cash < bet:
		return {"ok": false, "reason": "Cash only. The machine does not take credit"}
	ledger.book(-float(bet), CATEGORY, TEXT, t)
	var s := SlotLogic.roll(rng)
	var x := SlotLogic.payout(s)
	stops[machine] = s
	running[machine] = {"left": SPIN_SECONDS, "bet": bet, "win": float(bet * x), "payout": x}
	return {"ok": true, "machine": machine, "bet": bet, "stops": s, "payout": x}


## Echte Zeit vergeht. Gibt die Drehungen zurück, die gerade zu Ende sind (Gewinn ist gebucht).
func step(seconds: float, ledger: Ledger, t: float) -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	for m: int in running.keys():
		var r: Dictionary = running[m]
		r.left = float(r.left) - seconds
		if r.left > 0.0:
			continue
		running.erase(m)
		ledger.book(float(r.win), CATEGORY, TEXT, t)
		done.append({"machine": m, "bet": int(r.bet), "win": float(r.win), "payout": int(r.payout)})
	return done


func to_dict() -> Dictionary:
	return {"running": running.duplicate(true), "stops": stops.duplicate(true)}


func load_dict(d: Dictionary) -> void:
	running.clear()
	stops.clear()
	# Aus JSON kommen Schlüssel als Text und Zahlen als float
	for k: Variant in d.get("running", {}):
		var r: Dictionary = d.running[k]
		running[int(k)] = {"left": float(r.get("left", 0.0)), "bet": int(r.get("bet", 0)),
			"win": float(r.get("win", 0.0)), "payout": int(r.get("payout", 0))}
	for k: Variant in d.get("stops", {}):
		stops[int(k)] = PackedInt32Array(Array(d.stops[k]))
