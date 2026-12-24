class_name StackTower
extends RefCounted
## Der Turm von „Full Stack“, ohne Nodes: Lagen mit ihrem Versatz zum Teller, Schwerpunkt, Schwanken.
## Er fällt, sobald der Schwerpunkt aller Lagen über einer Fuge nicht mehr auf beiden Lagen dieser Fuge
## liegt. Schwanken schiebt ihn zusätzlich, um so mehr, je höher der Turm darüber ist.

const PERFECT := 0.055            ## m daneben: sitzt genau und beruhigt
const HOLD := 0.70                ## Anteil des Radius, über den der Schwerpunkt höchstens rückt
const MISS := 0.94                ## … und so weit darf eine Lage daneben liegen, sonst rutscht sie ab
const BASE := 0.0022              ## Schwanken eines geraden Turms (rad)
const CROOKED := 0.020            ## … dazu bei schiefem Turm
const CALM_S := 5.0               ## s, in denen sich ein Stoß legt
const STEADY_S := 1.3             ## … wenn jemand den Teller hält
const MOST := 0.09                ## mehr schwankt er nie (rad)
const PLATE_R := 0.5
const WHIP := 1.5                 ## Schwanken drückt den Schwerpunkt um so viel mehr hinaus, als es aussieht


class Layer:
	var kind: StackLayer
	var at := Vector2.ZERO        ## Mitte, bezogen auf den Teller
	var turn := 0.0


var layers: Array[Layer] = []
var amp := BASE                   ## Schwanken gerade (rad)
var time := 0.0                   ## Uhr des Schwankens


func clear() -> void:
	layers.clear()
	amp = BASE


func size() -> int:
	return layers.size()


func height() -> float:
	var h := 0.0
	for l in layers:
		h += l.kind.height
	return h


## Mitte der obersten Fläche (ohne Schwanken) und ihr Radius.
func top() -> Vector2:
	return layers.back().at if not layers.is_empty() else Vector2.ZERO


func top_radius() -> float:
	return (layers.back() as Layer).kind.radius if not layers.is_empty() else PLATE_R


func step(delta: float, steady := false) -> void:
	time += delta
	var rest := rest_amp() * (0.5 if steady else 1.0)
	amp = clampf(rest + (amp - rest) * exp(-delta / (STEADY_S if steady else CALM_S)), 0.0, MOST)


## Schwanken, das von allein bleibt.
func rest_amp() -> float:
	return BASE + CROOKED * minf(strain().ratio, 1.0) * clampf(size() / 18.0, 0.0, 1.6)


func kick(much: float) -> void:
	amp = minf(amp + much, MOST)


## Neigung zu einem Zeitpunkt (rad je Achse). Hohe Türme schwanken langsamer.
func sway_at(t: float) -> Vector2:
	return Vector2(sin(t * 2.3), 0.7 * sin(t * 1.9 + 1.3)) * amp


## So weit rückt die oberste Fläche gerade zur Seite (m).
func drift_at(t: float) -> Vector2:
	return sway_at(t) * height()


## Schlimmste Fuge: {"ratio" (1 = kippt), "index" (Lage über der Fuge), "way"}. extra: Schwanken in rad.
func strain(extra := 0.0) -> Dictionary:
	var worst := {"ratio": 0.0, "index": 0, "way": Vector2.ZERO}
	var mass := 0.0
	var sum := Vector2.ZERO
	var above := 0.0
	for i in range(layers.size() - 1, -1, -1):
		var l := layers[i]
		mass += l.kind.mass
		sum += l.at * l.kind.mass
		above += l.kind.height
		var com := sum / mass
		var push := extra * above * WHIP
		var off := maxf(((com - l.at).length() + push) / l.kind.radius, (com.length() + push) / PLATE_R if i == 0 else 0.0)
		var way := com - l.at if i == 0 else com - layers[i - 1].at
		if i > 0:
			off = maxf(off, (way.length() + push) / layers[i - 1].kind.radius)
		off /= HOLD
		if off > worst.ratio:
			worst = {"ratio": off, "index": i, "way": way}
	return worst


## Lage auflegen; rel = Mitte bezogen auf die Mitte der obersten. Ergebnis:
## {"kind": &"perfect"/&"ok"/&"miss"/&"fall", "at", "off", "index", "way"}. Bei „fall“ liegt die Lage
## schon auf dem Turm, der von index an umkippt.
func drop(kind: StackLayer, rel: Vector2, turn := 0.0) -> Dictionary:
	var off := rel.length()
	if off > top_radius() * MISS:
		kick(0.006)
		return {"kind": &"miss", "at": top() + rel, "off": off, "index": size(), "way": rel}
	var perfect := off <= PERFECT
	var l := Layer.new()
	l.kind = kind
	l.at = top() + (Vector2.ZERO if perfect else rel)
	l.turn = turn
	layers.append(l)
	if perfect:
		amp = maxf(amp * 0.6, BASE)
	else:
		kick(0.003 + 0.020 * off / kind.radius * clampf(size() / 10.0, 0.5, 2.0))
	amp *= kind.calm
	var s := strain(amp)
	if s.ratio >= 1.0:
		return {"kind": &"fall", "at": l.at, "off": off, "index": s.index, "way": s.way}
	return {"kind": &"perfect" if perfect else &"ok", "at": l.at, "off": off, "index": size() - 1, "way": rel}


## Kippt er bei dem jetzigen Schwanken? {} = nein
func falls() -> Dictionary:
	var s := strain(amp)
	return s if s.ratio >= 1.0 else {}


func to_dict() -> Dictionary:
	var list := []
	for l in layers:
		list.append([l.kind.id, l.at.x, l.at.y, l.turn])
	return {"layers": list, "amp": amp, "time": time}


func apply_dict(d: Variant) -> bool:
	if not (d is Dictionary) or not (d.get("layers") is Array):
		return false
	layers.clear()
	for raw: Variant in d.layers:
		if not (raw is Array) or (raw as Array).size() < 4 or not StackLayer.has(StringName(str(raw[0]))):
			layers.clear()
			return false
		var l := Layer.new()
		l.kind = StackLayer.of(StringName(raw[0]))
		l.at = Vector2(float(raw[1]), float(raw[2]))
		l.turn = float(raw[3])
		layers.append(l)
	amp = clampf(float(d.get("amp", BASE)), 0.0, MOST)
	time = float(d.get("time", time))
	return true
