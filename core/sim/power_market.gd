class_name PowerMarket
extends RefCounted
## Stromverkauf an die Stadt, ohne Szene und ohne Kasse. Was die eigenen Quellen übrig haben, geht durch die
## Einspeiseleitung ins Tal: zuerst an den Liefervertrag (fester Preis, dafür Strafe bei Lücken), der Rest zum
## Tagespreis. Der sinkt, je mehr der Stadt schon an euch hängt; mehr als ihren Bedarf nimmt sie nicht.
##
## Aus dem Anteil am Bedarf (über Stunden geglättet) entstehen Stufen: ein paar Straßen, ein Viertel, das halbe,
## das ganze Tal. Mit ihnen melden sich Zeitung, Nachbarn und Bürgermeister. Seine Bitten (PowerPleaData)
## lassen die Wahl: der Stadt helfen und langsamer trainieren, oder eben nicht. Folgen sind klein und verfliegen.
##
## Geld je Schritt kommt ohne ECON_SCALE zurück; gebucht wird in PowerSales.

const NEVER := -1.0
const ALL_OF_IT := 4                ## Stufe, ab der das Tal an euch hängt
const SHARE_TAU_H := 8.0            ## Glättung des Anteils
const STAGE_KEEP := 0.6             ## eine Stufe hält, bis der Anteil unter diesen Teil der Schwelle fällt
const MIN_PRICE := 0.02             ## €/kWh; verschenken muss man nichts
const BASE_PRICE := 0.30            ## mittlerer Großhandelspreis, Grundlage des Vertragspreises

## Vertrag: so lange dauert eine Abrechnung, so viel muss ankommen, so teuer ist jede fehlende kWh
const WINDOW_H := 24.0
const RELIABLE := 0.95
const PENALTY := 2.0
const MAX_STRIKES := 3
const WARN_AFTER_H := 0.5           ## so lange darf eine Lücke dauern, bevor das Telefon klingelt
const BLOCK_H := 48.0               ## nach einer Kündigung durch die Stadt
## Vertrauen: Ausschläge und Wirkung (Preisfaktor und Wartezeit bei 0 und bei 1)
const TRUST_DAY := 0.04
const TRUST_STRIKE := -0.10
const TRUST_LOST := -0.15
const TRUST_CANCEL := -0.10
const TRUST_PRICE := Vector2(0.92, 1.08)
const TRUST_WAIT := Vector2(1.4, 0.7)

## Bitten: Abstand in Spielstunden, bei knappem Netz geht es schneller
const FIRST_PLEA_H := 5.0
const PLEA_GAP_H := Vector2(30.0, 54.0)
const URGENT_GAP_H := 12.0

const SILENT := &"silent"
const YES := &"yes"
const NO := &"no"

var feed_in := 0.45
var glut := 0.55
var contract_sizes: Array[float] = [200.0, 600.0, 1200.0]
var contract_premium := 1.25
var stage_at: Array[float] = [0.05, 0.25, 0.5, 0.85]
var pleas := {}                     ## id → Dictionary aus PowerMarketData

## Einspeiseleitung in Ausbaustufen
var line := Hookup.new([{"kw": 250.0}, {"kw": 800.0, "cost": 60000.0, "hours": 12.0},
	{"kw": 2000.0, "cost": 240000.0, "hours": 24.0}, {"kw": 4000.0, "cost": 600000.0, "hours": 36.0}])
