class_name ValleyGrid
extends RefCounted
## Das Stromnetz des Tals. Stadt und Spieler teilen sich eine feste Leistung; abends braucht die Stadt
## mehr, dann bleibt weniger übrig. Wird es eng, flackern die Lichter (TIGHT). Verlangen beide zusammen
## länger mehr, als das Netz hergibt (OVERLOAD), schaltet das Umspannwerk ein Viertel ab und bei
## anhaltender Überlast reihum das nächste. Ist wieder genug da, kommt das Viertel zurück.
##
## Schnittstelle für eigene Kraftwerke: set_source() meldet einen Erzeuger mit Leistung und Kosten an
## (jederzeit erneut, wenn sich etwas ändert), remove_source() meldet ihn ab. Der eigene Strom deckt
## zuerst den eigenen Verbrauch, was übrig bleibt, entlastet die Stadt.

const OK := &"ok"
const TIGHT := &"tight"
const OVERLOAD := &"overload"

## Anteil der Netzleistung, ab dem die Lichter flackern, und ab dem es wieder ruhig ist
const TIGHT_AT := 0.92
const TIGHT_UNTIL := 0.89
## Ein dunkles Viertel kommt erst zurück, wenn auch mit ihm so viel Luft bleibt
const RESTORE_AT := 0.96
## Zeiten in Spielstunden (1 h = 50 s): Überlast bis zur Abschaltung, kürzeste Dunkelheit,
## Wechsel ins nächste Viertel, flackerndes Hochfahren
const GRACE_H := 0.4
const MIN_DARK_H := 1.0
const ROTATE_H := 4.0
const RETURN_H := 0.4
## Knappheit verteuert den Strom der Großkunden: [Auslastung des Netzes, Aufschlag]
const SURCHARGE := [Vector2(0.80, 0.0), Vector2(1.0, 0.6), Vector2(1.2, 1.2)]

## Haltung der Spieler: alles ziehen, was das Netz hergibt, oder der Stadt den Vortritt lassen
const FULL := &"full"
const SHARE := &"share"
const POLICIES: Array[StringName] = [FULL, SHARE]
const SHARE_MARGIN := 0.98        ## so weit geht SHARE an die Netzleistung heran

## Wartezeit am Umspannwerk: Faktor für verhasste (Beliebtheit 0) und beliebte Firmen (1);
## wem die Nachbarn egal sind (0,5), der wartet wie geplant
const WAIT_HATED := 1.75
const WAIT_LOVED := 0.7

var capacity_kw := 4000.0
var night_kw := 1400.0
var day_kw := 2100.0
var evening_kw := 3300.0
var evening_hour := 19.5
var evening_width := 2.0
var cut_share := 0.2
var day_swing := 0.15
## [{"id", "name"}] in der Reihenfolge der Abschaltung
var districts: Array[Dictionary] = []

var policy := FULL
## id → {"name", "kind", "kw", "cost_kwh", "follows"}
var sources := {}
var state := OK
## Bedarf der Stadt, eigener Verbrauch, Bezug aus dem Netz, eigene Erzeugung und deren Überschuss (kW)
var town_kw := 0.0
var own_kw := 0.0
var grid_kw := 0.0
var made_kw := 0.0
var surplus_kw := 0.0
## Laufende Kosten der eigenen Erzeugung (€ je Stunde)
var made_cost := 0.0
## Verlangte Leistung geteilt durch Netzleistung
var ratio := 0.0
## Viertel ohne Strom und das Viertel, das gerade wieder hochfährt (leer = keins)
var dark := &""
var dark_h := 0.0
var back := &""
var back_h := 0.0
var over_h := 0.0
## Zahl der Abschaltungen; bestimmt auch, wer als Nächstes dran ist
var cuts := 0
## Spieltag der letzten Engpass-Meldung: einmal am Tag reicht
var told_day := 0
## Zum Prüfen (--grid): hält diesen Zustand fest, egal, wie viel wirklich verbraucht wird
var forced := &""
var _seed := 1


func _init(config: Dictionary = {}, seed := 1) -> void:
	_seed = seed
	capacity_kw = maxf(float(config.get("capacity_kw", capacity_kw)), 1.0)
	night_kw = float(config.get("town_night_kw", night_kw))
	day_kw = float(config.get("town_day_kw", day_kw))
	evening_kw = float(config.get("town_evening_kw", evening_kw))
	evening_hour = float(config.get("evening_hour", evening_hour))
	evening_width = maxf(float(config.get("evening_width_h", evening_width)), 0.1)
	cut_share = clampf(float(config.get("cut_share", cut_share)), 0.0, 1.0)
	day_swing = float(config.get("day_swing", day_swing))
	for d: Dictionary in config.get("districts", [{"id": &"residential", "name": "Main Street"}, {"id": &"old_town", "name": "Old Town"}]):
		districts.append({"id": StringName(d.id), "name": String(d.name)})
	town_kw = town_at(9.0)
	ratio = town_kw / capacity_kw


# --- Tagesgang und Preis ---------------------------------------------------------------

