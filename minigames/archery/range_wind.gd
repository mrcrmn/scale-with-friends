class_name RangeWind
extends RefCounted
## Wind am Bogenplatz: je Runde eine Grundrichtung vom Host, dazu Böen, die nur von der Uhr des Spiels
## abhängen. So zeigt die Fahne auf jedem Rechner dasselbe, und der Host kennt den Wind jedes Schusses.
## x = quer (+ nach rechts), y = entlang der Bahn (+ dem Schützen entgegen), in m/s.

const CALM := 0.6
const STRONG := 6.0
const GUST := 0.45             ## Böen verändern die Stärke um diesen Anteil
const TURN := 0.3              ## und drehen sie um so viel (Bogenmaß)

## Stelle für das Wetter: liefert den Grundwind der nächsten Runde als Vector2. Leer = gewürfelt.
var source := Callable()
var base := Vector2.ZERO
var salt := 0


## Neue Runde: Wind aus dem Wetter, sonst gewürfelt. Von Runde zu Runde weht es kräftiger.
func roll(rng: RandomNumberGenerator, round_no: int) -> void:
	salt = rng.randi() & 0xffff
	if source.is_valid():
		base = (source.call() as Vector2).limit_length(STRONG)
		return
	var most := lerpf(2.0, STRONG, clampf(float(round_no) / ArcheryRound.ROUNDS, 0.0, 1.0))
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	base = Vector2(side * rng.randf_range(CALM, most), rng.randf_range(-0.35, 0.35) * most)


func at(clock: float) -> Vector2:
	var strength := 1.0 + GUST * _wave(clock * 0.55, 0.0)
	return (base * strength).rotated(TURN * _wave(clock * 0.31, 7.0))


## Ruhige Welle zwischen −1 und 1.
func _wave(t: float, shift: float) -> float:
	var s := float(salt) * 0.01 + shift
	return (sin(t + s) + sin(t * 2.17 + s * 1.7) * 0.6) / 1.6


func to_dict() -> Dictionary:
	return {"base": base, "salt": salt}


func apply_dict(d: Dictionary) -> void:
	var b: Variant = d.get("base")
	base = (b as Vector2).limit_length(STRONG) if b is Vector2 and (b as Vector2).is_finite() else Vector2.ZERO
	salt = int(d.get("salt", 0))
