class_name BenchView
extends RefCounted
## Trainingsfortschritt fürs HUD, Zeugnis eines fertigen Laufs und Ranglisten der Benchmarks:
## macht aus dem Snapshot Texte und Zahlen (ohne Nodes).

## Ab diesem Anteil am möglichen Glück ist der Lauf ein Durchbruch, besser als geplant, nach Plan;
## darunter ein Reinfall
const BREAKTHROUGH := 0.66
const GOOD := 0.25
const MEH := -0.3
const BAD := -0.7


static func _t(key: String) -> String:
	return Fmt.t(key)


# --- HUD ----------------------------------------------------------------------------------

## Der laufende oder fertige, noch nicht veröffentlichte Lauf; leer, wenn es nichts zu zeigen gibt.
static func hud(snap: Dictionary) -> Dictionary:
	var run: Dictionary = snap.get("training", {})
	if run.is_empty():
		return {}
	var t := AppViews.training(snap)
	var done := float(t.fraction) >= 1.0
	if done and not t.evaluating and not t.can_release and String(run.get("result", {}).get("name", "")) != "" \
			and float(run.get("best_quality", 0.0)) <= _live_quality(snap) + 0.01:
		return {}   # fertig und schon veröffentlicht
	var out := {"name": t.name, "fraction": t.fraction, "percent_text": "%d%%" % floori(float(t.fraction) * 100.0 + 0.001), "tone": &"info", "text": t.eta_text,
		"marks": (t.checkpoints as Array).map(func(cp: Dictionary) -> Dictionary:
			return {"at": float(cp.percent) / 100.0, "reached": cp.reached})}
	var eta := float(snap.get("stats", {}).get("training_eta_h", INF))
	if t.evaluating:
		out.fraction = t.eval_fraction
		out.percent_text = Fmt.percent(t.eval_fraction)
		out.marks = []
		var left := float(run.get("eval_eta_h", INF))
		out.text = _t("Evaluating · no compute") if is_inf(left) else _t("Evaluating · %s") % _ready(left, snap)
		out.tone = &"warn" if is_inf(left) else &"info"
	elif done:
		out.tone = &"ok"
		out.text = _t("Done! Release it on the laptop") if t.can_release else _t("Done! Evaluate it before release")
	elif is_inf(eta):
		out.tone = &"warn"
	else:
		out.text = _ready(eta, snap)
	return out


## "2 h 30 min left · ready at 14:05"
static func _ready(left_h: float, snap: Dictionary) -> String:
	var st: Dictionary = snap.get("stats", {})
	return _t("%s left · ready %s") % [Fmt.duration(left_h), Fmt.stamp(float(st.get("time_h", 0.0)) + left_h, st)]


static func _live_quality(snap: Dictionary) -> float:
	var st: Dictionary = snap.get("stats", {})
	return float(st.get("quality", 0.0)) if bool(st.get("released", false)) else 0.0


# --- Zeugnis --------------------------------------------------------------------------------

## Wie ein Lauf geworden ist (GameSim.training_result); leer ohne Checkpoint.
static func report(result: Dictionary) -> Dictionary:
	if result.is_empty():
		return {}
	var q := float(result.quality)
	var live := float(result.get("live_quality", 0.0))
	var rows := board_rows(result.get("board", []))
	var leads := rows.filter(func(r: Dictionary) -> bool: return r.lead).size()
	var v := verdict(result)
	var note := _t("No first place yet. More research, specialists and compute help.")
	if live > 0.0 and q <= live + 0.01:
		note = _t("The live model is still better. Keep this one as a warm-up.")
	elif leads > 0:
		note = _t("#1 on %d of %d benchmarks. Once released, customers accept %s higher prices.") % [leads, rows.size(),
			gain(BenchSuite.crown_premium(leads))]
	return {"name": String(result.name), "quality_text": "Q%d" % roundi(q),
		"delta_text": _t("%s vs. live") % signed(q - live) if live > 0.0 else "",
		"verdict": v.text, "tone": v.tone, "parts": parts(result), "rows": rows, "leads": leads, "note": note}


