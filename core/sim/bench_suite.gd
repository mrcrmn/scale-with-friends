class_name BenchSuite
extends RefCounted
## Benchmarks: Wie gut schneidet jedes Modell worin ab, und wer führt wo?
##
## Ein Modell tritt mit seiner Qualität an, verschoben um seine Stärken (Forschung im passenden
## Ast, Spezialisten, Ausrichtung eines Labs) und um etwas Glück, das je Modell einmal fällt.
## Daraus wird eine Punktzahl von 0 bis 100, die nach oben immer zäher steigt.
## Erste Plätze bringen Nachfrage und einen Preisaufschlag (crown_demand, crown_premium).
##
## Hier fällt auch das Glück eines Trainingslaufs. Eigener Zufallsgenerator, damit Benchmarks
## den übrigen Spielverlauf nicht verändern. Läuft nur auf dem Host, Gäste rechnen aus dem Zustand.

## Steilheit der Punktekurve
const CURVE := 1.8
## Streuung je Benchmark und Modell (Anteil der Qualität)
const LUCK := 0.07
## Stärke je erforschtem Knoten im passenden Ast und je Skillpunkt eines Spezialisten, Obergrenze
const FOCUS_PER_NODE := 0.05
const FOCUS_PER_SKILL := 0.01
const FOCUS_MAX := 0.3
## Wirkung der ersten Plätze: Obergrenzen und Anteil, der mit jedem weiteren Platz übrig bleibt
const CROWN_DEMAND := 0.30
const CROWN_PREMIUM := 0.25
const CROWN_DECAY := 0.6
## Kennung des eigenen Labs in den Feldern
const MINE := &"mine"

## {"id", "name", "desc", "half", "branch"}
var benchmarks: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
## Glück der Konkurrenz: Lab → {Benchmark: Abweichung}
var rival_luck := {}
## Stärken und Glück des veröffentlichten eigenen Modells zusammen: Benchmark → Abweichung
var live_edge := {}
## Benchmarks, bei denen das eigene Modell gerade führt
var leads: Array[StringName] = []


func _init(configs: Array = [], rival_ids: Array = [], seed := 1) -> void:
	rng.seed = hash(seed * 6151 + 29)
	for c: Dictionary in configs:
		var b := c.duplicate()
		b.id = StringName(b.get("id", &""))
		b.half = maxf(float(b.get("half", 60.0)), 1.0)
		b.branch = StringName(b.get("branch", &""))
		benchmarks.append(b)
	for id in rival_ids:
		reroll_rival(StringName(id))


# --- Glück ---------------------------------------------------------------------------

## Glück eines Trainingslaufs, 0 (schlecht) bis 1 (großartig); die Mitte ist am häufigsten.
func roll_fortune() -> float:
	return (rng.randf() + rng.randf()) * 0.5


## Streuung eines neuen Modells über alle Benchmarks
func roll_luck() -> Dictionary:
	var out := {}
	for b: Dictionary in benchmarks:
		out[b.id] = rng.randf_range(-LUCK, LUCK)
	return out


## Ein neues Modell der Konkurrenz würfelt neu.
func reroll_rival(id: StringName) -> void:
	rival_luck[id] = roll_luck()


# --- Punkte --------------------------------------------------------------------------

## Punktzahl (0–100, eine Nachkommastelle) für ein Modell der Qualität quality mit Abweichung edge.
static func score(half: float, quality: float, edge := 0.0) -> float:
	var x := pow(maxf(quality * (1.0 + edge), 0.0), CURVE)
	return snappedf(100.0 * x / (x + pow(half, CURVE)), 0.1)


## Eigene Stärke je Benchmark aus erforschten Knoten (Ast → Anzahl) und Spezialisten (Ast → Skill).
func focus(nodes_done: Dictionary, specialists: Dictionary) -> Dictionary:
	var out := {}
	for b: Dictionary in benchmarks:
		out[b.id] = minf(FOCUS_MAX, FOCUS_PER_NODE * float(nodes_done.get(b.branch, 0))
			+ FOCUS_PER_SKILL * float(specialists.get(b.branch, 0.0)))
	return out


static func edges(focus_of: Dictionary, luck: Dictionary) -> Dictionary:
	var out := {}
	for id: StringName in focus_of:
		out[id] = float(focus_of[id]) + float(luck.get(id, 0.0))
	return out