## Was gerade fließt (kW): gesamt, davon Vertrag; und was liegen bleibt, weil Leitung oder Stadt voll sind
var sold_kw := 0.0
var contract_kw := 0.0
var wasted_kw := 0.0
var spot_price := 0.0               ## €/kWh, die der nächste Schritt bringt
var income_h := 0.0                 ## € je Spielstunde, ohne ECON_SCALE
var town_kw := 0.0
var share := 0.0                    ## geglätteter Anteil am Bedarf der Stadt
var stage := 0
var best_stage := 0                 ## höchste Stufe bisher: Dank und Vorstellung gibt es nur beim ersten Mal
var trust := 0.5                    ## Vertrauen der Stadt 0–1
var sold_kwh := 0.0                 ## seit Spielbeginn
var powered_h := -1.0               ## seit wann das ganze Tal an euch hängt (erstes Mal), −1 = noch nie
var switched_h := NEVER             ## wann bei der Feier der Schalter umgelegt wurde
## Laufender Vertrag: {"kw", "price", "since", "win_h", "missing", "gap_h", "warned", "strikes", "good"}
var contract := {}
var blocked_until := -1.0
## Offene Bitte {"id", "asked", "until"} und laufende Zusage {"id", "from", "until", "training", "price"}
var plea := {}
var promise := {}
var asked := {}                     ## id → wie oft gefragt
var next_plea_h := -1.0
var last_plea_h := -1000.0
var _rng := RandomNumberGenerator.new()


func _init(config: Dictionary = {}, seed_value := 1) -> void:
	_rng.seed = hash(seed_value * 6421 + 11)
	feed_in = float(config.get("feed_in", feed_in))
	glut = clampf(float(config.get("glut", glut)), 0.0, 1.0)
	contract_premium = float(config.get("contract_premium", contract_premium))
	if config.has("contracts"):
		contract_sizes.assign(config.contracts)
	if config.has("stages"):
		stage_at.assign(config.stages)
	if config.has("line"):
		line = Hookup.new(config.line)
	for p: Dictionary in config.get("pleas", []):
		pleas[StringName(p.id)] = p


# --- Preis -----------------------------------------------------------------------------

## Tagespreis (€/kWh) bei diesem Großhandelspreis, wenn supplied (0–1) des Bedarfs schon von euch kommt.
func price_at(wholesale: float, supplied: float) -> float:
	return maxf(wholesale * feed_in * (1.0 - glut * clampf(supplied, 0.0, 1.0)) * trust_price()
		* float(promise.get("price", 1.0)), MIN_PRICE if float(promise.get("price", 1.0)) > 0.0 else 0.0)


func trust_price() -> float:
	return lerpf(TRUST_PRICE.x, TRUST_PRICE.y, trust)


## Fester Preis eines neuen Vertrags
func contract_price() -> float:
	return snappedf(BASE_PRICE * feed_in * contract_premium * trust_price(), 0.001)


## Wartezeit für die nächste Leitung gegenüber dem Plan
func wait_factor() -> float:
	return lerpf(TRUST_WAIT.x, TRUST_WAIT.y, trust)


## Tempo des Trainings, solange eine Zusage an die Stadt läuft
func training_factor() -> float:
	return float(promise.get("training", 1.0))


# --- Takt ------------------------------------------------------------------------------

## env: {"now" (Spielstunden), "hour", "surplus_kw", "town_kw", "price_kwh" (Großhandel), "scarce", "training"}.
## Gibt {"income", "penalty" (beides € ohne ECON_SCALE), "events"} zurück.
func step(dt: float, env: Dictionary) -> Dictionary:
	var evs: Array[Dictionary] = []
	var now := float(env.now)
	town_kw = maxf(float(env.town_kw), 0.0)
	if line.step(now):
		evs.append({"type": &"town_line_ready", "kw": line.kw()})
	if not promise.is_empty() and now >= float(promise.until):
		promise = {}
	var surplus := maxf(float(env.surplus_kw), 0.0)
	var first := sold_kwh <= 0.0
	sold_kw = minf(surplus, minf(line.kw(), town_kw))
	wasted_kw = surplus - sold_kw
	contract_kw = minf(sold_kw, float(contract.get("kw", 0.0)))
	var supplied := sold_kw / town_kw if town_kw > 0.0 else 0.0
	spot_price = price_at(float(env.price_kwh), supplied)
	income_h = contract_kw * float(contract.get("price", 0.0)) + (sold_kw - contract_kw) * spot_price
	sold_kwh += sold_kw * dt
	if first and sold_kwh > 0.0:
		evs.append({"type": &"town_first_power", "kw": sold_kw, "price": spot_price})
	share += (supplied - share) * (1.0 - exp(-dt / SHARE_TAU_H))
	var penalty := _step_contract(dt, now, evs)
	_step_stage(now, evs)
	_step_pleas(now, env, evs)
	return {"income": income_h * dt, "penalty": penalty, "events": evs}


