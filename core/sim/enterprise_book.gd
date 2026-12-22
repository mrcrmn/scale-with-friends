class_name EnterpriseBook
extends RefCounted
## Firmenkunden: Anfragen mit reservierter Rechenleistung, Monatspreis, SLA (Verfügbarkeit) und
## Mindestqualität. Verträge werden vor Endnutzern und Entwicklern bedient. Liegt die Verfügbarkeit
## eines Vertragstags unter dem SLA, gibt es eine Gutschrift; nach drei Verstößen kündigt die Firma.

## Erste Anfrage nach der Freischaltung, danach im Abstand von LEAD_EVERY_H (Spielstunden)
const FIRST_AFTER_H := 3.0
const LEAD_EVERY_H := Vector2(5.0, 9.0)
## So lange bleibt eine Anfrage offen, höchstens MAX_LEADS gleichzeitig
const LEAD_TTL_H := 18.0
const MAX_LEADS := 3
## Reservierte Rechenleistung je Anfrage (CE), wächst mit jedem Vertrag um GROWTH
const NEED_CE := Vector2(5.0, 16.0)
const GROWTH := 0.08
## Preis je CE und Monat; strengeres SLA zahlt mehr
const PRICE_PER_CE := Vector2(380.0, 520.0)
## Mengenrabatt: Aufträge über NEED_CE.y drücken den Preis je CE mit diesem Exponenten
const VOLUME_DISCOUNT := 0.3
const SLAS: Array[float] = [0.95, 0.98, 0.99]
const SLA_PRICE: Array[float] = [1.0, 1.15, 1.3]
## Mindestqualität: Grundwert plus je unterschriebenem Vertrag, mit etwas Streuung
const MIN_Q_BASE := 40.0
const MIN_Q_STEP := 2.5
const MIN_Q_SPREAD := 4.0
const MIN_Q_CAP := 120.0
## Gutschrift je Verstoß als Anteil eines Monatspreises; so viele Verstöße bis zur Kündigung
const PENALTY := 0.25
const MAX_STRIKES := 3
## Länge eines Vertragstags, über den die Verfügbarkeit gemittelt wird
const WINDOW_H := 24.0
## Vertrieb: Anfragen kommen je Skillpunkt so viel schneller und sind so viel größer
const SALES_PACE := 0.25
const SALES_SIZE := 0.1
const HOURS_PER_MONTH := 720.0
## Großkunden melden sich, sobald das Rechenzentrum läuft (titans): dieser Anteil der Anfragen, mit
## reservierter Leistung, Wachstum je Abschluss, Preis je CE und Mindestqualität
const TITAN_SHARE := 0.45
const TITAN_CE := Vector2(800.0, 3200.0)
const TITAN_GROWTH := 0.12
const TITAN_PRICE := Vector2(55.0, 75.0)
const TITAN_MIN_Q := Vector2(100.0, 150.0)

## Parodienamen, keine echten Firmen
const COMPANIES: Array[String] = [
	"Synergy Bakery Group", "Paperclip Maximizers Inc.", "Blockchain Insurance AG", "Disruptive Dentists",
	"Cloud Nine Logistics", "Hyperloop Lawn Care", "Agile Accountants", "Quantum Socks",
	"Pivot & Partners", "Moonshot Mortgages", "Data Lake Fishing Co.", "Unicorn Kitchens",
	"Legacy Bank of Valley County", "Thought Leaders LLC", "Big Cheese Dairies", "Infinite Scroll Media",
	"Lean Startup Bakery", "Growth Hackers Gym", "Stealth Mode Sandwiches", "Web Three Plumbing",
	"Kombucha Analytics", "Second Breakfast Software", "Exit Strategy Travel", "Hockey Stick Fitness",
]

## Großkunden, ebenfalls erfunden
const TITANS: Array[String] = [
	"Department of Paperwork", "Globex Airlines", "MegaMart Self-Checkout", "Ministry of Silly Forms",
	"The Other Search Engine", "Intergalactic Insurance", "National Weather Guessers", "Mid-Sized Pharma",
	"Streaming Service No. 9", "Overnight Parcel Tossers", "Bank of Too Big", "Trans-Valley Railways",
]