## Woraus sich die Qualität zusammensetzt: [{"label", "text", "tone"}]
static func parts(result: Dictionary) -> Array:
	var out: Array = [{"label": _t("Plan"), "text": "Q%d" % roundi(float(result.plan)), "tone": &"neutral"}]
	for p: Array in [["luck", "Luck"], ["research", "Research"], ["team", "Team"], ["flaw", "Flaws"]]:
		var amount := float(result.get(p[0], 0.0)) * (-1.0 if p[0] == "flaw" else 1.0)
		if p[0] == "flaw" and is_zero_approx(amount):
			continue
		out.append({"label": _t(p[1]), "text": signed(amount),
			"tone": &"neutral" if absf(amount) < 0.05 else (&"ok" if amount > 0.0 else (&"alarm" if p[0] == "flaw" else &"warn"))})
	return out


## Urteil zum Glück des Laufs, gemessen an dem, was mit diesem Team möglich war
static func verdict(result: Dictionary) -> Dictionary:
	var luck := float(result.get("luck", 0.0))
	var span: Vector2 = result.get("span", Vector2.ZERO)
	var limit := span.y if luck >= 0.0 else -span.x
	var share := signf(luck) * absf(luck) / limit if limit > 0.001 else 0.0
	if share >= BREAKTHROUGH:
		return {"text": _t("A breakthrough. Nobody knows why."), "tone": &"ok"}
	if share >= GOOD:
		return {"text": _t("Better than planned. Write that down."), "tone": &"ok"}
	if share >= MEH:
		return {"text": _t("Right on plan. Suspiciously so."), "tone": &"info"}
	if share >= BAD:
		return {"text": _t("A little below plan. The loss curve had stairs."), "tone": &"warn"}
	return {"text": _t("Cursed run. Someone unplugged something."), "tone": &"alarm"}


# --- Ranglisten -------------------------------------------------------------------------------

## Benchmarks für die Models-App: live oder, solange nichts live ist, das Modell im Training
static func build(snap: Dictionary) -> Dictionary:
	var b: Dictionary = snap.get("bench", {})
	var live := bool(snap.get("stats", {}).get("released", false))
	var preview: Dictionary = snap.get("training", {}).get("result", {})
	var rows := board_rows(b.get("board", []))
	var next := {}
	if not preview.is_empty() and float(preview.quality) > _live_quality(snap) + 0.01:
		for r: Dictionary in board_rows(preview.board):
			next[r.id] = r
	for r: Dictionary in rows:
		var n: Dictionary = next.get(r.id, {})
		r.next_text = "" if n.is_empty() else "→ %s" % n.score_text
		r.next_lead = bool(n.get("lead", false))
		r.next = float(n.get("score", 0.0))
	var leads := int(b.get("leads", 0))
	var bonus := _t("Take first place on any benchmark: more customers, and they accept higher prices.")
	if leads > 0:
		bonus = _t("%s more customers, and they accept %s higher prices.") % [gain(float(b.demand)), gain(float(b.premium))]
	return {"rows": rows, "leads": leads, "live": live, "bonus_text": bonus,
		"leads_text": _t("#1 on %d of %d") % [leads, rows.size()] if live else _t("Nothing live yet"),
		"next_text": _t("→ %s, self-reported") % preview.name if not next.is_empty() else ""}


static func board_rows(board: Array) -> Array:
	return board.map(func(r: Dictionary) -> Dictionary:
		var mine := float(r.score) >= 0.0
		return {"id": r.id, "name": _t(r.name), "desc": _t(r.desc), "score": maxf(float(r.score), 0.0), "best": float(r.best),
			"score_text": points(float(r.score)) if mine else "—", "rank_text": "#%d" % int(r.rank) if mine else "",
			"lead": bool(r.lead), "best_text": "%s %s" % [r.best_name, points(float(r.best))], "best_model": String(r.best_model),
			"tooltip": "\n".join((r.field as Array).map(func(f: Dictionary) -> String:
				return "%s · %s · %s" % [points(float(f.score)), f.name, f.model]))})


# --- Zahlen -----------------------------------------------------------------------------------

static func points(v: float) -> String:
	return "%.1f" % v


static func signed(v: float) -> String:
	var text := points(absf(v)).trim_suffix(".0")
	return "±0" if text == "0" else ("+" if v > 0.0 else "−") + text


## 0.12 → "12%"
static func gain(v: float) -> String:
	return Fmt.percent(v)