## Abrechnung des Vertrags; gibt die Strafe für diesen Schritt zurück.
func _step_contract(dt: float, now: float, evs: Array[Dictionary]) -> float:
	if contract.is_empty():
		return 0.0
	var gap := float(contract.kw) - contract_kw
	contract.win_h = float(contract.win_h) + dt
	contract.missing = float(contract.missing) + gap * dt
	contract.gap_h = float(contract.gap_h) + dt if gap > float(contract.kw) * 0.02 else 0.0
	if float(contract.gap_h) >= WARN_AFTER_H and not bool(contract.warned):
		contract.warned = true
		evs.append({"type": &"town_short", "kw": contract.kw, "gap_kw": gap})
	if float(contract.win_h) < WINDOW_H - 0.0001:
		return 0.0
	var missing := float(contract.missing)
	var served := 1.0 - missing / (float(contract.kw) * float(contract.win_h))
	contract.win_h = 0.0
	contract.missing = 0.0
	contract.warned = false
	if served >= RELIABLE:
		contract.good = int(contract.good) + 1
		contract.strikes = maxi(int(contract.strikes) - 1, 0)
		_trust(TRUST_DAY)
		return 0.0
	contract.good = 0
	contract.strikes = int(contract.strikes) + 1
	_trust(TRUST_STRIKE)
	var penalty := missing * float(contract.price) * PENALTY
	evs.append({"type": &"town_penalty", "served": served, "penalty": penalty, "strikes": contract.strikes, "max": MAX_STRIKES})
	if int(contract.strikes) >= MAX_STRIKES:
		evs.append({"type": &"town_contract_lost", "kw": contract.kw, "hours": BLOCK_H})
		contract = {}
		blocked_until = now + BLOCK_H
		_trust(TRUST_LOST)
	return penalty


## Stufe zu einem Anteil; have ist die jetzige, sie hält etwas länger, als sie zum Erreichen brauchte.
func stage_for(value: float, have := 0) -> int:
	var s := clampi(have, 0, stage_at.size())
	while s < stage_at.size() and value >= stage_at[s]:
		s += 1
	while s > 0 and value < stage_at[s - 1] * STAGE_KEEP:
		s -= 1
	return s


func _step_stage(now: float, evs: Array[Dictionary]) -> void:
	var s := stage_for(share, stage)
	if s == stage:
		return
	var up := s > stage
	stage = s
	evs.append({"type": &"town_stage", "stage": s, "up": up, "first": s > best_stage, "share": share})
	best_stage = maxi(best_stage, s)
	if up and next_plea_h < 0.0:
		next_plea_h = now + FIRST_PLEA_H
	if s >= ALL_OF_IT and powered_h < 0.0:
		powered_h = now
		evs.append({"type": &"town_powered", "share": share})


# --- Bitten des Bürgermeisters -----------------------------------------------------------

func _step_pleas(now: float, env: Dictionary, evs: Array[Dictionary]) -> void:
	if not plea.is_empty():
		if now >= float(plea.until):
			evs.append(_settle(SILENT, now).event)
		return
	if pleas.is_empty() or stage <= 0 or not promise.is_empty():
		return
	var scarce := bool(env.get("scarce", false))
	var due := next_plea_h >= 0.0 and now >= next_plea_h
	if not due and not (scarce and now - last_plea_h >= URGENT_GAP_H):
		return
	var id := _pick(env, not due)
	if id != &"":
		evs.append(ask(id, now))