var enabled := false
## Fragen auch Großkunden an? Setzt die Simulation, sobald das Rechenzentrum läuft
var titans := false
## Abgeschlossene Großverträge (die nächsten werden größer)
var titans_signed := 0
## Offene Anfragen: {"id", "company", "ce", "price", "sla", "min_q", "expires"}
var leads: Array = []
## Verträge: {"id", "company", "ce", "price", "sla", "since", "strikes", "win_h", "win_ok", "uptime", "service"}
var contracts: Array = []
## Unterschriebene Verträge insgesamt und gekündigte
var signed := 0
var lost := 0
var _next_lead := -1.0
var _next_id := 1
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value * 7919 + 17


func paying() -> int:
	return contracts.size()


func reserved_ce() -> float:
	var sum := 0.0
	for c: Dictionary in contracts:
		sum += float(c.ce)
	return sum


## Monatsumsatz aller Verträge.
func mrr() -> float:
	var sum := 0.0
	for c: Dictionary in contracts:
		sum += float(c.price)
	return sum


func find_lead(id: int) -> int:
	for i in leads.size():
		if int(leads[i].id) == id:
			return i
	return -1


## Nimmt eine Anfrage an. quality ist die Qualität des Live-Modells.
func accept(id: int, quality: float, now: float) -> Dictionary:
	var i := find_lead(id)
	if i < 0:
		return {"ok": false, "reason": "This request is gone"}
	var l: Dictionary = leads[i]
	if quality < float(l.min_q):
		return {"ok": false, "reason": "They want a model with quality %d" % int(l.min_q)}
	leads.remove_at(i)
	var c := {"id": l.id, "company": l.company, "ce": l.ce, "price": l.price, "sla": l.sla, "since": now,
		"strikes": 0, "win_h": 0.0, "win_ok": 0.0, "uptime": 1.0, "service": 1.0}
	contracts.append(c)
	if bool(l.get("titan", false)):
		c.titan = true
		titans_signed += 1
	else:
		signed += 1
	return {"ok": true, "contract": c.duplicate()}


func decline(id: int) -> bool:
	var i := find_lead(id)
	if i < 0:
		return false
	leads.remove_at(i)
	return true


## Ein Schritt. capacity_ce ist die Inferenz-Leistung, die Verträge zuerst bekommen.
## Gibt {"used_ce", "income", "credit", "events"} zurück (Euro für diesen Schritt, ohne Skalierung).
func step(dt_h: float, now: float, capacity_ce: float, quality: float, sales_skill := 0.0) -> Dictionary:
	var evs: Array[Dictionary] = []
	if not enabled:
		return {"used_ce": 0.0, "income": 0.0, "credit": 0.0, "events": evs}
	_step_leads(now, quality, sales_skill, evs)

	var left := maxf(capacity_ce, 0.0)
	var used := 0.0
	var income := 0.0
	var credit := 0.0
	var gone: Array[int] = []
	for i in contracts.size():
		var c: Dictionary = contracts[i]
		var need := float(c.ce)
		var s := 1.0 if need <= 0.0001 else clampf(left / need, 0.0, 1.0)
		left -= need * s
		used += need * s
		c.service = s
		c.win_h = float(c.win_h) + dt_h
		c.win_ok = float(c.win_ok) + s * dt_h
		income += float(c.price) / HOURS_PER_MONTH * dt_h
		if float(c.win_h) >= WINDOW_H - 0.0001:
			c.uptime = float(c.win_ok) / float(c.win_h)
			c.win_h = 0.0
			c.win_ok = 0.0
			if float(c.uptime) + 0.0001 < float(c.sla):
				c.strikes = int(c.strikes) + 1
				var cr := float(c.price) * PENALTY
				credit += cr
				evs.append({"type": &"sla_breach", "company": c.company, "uptime": c.uptime, "sla": c.sla,
					"credit": cr, "strikes": c.strikes, "max": MAX_STRIKES})
				if int(c.strikes) >= MAX_STRIKES:
					gone.append(i)
	gone.reverse()
	for i: int in gone:
		var c: Dictionary = contracts[i]
		contracts.remove_at(i)
		lost += 1
		evs.append({"type": &"contract_lost", "company": c.company, "mrr": c.price})
	return {"used_ce": used, "income": income, "credit": credit, "events": evs}