## Rangliste je Benchmark. rivals: Zustände aus RivalMarket; entry: das eigene Modell als
## {"name", "model", "quality", "edge"} oder leer.
## Zeilen: {"id", "name", "desc", "score" (−1 ohne eigenes Modell), "rank" (0 ohne), "lead",
##  "best", "best_name", "best_model" (stärkster Konkurrent), "field" (alle, beste zuerst)}
func board(rivals: Array, entry: Dictionary = {}) -> Array:
	return benchmarks.map(func(b: Dictionary) -> Dictionary: return _row(b, rivals, entry))


func _row(b: Dictionary, rivals: Array, entry: Dictionary) -> Dictionary:
	var field: Array = []
	for r: Dictionary in rivals:
		var strengths: Dictionary = r.get("bench_focus", {})
		var luck: Dictionary = rival_luck.get(r.id, {})
		field.append({"id": r.id, "name": String(r.get("display_name", "")), "model": RivalMarket.model_label(r),
			"score": score(b.half, float(r.quality), float(strengths.get(b.id, 0.0)) + float(luck.get(b.id, 0.0)))})
	field.sort_custom(_better)
	var best: Dictionary = field[0] if not field.is_empty() else {}
	var out := {"id": b.id, "name": String(b.get("name", "")), "desc": String(b.get("desc", "")), "score": -1.0, "rank": 0, "lead": false,
		"best": float(best.get("score", 0.0)), "best_name": String(best.get("name", "")), "best_model": String(best.get("model", ""))}
	if not entry.is_empty():
		var edge: Dictionary = entry.get("edge", {})
		out.score = score(b.half, float(entry.get("quality", 0.0)), float(edge.get(b.id, 0.0)))
		# Bei Gleichstand gewinnt das eigene Modell: Wer zuerst fragt, hat recht
		out.rank = 1 + field.filter(func(f: Dictionary) -> bool: return float(f.score) > out.score).size()
		out.lead = out.rank == 1
		field.insert(int(out.rank) - 1, {"id": MINE, "name": String(entry.get("name", "")),
			"model": String(entry.get("model", "")), "score": out.score})
	out.field = field
	return out


static func _better(a: Dictionary, b: Dictionary) -> bool:
	return float(a.score) > float(b.score)


# --- Erste Plätze ----------------------------------------------------------------------

## Vergleicht die Führung mit dem letzten Stand: {"won": [Namen], "lost": [Namen]}
func update_leads(rows: Array) -> Dictionary:
	var now: Array[StringName] = []
	var won: Array = []
	var lost: Array = []
	for r: Dictionary in rows:
		if bool(r.lead):
			now.append(r.id)
			if not leads.has(r.id):
				won.append(r.name)
		elif leads.has(r.id):
			lost.append(r.name)
	leads = now
	return {"won": won, "lost": lost}


## Anteil der vollen Wirkung bei count ersten Plätzen: der erste zählt am meisten.
static func crown(count: int) -> float:
	return 1.0 - pow(CROWN_DECAY, maxi(count, 0))


## Zusätzliche Nachfrage (0.12 = 12 % mehr Interessenten)
static func crown_demand(count: int) -> float:
	return CROWN_DEMAND * crown(count)


## Aufschlag, den Kunden klaglos zahlen
static func crown_premium(count: int) -> float:
	return CROWN_PREMIUM * crown(count)


# --- Speichern -------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"rng_state": str(rng.state), "rivals": rival_luck.duplicate(true), "edge": live_edge.duplicate(),
		"leads": leads.duplicate()}


## Alte Spielstände ohne Benchmarks behalten das Glück vom Start.
func load_dict(d: Dictionary) -> void:
	if d.has("rng_state"):
		rng.state = int(String(d.rng_state))
	var saved: Dictionary = d.get("rivals", {})
	for id: Variant in saved:
		rival_luck[StringName(id)] = numbers(saved[id])
	live_edge = numbers(d.get("edge", {}))
	leads.clear()
	for id: Variant in d.get("leads", []):
		leads.append(StringName(id))


## Aus JSON kommen Schlüssel als Text zurück
static func numbers(d: Dictionary) -> Dictionary:
	var out := {}
	for id: Variant in d:
		out[StringName(id)] = float(d[id])
	return out