## Bedarf der Stadt um diese Uhrzeit: nachts wenig, tagsüber gleichmäßig, abends die Spitze.
func town_at(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	var awake := smoothstep(5.0, 8.5, h) * (1.0 - smoothstep(21.0, 24.0, h))
	var evening := exp(-pow(DayClock.wrapped_delta(evening_hour, h) / evening_width, 2.0))
	return lerpf(night_kw, day_kw, awake) + (evening_kw - day_kw) * evening


## Was die Stadt um diese Uhrzeit übrig lässt (kW)
func rest_at(hour: float) -> float:
	return maxf(capacity_kw - town_at(hour), 0.0)


## Stimmung des Tages am Strommarkt: jeden Tag etwas teurer oder billiger, aber vorhersagbar.
func day_factor(day: int) -> float:
	return 1.0 + day_swing * (2.0 * fposmod(sin(day * 12.9898 + _seed * 4.1414) * 43758.5453, 1.0) - 1.0)


## Aufschlag, wenn das Netz knapp ist (0 = keiner)
static func surcharge(load_ratio: float) -> float:
	for i in range(1, SURCHARGE.size()):
		if load_ratio < SURCHARGE[i].x:
			return lerpf(SURCHARGE[i - 1].y, SURCHARGE[i].y, clampf(inverse_lerp(SURCHARGE[i - 1].x, SURCHARGE[i].x, load_ratio), 0.0, 1.0))
	return SURCHARGE[-1].y


## Preisfaktor eines Großkunden jetzt; kleine Kunden zahlen weiter den Haustarif.
func price_factor(day: int) -> float:
	return day_factor(day) * (1.0 + surcharge(ratio))


## Vorschau auf einen ganzen Tag mit dem jetzigen Bezug: je Stunde {"hour", "town_kw", "ratio", "factor"}
func forecast(day: int, steps := 24) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in steps:
		var h := 24.0 * i / steps
		var town := town_at(h)
		var r := (town + grid_kw - surplus_kw) / capacity_kw
		out.append({"hour": h, "town_kw": town, "ratio": r, "factor": day_factor(day) * (1.0 + surcharge(r))})
	return out


## So lange dauert ein Ausbau des Anschlusses gegenüber dem Plan, je nach Zustimmung der Nachbarn (0–1).
static func wait_factor(acceptance: float) -> float:
	var a := clampf(acceptance, 0.0, 1.0)
	return lerpf(WAIT_HATED, 1.0, a * 2.0) if a < 0.5 else lerpf(1.0, WAIT_LOVED, a * 2.0 - 1.0)


# --- Eigene Erzeugung ------------------------------------------------------------------

## Meldet einen Erzeuger an oder aktualisiert ihn. spec: "name", "kind" (z. B. &"turbine", &"solar"),
## "kw" (was er gerade liefern kann), "cost_kwh" (€ je kWh) und "follows": true, wenn er nur so viel
## erzeugt, wie gebraucht wird (Turbine), sonst läuft er immer mit voller Leistung (Sonne, Wind).
func set_source(id: StringName, spec: Dictionary) -> void:
	sources[id] = {"name": String(spec.get("name", id)), "kind": StringName(spec.get("kind", &"")),
		"kw": maxf(float(spec.get("kw", 0.0)), 0.0), "cost_kwh": maxf(float(spec.get("cost_kwh", 0.0)), 0.0),
		"follows": bool(spec.get("follows", false)), "used_kw": 0.0}


func remove_source(id: StringName) -> void:
	sources.erase(id)


## Was die eigenen Erzeuger zusammen liefern könnten (kW)
func source_kw() -> float:
	var sum := 0.0
	for s: Dictionary in sources.values():
		sum += float(s.kw)
	return sum


## Verteilt den eigenen Verbrauch auf die Erzeuger: erst, was ohnehin läuft, dann das Regelbare,
## Billigstes zuerst.
func _dispatch(demand_kw: float) -> void:
	var list := sources.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.cost_kwh < b.cost_kwh if a.follows == b.follows else b.follows)
	var open := demand_kw
	made_kw = 0.0
	made_cost = 0.0
	for s: Dictionary in list:
		s.used_kw = minf(float(s.kw), maxf(open, 0.0)) if s.follows else float(s.kw)
		open -= float(s.used_kw)
		made_kw += float(s.used_kw)
		made_cost += float(s.used_kw) * float(s.cost_kwh)
	own_kw = demand_kw
	grid_kw = maxf(open, 0.0)
	surplus_kw = maxf(-open, 0.0)


# --- Takt ------------------------------------------------------------------------------

