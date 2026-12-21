class_name ModelVersions
extends RefCounted
## Versionen einer Modellgeneration (v1, v1.1, v1.2 …): was als Nächstes trainiert werden kann,
## was es kostet, wie gut es wird und was dafür noch fehlt.

## Minor-Versionen kosten diesen Anteil des Generationsbudgets und heben die Qualität
## nacheinander um diese Anteile, danach jeweils um MINOR_GAIN_LATE.
const MINOR_BUDGET := 0.15
const MINOR_GAINS: Array[float] = [0.08, 0.05, 0.03]
const MINOR_GAIN_LATE := 0.01


static func label(major: int, minor: int) -> String:
	return "v%d" % major if minor <= 0 else "v%d.%d" % [major, minor]


## Qualität der Version minor einer Generation mit Höchstqualität max_q (ohne Boni).
static func target_quality(max_q: float, minor: int) -> float:
	var gain := 0.0
	for i in maxi(minor, 0):
		gain += MINOR_GAINS[i] if i < MINOR_GAINS.size() else MINOR_GAIN_LATE
	return max_q * (1.0 + gain)


## Die nächste Version der Generation model_id aus models, wenn lineup schon veröffentlicht ist:
## {"model", "major", "minor", "label", "name", "family", "budget_ce_h", "base_quality",
##  "target_quality", "available", "lock" (&"", &"previous", &"research", &"site"),
##  "missing" (Namen fehlender Forschungen), "site_tier", "desc"}
static func next(model_id: StringName, models: Dictionary, lineup: Dictionary, tech: TechTree, site_tier: int, budget_factor: float) -> Dictionary:
	var spec: Dictionary = models.get(model_id, {})
	if spec.is_empty():
		return {}
	var major := int(spec.get("major", 0))
	var max_q := float(spec.get("max_quality", 50.0))
	var budget := float(spec.get("budget_ce_h", 300.0))
	var family := String(spec.get("name", ""))
	var minor := 0
	var base_q := 0.0
	var lock := &""
	var missing: Array = []
	if lineup.has(major):
		minor = int(lineup[major].minor) + 1
		base_q = minf(float(lineup[major].quality), target_quality(max_q, minor - 1))
		budget *= MINOR_BUDGET
	else:
		for id in spec.get("requires", []):
			if not tech.is_done(StringName(id)):
				missing.append(String(tech.nodes.get(StringName(id), {}).get("name", id)))
		var has_previous := models.values().any(func(m: Dictionary) -> bool: return int(m.get("major", 0)) == major - 1)
		if major > 0 and has_previous and not lineup.has(major - 1):
			lock = &"previous"
		elif not missing.is_empty():
			lock = &"research"
		elif site_tier < int(spec.get("site_tier", 1)):
			lock = &"site"
	return {
		"model": model_id, "major": major, "minor": minor, "label": label(major, minor),
		"name": "%s %s" % [label(major, minor), family], "family": family,
		"budget_ce_h": budget * budget_factor, "base_quality": base_q,
		"target_quality": target_quality(max_q, minor), "available": lock == &"",
		"lock": lock, "missing": missing, "site_tier": int(spec.get("site_tier", 1)),
		"desc": String(spec.get("desc", "")),
	}
