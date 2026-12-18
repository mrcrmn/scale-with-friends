class_name QualityScore
## Gemeinsame Qualitätsbewertung aller Einbau-Minigames (0–100 Punkte).
## Gute Qualität senkt die spätere Ausfallrate, schlechte erhöht sie.

const GRADES := [
	[95.0, "Perfect"],
	[80.0, "Good"],
	[60.0, "Okay"],
	[35.0, "Wobbly"],
	[0.0, "Botched"],
]

const BEST_MULT := 0.5
const WORST_MULT := 2.5


static func grade(score: float) -> String:
	for g: Array in GRADES:
		if score >= g[0]:
			return g[1]
	return GRADES[-1][1]


## Stetiger Multiplikator für die Ausfallrate: 100 Punkte → ×0,5, 0 Punkte → ×2,5.
static func failure_multiplier(score: float) -> float:
	var s := clampf(score, 0.0, 100.0) / 100.0
	return BEST_MULT + (WORST_MULT - BEST_MULT) * pow(1.0 - s, 1.5)


## Gewichteter Mittelwert aus Teilbewertungen [[punkte, gewicht], ...]
static func combine(parts: Array) -> float:
	var sum := 0.0
	var weights := 0.0
	for p: Array in parts:
		sum += clampf(p[0], 0.0, 100.0) * p[1]
		weights += p[1]
	return sum / weights if weights > 0.0 else 0.0


## Vorschaden deckelt die erreichbare Qualität: kaputte Teile werden nie „Perfect“.
static func apply_condition(score: float, condition: float) -> float:
	var cap := lerpf(40.0, 100.0, clampf(condition, 0.0, 1.0))
	return minf(score, cap)


static func describe(score: float) -> String:
	return Fmt.t("Quality %d – %s · failure rate ×%.2f") % [roundi(score), Fmt.t(grade(score)), failure_multiplier(score)]