## Ein Schritt über dt Spielstunden. demand_kw = Verbrauch aller Standorte der Spieler.
## Gibt Ereignisse zurück: grid_tight, grid_overload, grid_restored.
func step(dt: float, hour: float, demand_kw: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	town_kw = town_at(hour)
	_dispatch(demand_kw)
	ratio = (town_kw + grid_kw - surplus_kw) / capacity_kw
	if forced == TIGHT:
		ratio = maxf(ratio, 0.97)
	elif forced == OVERLOAD:
		ratio = maxf(ratio, 1.08)
	var was := state
	_step_dark(dt, out)
	if dark != &"" or ratio > 1.0:
		state = OVERLOAD
	elif ratio >= TIGHT_AT or (ratio >= TIGHT_UNTIL and state != OK):
		state = TIGHT
	else:
		state = OK
	if state != OK and was == OK:
		out.push_front({"type": &"grid_tight", "ratio": ratio})
	return out


func _step_dark(dt: float, out: Array[Dictionary]) -> void:
	if back != &"":
		back_h += dt
		if back_h >= RETURN_H:
			back = &""
	if dark == &"":
		over_h = over_h + dt if ratio > 1.0 else 0.0
		if over_h >= GRACE_H:
			_cut(out)
		return
	dark_h += dt
	if dark_h >= MIN_DARK_H and ratio < RESTORE_AT:
		out.append({"type": &"grid_restored", "district": dark, "name": district_name(dark)})
		_release()
	elif dark_h >= ROTATE_H and ratio > 1.0 and districts.size() > 1:
		_cut(out)


## Schaltet das nächste Viertel ab; das vorige bekommt seinen Strom zurück.
func _cut(out: Array[Dictionary]) -> void:
	if districts.is_empty():
		return
	var from := dark
	_release()
	var d := districts[cuts % districts.size()]
	cuts += 1
	dark = d.id
	dark_h = 0.0
	if back == dark:
		back = &""
	out.append({"type": &"grid_overload", "district": dark, "name": d.name, "from": district_name(from)})


func _release() -> void:
	if dark != &"":
		back = dark
		back_h = 0.0
	dark = &""
	dark_h = 0.0
	over_h = 0.0


func district_name(id: StringName) -> String:
	for d in districts:
		if d.id == id:
			return d.name
	return ""


## Wie viel Strom ein Viertel gerade hat: 0 dunkel, dazwischen fährt es hoch, 1 normal
func level(id: StringName) -> float:
	if id == &"":
		return 1.0
	if id == dark:
		return 0.0
	return clampf(back_h / RETURN_H, 0.0, 1.0) if id == back else 1.0


## Wie unruhig das Licht im ganzen Tal ist (0 ruhig bis 1 kurz vor der Abschaltung). Solange ein Viertel
## dunkel ist, ist das Netz entlastet und flackert nur noch leicht.
func strain() -> float:
	if state == OK:
		return 0.0
	if dark != &"":
		return 0.35
	return clampf(remap(ratio, TIGHT_UNTIL, 1.0, 0.3, 1.0), 0.3, 1.0)


## Höchster eigener Bezug aus dem Netz (kW), den das Umspannwerk jetzt durchlässt. FULL nimmt dafür
## ein dunkles Viertel in Kauf, SHARE bleibt unter dem, was die Stadt übrig lässt.
func limit_kw() -> float:
	if policy == SHARE:
		return maxf(capacity_kw * SHARE_MARGIN - town_kw, 0.0)
	return maxf(capacity_kw - town_kw * (1.0 - cut_share), 0.0)


func set_policy(p: StringName) -> bool:
	if not POLICIES.has(p):
		return false
	policy = p
	return true


## Zum Prüfen: Engpass oder Überlast sofort herstellen und halten; leer hebt es auf.
func force(what: StringName) -> void:
	forced = what if what in [TIGHT, OVERLOAD] else &""
	over_h = GRACE_H if forced == OVERLOAD else 0.0


# --- Speichern -------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"policy": policy, "sources": sources.duplicate(true), "state": state, "town_kw": town_kw, "own_kw": own_kw,
		"grid_kw": grid_kw, "made_kw": made_kw, "surplus_kw": surplus_kw, "made_cost": made_cost, "ratio": ratio,
		"dark": dark, "dark_h": dark_h, "back": back, "back_h": back_h, "over_h": over_h, "cuts": cuts, "told_day": told_day,
		"forced": forced}


func load_dict(d: Dictionary) -> void:
	policy = StringName(d.get("policy", FULL))
	if not POLICIES.has(policy):
		policy = FULL
	sources.clear()
	var from: Dictionary = d.get("sources", {})
	for id in from:
		set_source(StringName(id), from[id])
		sources[StringName(id)].used_kw = float(from[id].get("used_kw", 0.0))
	state = StringName(d.get("state", OK))
	town_kw = float(d.get("town_kw", town_kw))
	own_kw = float(d.get("own_kw", 0.0))
	grid_kw = float(d.get("grid_kw", 0.0))
	made_kw = float(d.get("made_kw", 0.0))
	surplus_kw = float(d.get("surplus_kw", 0.0))
	made_cost = float(d.get("made_cost", 0.0))
	ratio = float(d.get("ratio", ratio))
	dark = StringName(d.get("dark", &""))
	dark_h = float(d.get("dark_h", 0.0))
	back = StringName(d.get("back", &""))
	back_h = float(d.get("back_h", 0.0))
	over_h = float(d.get("over_h", 0.0))
	cuts = int(d.get("cuts", 0))
	told_day = int(d.get("told_day", 0))
	forced = StringName(d.get("forced", &""))
