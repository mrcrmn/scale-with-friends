extends RefCounted
## Auswertung für tools/balance_check.gd, ohne Szene: fasst einen Lauf des Kampagnen-Bots zu wenigen Zahlen
## zusammen und stellt mehrere Läufe als Tabelle dar, auf Wunsch mit dem Unterschied zu einem anderen Stand.
##
## Ein Lauf (row): {style, seed, at: {Meilenstein: h}, min_cash, min_cash_h, broke_h, gap_h, gap_from,
## train_h, idle_h, idle_longest_h, idle_from}

const Bot := preload("res://tests/unit/sim/campaign_bot.gd")
const MINUTES_PER_H := 50.0 / 60.0   ## echte Minuten je Spielstunde
const STYLES := {"slow": "Langsame Gruppe", "normal": "Normale Gruppe", "skilled": "Geübte Gruppe"}
const NAMES := {&"release": "Release", &"seed": "Seed", &"hall": "Halle", &"v1": "v1", &"clients10": "10 Kd.",
	&"series_a": "Serie A", &"v2": "v2", &"v3": "v3", &"datacenter": "RZ", &"v4": "v4"}
const WIDTH := 8


## Spielt wie der Kampagnen-Bot und merkt sich dabei, wann beim ersten Training niemand etwas zu tun hat:
## keine Lieferung zu holen, nichts einzubauen, nichts zu entscheiden.
class IdleBot extends Bot:
	var train_h := 0.0           ## erstes Training bis zum ersten Release
	var idle_h := 0.0
	var idle_longest_h := 0.0    ## längste Strecke am Stück …
	var idle_from := 0.0         ## … und wann sie anfing
	var _idle_run := 0.0

	func _sample() -> void:
		super()
		if sim.training == null or at.has(&"release"):
			_idle_run = 0.0
			return
		train_h += SAMPLE_H
		if not _queue.is_empty():
			_idle_run = 0.0
			return
		idle_h += SAMPLE_H
		_idle_run += SAMPLE_H
		if _idle_run > idle_longest_h:
			idle_longest_h = _idle_run
			idle_from = sim.time_h - _idle_run + SAMPLE_H


static func row_of(style: String, s: int, bot: IdleBot) -> Dictionary:
	var r := bot.report()
	var low: Dictionary = bot.samples.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return b if b.cash < a.cash else a)
	var at := {}
	for id: StringName in r.at:
		at[String(id)] = snappedf(r.at[id], 0.1)
	return {"style": style, "seed": s, "at": at, "min_cash": roundf(low.cash), "min_cash_h": low.t, "broke_h": r.broke_h,
		"gap_h": r.gap.h, "gap_from": r.gap.from, "train_h": bot.train_h, "idle_h": bot.idle_h,
		"idle_longest_h": bot.idle_longest_h, "idle_from": bot.idle_from}


## Mittlerer Wert; INF = in den meisten Läufen nicht erreicht.
static func median(values: Array) -> float:
	if values.is_empty():
		return INF
	var v := values.duplicate()
	v.sort()
	var mid := v.size() / 2
	return v[mid] if v.size() % 2 == 1 else (float(v[mid - 1]) + float(v[mid])) * 0.5


## Tabelle einer Spielweise. other: Läufe des Vergleichsstands (leer = ohne Vergleich).
static func table(style: String, rows: Array, other: Array = []) -> PackedStringArray:
	var cols := _columns()
	var out := PackedStringArray()
	out.append("%s (%s), %d Läufe" % [STYLES.get(style, style), style, rows.size()])
	var head := "%-10s" % ""
	for c: Array in cols:
		head += _left(c[0])
	out.append(head)
	for r: Dictionary in rows:
		out.append(_line("Seed %d" % int(r.seed), cols, func(c: Array) -> String: return _text(c[1].call(r))))
	var mids := cols.map(func(c: Array) -> float: return median(rows.map(c[1])))
	out.append(_line("Mitte", cols, func(c: Array) -> String: return _text(mids[cols.find(c)])))
	if not other.is_empty():
		out.append(_line("vorher", cols, func(c: Array) -> String: return _text(median(other.map(c[1])))))
		out.append(_line("Änderung", cols, func(c: Array) -> String: return _change(median(other.map(c[1])), mids[cols.find(c)])))
	out.append(_summary(rows))
	return out


## Spalten: [Überschrift, Wert eines Laufs]
static func _columns() -> Array:
	var out := []
	for id: StringName in Bot.MILESTONES:
		out.append([NAMES.get(id, String(id)), func(r: Dictionary) -> float: return float(r.at.get(String(id), INF))])
	for c: Array in [["min. €", "min_cash"], ["pleite", "broke_h"], ["Lücke", "gap_h"], ["Train. 1", "train_h"],
			["Leerlauf", "idle_h"], ["am Stück", "idle_longest_h"]]:
		out.append([c[0], func(r: Dictionary) -> float: return float(r.get(c[1], INF))])
	return out


static func _summary(rows: Array) -> String:
	var low: Dictionary = rows.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return b if b.min_cash < a.min_cash else a)
	var idle := median(rows.map(func(r: Dictionary) -> float: return r.idle_h))
	var longest := median(rows.map(func(r: Dictionary) -> float: return r.idle_longest_h))
	var train := median(rows.map(func(r: Dictionary) -> float: return r.train_h))
	return "Tiefster Kassenstand %s € (Seed %d, Stunde %.0f). Erstes Training: %.0f von %.0f h nichts zu tun, am Stück %.0f h (%.0f echte Minuten)." % [
		_text(low.min_cash), int(low.seed), low.min_cash_h, idle, train, longest, longest * MINUTES_PER_H]


static func _line(title: String, cols: Array, text: Callable) -> String:
	var s := _pad(title, 10)
	for c: Array in cols:
		s += _left(text.call(c))
	return s


static func _text(v: float) -> String:
	if is_inf(v):
		return "–"
	return "%.0f" % v if absf(v) >= 1000.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v


static func _change(before: float, now: float) -> String:
	if is_inf(before) and is_inf(now):
		return "–"
	if is_inf(before):
		return "neu"
	if is_inf(now):
		return "fehlt"
	var d := now - before
	return "=" if absf(d) < 0.05 else ("+" if d > 0.0 else "") + _text(d)


## Rechtsbündig in die Spalte (%-Formate zählen Umlaute und „–“ richtig, weil Godot in Zeichen rechnet)
static func _left(s: String) -> String:
	return " " + s.lpad(WIDTH)


static func _pad(s: String, n: int) -> String:
	return s.rpad(n)
