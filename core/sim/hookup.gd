class_name Hookup
extends RefCounted
## Netzanschluss eines Standorts in Ausbaustufen. Mehr Anschlussleistung bestellt man beim Umspannwerk:
## Sie kostet sofort Geld und kommt erst, wenn die Kabel liegen. Es läuft immer nur ein Ausbau.

## Stufen: {"kw": Anschlussleistung, "cost": €, "hours": Wartezeit in Spielstunden}; Stufe 0 gehört zum Bau
var steps: Array = []
var level := 0
## Fertig um diese Spielstunde; −1 = kein Ausbau bestellt
var ready_h := -1.0
var _ordered_h := 0.0


func _init(stages: Array = []) -> void:
	for s: Dictionary in stages:
		steps.append({"kw": float(s.get("kw", 0.0)), "cost": float(s.get("cost", 0.0)), "hours": float(s.get("hours", 0.0))})


## Hat der Standort überhaupt einen ausbaubaren Anschluss?
func exists() -> bool:
	return not steps.is_empty()


func kw() -> float:
	return float(steps[level].kw) if exists() else 0.0


func is_pending() -> bool:
	return ready_h >= 0.0


## Nächste Stufe; leer, wenn alles ausgebaut ist.
func next() -> Dictionary:
	return steps[level + 1] if level + 1 < steps.size() else {}


## Leer, wenn der Ausbau bestellt werden kann; sonst der Grund (englisch, für tr()).
func problem() -> String:
	if not exists():
		return "This site has no transformer"
	if is_pending():
		return "The crew is already digging"
	if next().is_empty():
		return "The substation has nothing bigger to give"
	return ""


## Bestellt die nächste Stufe. wait streckt oder kürzt die Wartezeit (beliebte Firmen warten kürzer).
func order(now: float, wait := 1.0) -> bool:
	if problem() != "":
		return false
	_ordered_h = now
	ready_h = now + float(next().hours) * maxf(wait, 0.1)
	return true


## Gibt true zurück, wenn der Ausbau in diesem Schritt fertig wurde.
func step(now: float) -> bool:
	if not is_pending() or now < ready_h:
		return false
	level += 1
	ready_h = -1.0
	return true


## Fortschritt des laufenden Ausbaus 0–1
func progress(now: float) -> float:
	if not is_pending():
		return 0.0
	return clampf((now - _ordered_h) / maxf(ready_h - _ordered_h, 0.001), 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"level": level, "ready_h": ready_h, "ordered_h": _ordered_h}


func load_dict(d: Dictionary) -> void:
	level = clampi(int(d.get("level", 0)), 0, maxi(steps.size() - 1, 0))
	ready_h = float(d.get("ready_h", -1.0))
	_ordered_h = float(d.get("ordered_h", 0.0))
	if next().is_empty():
		ready_h = -1.0