## Welche Bitte jetzt passt, zufällig nach Gewicht; only_urgent = nur solche, die mit Knappheit zu tun haben.
func _pick(env: Dictionary, only_urgent := false) -> StringName:
	var pool: Array[StringName] = []
	var total := 0.0
	for id: StringName in pleas:
		if eligible(id, env) and (not only_urgent or bool(pleas[id].get("urgent", false))):
			pool.append(id)
			total += _weight(id)
	var r := _rng.randf() * total
	for id in pool:
		r -= _weight(id)
		if r <= 0.0:
			return id
	return pool[-1] if not pool.is_empty() else &""


## Schon Gehörtes kommt seltener dran.
func _weight(id: StringName) -> float:
	return maxf(float(pleas[id].get("weight", 1.0)), 0.0) / (1.0 + 2.0 * int(asked.get(id, 0)))


func eligible(id: StringName, env: Dictionary) -> bool:
	var p: Dictionary = pleas.get(id, {})
	if p.is_empty() or stage < int(p.get("min_stage", 1)):
		return false
	if bool(p.get("once", false)) and asked.has(id):
		return false
	if bool(p.get("needs_training", false)) and not bool(env.get("training", false)):
		return false
	var from := float(p.get("from_h", 0.0))
	var to := float(p.get("to_h", 0.0))
	var h := fposmod(float(env.get("hour", 12.0)), 24.0)
	return is_equal_approx(from, to) or (h >= from and h < to if from < to else h >= from or h < to)


## Der Bürgermeister ruft an. Gibt das Ereignis dazu zurück.
func ask(id: StringName, now: float) -> Dictionary:
	plea = {"id": id, "asked": now, "until": now + float(pleas[id].get("answer_h", 6.0))}
	asked[id] = int(asked.get(id, 0)) + 1
	last_plea_h = now
	next_plea_h = now + _rng.randf_range(PLEA_GAP_H.x, PLEA_GAP_H.y)
	return _plea_event(&"town_plea", id, {"answer_h": float(pleas[id].get("answer_h", 6.0))})


## Antwort auf die offene Bitte: {"ok", "event", "cash"}
func answer(yes: bool, now: float) -> Dictionary:
	if plea.is_empty():
		return {"ok": false, "reason": "The mayor has hung up"}
	return _settle(YES if yes else NO, now)


func _settle(how: StringName, now: float) -> Dictionary:
	var id := StringName(plea.id)
	var p: Dictionary = pleas.get(id, {})
	plea = {}
	last_plea_h = now
	_trust(float(p.get("trust_%s" % how, 0.0)))
	var hours := float(p.get("lasts_h", 0.0))
	if how == YES and hours > 0.0:
		promise = {"id": id, "from": now, "until": now + hours, "training": clampf(float(p.get("training", 1.0)), 0.1, 1.0),
			"price": maxf(float(p.get("price", 1.0)), 0.0)}
	return {"ok": true, "cash": float(p.get("cash", 0.0)) if how == YES else 0.0,
		"event": _plea_event(&"town_answer", id, {"answer": how, "hours": hours if how == YES else 0.0,
			"trust": float(p.get("trust_%s" % how, 0.0)), "mood": float(p.get("mood_%s" % how, 0.0))})}


func _plea_event(type: StringName, id: StringName, extra: Dictionary) -> Dictionary:
	var p: Dictionary = pleas.get(id, {})
	var e := {"type": type, "id": id, "title": String(p.get("title", "")), "urgent": bool(p.get("urgent", false)),
		"text": String(p.get("text" if type == &"town_plea" else "%s_text" % extra.answer, ""))}
	if type == &"town_answer" and StringName(extra.answer) != SILENT:
		e.reply = String(p.get("%s_label" % extra.answer, ""))
	e.merge(extra)
	return e


func _trust(by: float) -> void:
	trust = clampf(trust + by, 0.0, 1.0)


# --- Entscheidungen der Spieler ----------------------------------------------------------