func _step_leads(now: float, quality: float, sales_skill: float, evs: Array[Dictionary]) -> void:
	for i in range(leads.size() - 1, -1, -1):
		if now >= float(leads[i].expires):
			evs.append({"type": &"lead_expired", "company": leads[i].company})
			leads.remove_at(i)
	if _next_lead < 0.0:
		_next_lead = now + FIRST_AFTER_H
	if now < _next_lead:
		return
	_next_lead = now + _rng.randf_range(LEAD_EVERY_H.x, LEAD_EVERY_H.y) / (1.0 + SALES_PACE * maxf(sales_skill, 0.0))
	if leads.size() >= MAX_LEADS:
		return
	var l := make_titan(now) if titans and _rng.randf() < TITAN_SHARE else make_lead(now, sales_skill)
	leads.append(l)
	evs.append({"type": &"lead_new", "lead": l.duplicate(), "fits": quality >= float(l.min_q)})


func make_lead(now: float, sales_skill := 0.0) -> Dictionary:
	var tier := _rng.randi_range(0, SLAS.size() - 1)
	var size := (1.0 + GROWTH * signed) * (1.0 + SALES_SIZE * maxf(sales_skill, 0.0))
	var ce := roundf(_rng.randf_range(NEED_CE.x, NEED_CE.y) * size)
	var volume := pow(maxf(ce / NEED_CE.y, 1.0), -VOLUME_DISCOUNT)
	var price := snappedf(ce * volume * _rng.randf_range(PRICE_PER_CE.x, PRICE_PER_CE.y) * SLA_PRICE[tier], 50.0)
	var min_q := roundf(clampf(MIN_Q_BASE + MIN_Q_STEP * signed + _rng.randf_range(-MIN_Q_SPREAD, MIN_Q_SPREAD), 0.0, MIN_Q_CAP))
	var l := {"id": _next_id, "company": _company(), "ce": ce, "price": price, "sla": SLAS[tier],
		"min_q": min_q, "expires": now + LEAD_TTL_H}
	_next_id += 1
	return l


## Anfrage eines Großkunden: viel Leistung am Stück, kleiner Preis je CE, hohe Ansprüche.
func make_titan(now: float) -> Dictionary:
	var tier := _rng.randi_range(0, SLAS.size() - 1)
	var ce := snappedf(_rng.randf_range(TITAN_CE.x, TITAN_CE.y) * (1.0 + TITAN_GROWTH * titans_signed), 50.0)
	var price := snappedf(ce * _rng.randf_range(TITAN_PRICE.x, TITAN_PRICE.y) * SLA_PRICE[tier], 500.0)
	var l := {"id": _next_id, "company": _company(TITANS), "ce": ce, "price": price, "sla": SLAS[tier],
		"min_q": roundf(_rng.randf_range(TITAN_MIN_Q.x, TITAN_MIN_Q.y)), "expires": now + LEAD_TTL_H, "titan": true}
	_next_id += 1
	return l


## Ein Name, der gerade weder anfragt noch Kunde ist.
func _company(names := COMPANIES) -> String:
	var taken := {}
	for x: Dictionary in leads + contracts:
		taken[x.company] = true
	var free := names.filter(func(n: String) -> bool: return not taken.has(n))
	if free.is_empty():
		return "%s %d" % [names[_rng.randi() % names.size()], _next_id]
	return free[_rng.randi() % free.size()]


func to_dict() -> Dictionary:
	return {"enabled": enabled, "leads": leads.duplicate(true), "contracts": contracts.duplicate(true),
		"signed": signed, "titans_signed": titans_signed, "lost": lost, "next": _next_lead, "next_id": _next_id, "rng": _rng.state}


func load_dict(d: Dictionary) -> void:
	enabled = bool(d.get("enabled", false))
	leads = (d.get("leads", []) as Array).duplicate(true)
	contracts = (d.get("contracts", []) as Array).duplicate(true)
	for x: Dictionary in leads + contracts:
		x.id = int(x.get("id", 0))
	signed = int(d.get("signed", contracts.size()))
	titans_signed = int(d.get("titans_signed", 0))
	lost = int(d.get("lost", 0))
	_next_lead = float(d.get("next", -1.0))
	_next_id = int(d.get("next_id", 1))
	if d.has("rng"):
		_rng.state = int(d.rng)
