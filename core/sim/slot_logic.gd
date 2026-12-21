class_name SlotLogic
extends RefCounted
## Spielautomat ohne Szene: drei gleiche Walzen mit je zehn Bildern, dazu die Gewinntabelle.
## Alle 1000 Stellungen sind gleich wahrscheinlich und zahlen zusammen genau 990 Einsätze aus.
## Der Erwartungswert ist also exakt 0,99: Wer lange spielt, verliert langsam, wer Glück hat, nicht.

const REELS := 3
const UNICORN := &"unicorn"
const GPU := &"gpu"
const SERVER := &"server"
const COFFEE := &"coffee"
const FAN := &"fan"

## Bilder auf der Walze, Fach 0 bis 9 (so auch auf dem Modell, siehe tools/blender/build_casino.py)
const STRIP: Array[StringName] = [UNICORN, FAN, GPU, COFFEE, FAN, SERVER, GPU, FAN, COFFEE, SERVER]
## Auszahlung in Einsätzen (der Einsatz selbst ist weg): drei gleiche bzw. genau zwei gleiche
const TRIPLE := {UNICORN: 100, GPU: 30, SERVER: 12, COFFEE: 10, FAN: 5}
const PAIR := {UNICORN: 2, GPU: 1, FAN: 1}
const BETS: Array[int] = [10, 50, 200, 1000]


static func symbol(stop: int) -> StringName:
	return STRIP[posmod(stop, STRIP.size())]


## Zufällige Stellung der drei Walzen.
static func roll(rng: RandomNumberGenerator) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in REELS:
		out.append(rng.randi_range(0, STRIP.size() - 1))
	return out


## Gewinn in Einsätzen: 0 = nichts, 1 = Einsatz zurück.
static func payout(stops: PackedInt32Array) -> int:
	var a := symbol(stops[0])
	var b := symbol(stops[1])
	var c := symbol(stops[2])
	if a == b and b == c:
		return TRIPLE[a]
	if a == b or a == c:
		return PAIR.get(a, 0)
	if b == c:
		return PAIR.get(b, 0)
	return 0


## Erwartungswert über alle Stellungen (für Tests und das Schild am Automaten).
static func expected_value() -> float:
	var sum := 0
	var n := STRIP.size()
	for i in n:
		for j in n:
			for k in n:
				sum += payout(PackedInt32Array([i, j, k]))
	return float(sum) / float(n * n * n)