## Leer, wenn dieser Vertrag möglich ist; sonst der Grund (englisch, für tr()).
func contract_problem(kw: float, now: float) -> String:
	if not contract_sizes.has(kw):
		return "The town never offered that"
	if not contract.is_empty():
		return "You already have a contract with the town"
	if now < blocked_until:
		return "The town needs some time to trust you again"
	if line.kw() < kw:
		return "Your feed-in line is too thin for that"
	return ""


func sign_contract(kw: float, now: float) -> Dictionary:
	var problem := contract_problem(kw, now)
	if problem != "":
		return {"ok": false, "reason": problem}
	contract = {"kw": kw, "price": contract_price(), "since": now, "win_h": 0.0, "missing": 0.0, "gap_h": 0.0,
		"warned": false, "strikes": 0, "good": 0}
	return {"ok": true}


## Kündigen geht immer, die Stadt merkt es sich nur ein bisschen.
func cancel_contract() -> bool:
	if contract.is_empty():
		return false
	contract = {}
	_trust(TRUST_CANCEL)
	return true


## Leer, wenn eine dickere Leitung bestellt werden kann
func line_problem() -> String:
	if line.is_pending():
		return "The crew is already digging"
	return "" if not line.next().is_empty() else "The town has no thicker cable"


## Der Hebel bei der Feier am Rathaus: geht einmal, sobald das ganze Tal an euch hängt.
func can_switch() -> bool:
	return powered_h >= 0.0 and not is_switched()


func is_switched() -> bool:
	return switched_h != NEVER


func flip_switch(now: float) -> bool:
	if not can_switch():
		return false
	switched_h = now
	return true


## Zum Prüfen (--town-stage): Anteil und Stufe sofort setzen, ohne die Meldungen dazwischen. Ab ALL_OF_IT
## wartet die Feier.
func force_stage(s: int, now := 0.0) -> void:
	stage = clampi(s, 0, stage_at.size())
	best_stage = maxi(best_stage, stage)
	share = minf(stage_at[stage - 1] * 1.05, 1.0) if stage > 0 else 0.0
	powered_h = now if s >= ALL_OF_IT else -1.0
	switched_h = NEVER


# --- Speichern -------------------------------------------------------------------------

const PLAIN: Array[String] = ["sold_kw", "contract_kw", "wasted_kw", "spot_price", "income_h", "town_kw", "share", "trust",
	"sold_kwh", "powered_h", "switched_h", "blocked_until", "next_plea_h", "last_plea_h"]


func to_dict() -> Dictionary:
	var d := {"line": line.to_dict(), "stage": stage, "best_stage": best_stage, "contract": contract.duplicate(), "plea": plea.duplicate(),
		"promise": promise.duplicate(), "asked": asked.duplicate(), "rng": str(_rng.state)}   # als Text: JSON kürzt große Zahlen
	for key in PLAIN:
		d[key] = get(key)
	return d


func load_dict(d: Dictionary) -> void:
	line.load_dict(d.get("line", {}))
	stage = clampi(int(d.get("stage", 0)), 0, stage_at.size())
	best_stage = maxi(int(d.get("best_stage", 0)), stage)
	contract = (d.get("contract", {}) as Dictionary).duplicate()
	plea = (d.get("plea", {}) as Dictionary).duplicate()
	if not plea.is_empty() and not pleas.has(StringName(plea.get("id", &""))):
		plea = {}                    # Bitte aus einem anderen Stand, die es nicht mehr gibt
	promise = (d.get("promise", {}) as Dictionary).duplicate()
	asked.clear()
	var old: Dictionary = d.get("asked", {})
	for id in old:
		asked[StringName(id)] = int(old[id])
	var fresh := {"trust": 0.5, "powered_h": -1.0, "switched_h": NEVER, "blocked_until": -1.0, "next_plea_h": -1.0, "last_plea_h": -1000.0}
	for key in PLAIN:
		set(key, float(d.get(key, fresh.get(key, 0.0))))
	if d.has("rng"):
		_rng.state = String(d.rng).to_int()
