class_name InferenceMarket
extends RefCounted
## Kunden des veröffentlichten Modells: Endnutzer (Gratis-Stufe und Abo) und Entwickler (API).
## Nachfrage hängt von Modellqualität und Preis ab; Preisänderungen wirken verzögert.
## Reicht die Inferenz-Rechenleistung nicht, sinkt der Service und Kunden wandern ab.

## Bezugsgrößen zu Spielbeginn: bei diesen Werten gelten die Grundzahlen.
## Im Spiel verschieben die Konkurrenten sie (ref_quality, ref_sub_price, ref_api_price).
const REF_QUALITY := 50.0
const REF_SUB_PRICE := 10.0   ## € pro Monat
const REF_API_PRICE := 2.0    ## € pro 1 Mio. Tokens
## Erreichbare Nutzer und Entwickler bei Bezugsqualität und -preis
const BASE_USERS := 1500.0
const BASE_DEVS := 40.0
## Anteil Zahlender bei Bezugspreis (mit Gratis-Stufe)
const BASE_CONVERSION := 0.07
## Ohne Gratis-Stufe zahlt jeder, aber viel weniger Leute probieren es aus
const NO_FREE_REACH := 0.12
## Wie stark der Preis zieht: über dem fairen Preis laufen Kunden schneller weg, als der Preis steigt (> 1), darunter
## kommen mehr Kunden, aber weniger Umsatz (< 1). So lohnt sich weder Wucher noch Verramschen.
const DEAR_SUB := 1.3
const DEAR_API := 1.2
const CHEAP := 0.8
## Mehr als geschenkt geht nicht: so viel Zulauf bringt höchstens der Preis
const FREE_PULL := 3.0
## Wachstum pro Spielstunde (Mundpropaganda) und Grundzulauf
const USER_GROWTH := 0.25
const DEV_GROWTH := 0.12
const ORGANIC_USERS := 3.0
const ORGANIC_DEVS := 0.15
## Startschub bei Veröffentlichung und Presseschub bei jeder neuen Generation
const LAUNCH_USERS := 30.0
const LAUNCH_DEVS := 2.0
const PRESS_USERS := 20.0
const PRESS_DEVS := 1.0
## Verbrauch in Mio. Tokens pro Stunde und Durchsatz pro CE-Stunde
const USER_TOKENS := 0.02
const DEV_TOKENS := 0.12
const TOKENS_PER_CE := 2.0
## Zeitkonstanten (Spielstunden): Preiswahrnehmung und Umstieg ins Abo
const PRICE_LAG_H := 4.0
const SUB_LAG_H := 2.0
## Abwanderung pro Stunde bei vollständig fehlendem Service
const OUTAGE_CHURN := 0.4
const HOURS_PER_MONTH := 720.0
## Skandal nach einem fehlerhaften Release: Dauer, Abschlussquote währenddessen, Nutzerverlust
const SCANDAL_H := 48.0
const SCANDAL_TRUST := 0.5
const SCANDAL_LOSS := 0.15
## Marktschock durch ein Überraschungs-Release der Konkurrenz: Nutzer- und Entwicklerverlust
const SHOCK_USERS := 0.08
const SHOCK_DEVS := 0.15

var released := false
var model_name := ""
var quality := 0.0
var free_tier := true
var sub_price := 12.0
var api_price := 2.0
## Wahrgenommene Preise, laufen den echten hinterher
var seen_sub_price := 12.0
var seen_api_price := 2.0
var users := 0.0
var subscribers := 0.0
var devs := 0.0
## Anteil der Nachfrage, der bedient wird (0–1)
var service := 1.0
## Bediente Tokens pro Stunde (Mio.)
var served_tokens := 0.0
## Faktoren aus dem Tech Tree: Tokens pro CE und Abschlussquote (Vertrauen)
var efficiency := 1.0
var trust := 1.0
## Restdauer eines Skandals in Spielstunden (senkt die Abschlussquote)
var scandal_h := 0.0
## Erste Plätze in Benchmarks (setzt GameSim aus BenchSuite): Faktor auf die Nachfrage und
## Aufschlag, den Kunden auf den Marktpreis hinnehmen
var crown_demand := 1.0
var crown_premium := 0.0
## Aktuelle Vergleichswerte des Markts (setzt die GameSim aus RivalMarket)
var ref_quality := REF_QUALITY
## Faktor auf das Nutzerpotenzial (viraler Moment); setzt GameSim aus den Ereignissen
var demand_boost := 1.0
var ref_sub_price := REF_SUB_PRICE
var ref_api_price := REF_API_PRICE


## Veröffentlicht ein Modell (oder ein besseres Update). Gibt den Startschub nur beim ersten Mal,
## danach mit press einen kleineren Presseschub (neue Generation).
func release(name: String, q: float, press := false) -> void:
	model_name = name
	quality = maxf(quality, q) if released else q
	if not released:
		released = true
		users += LAUNCH_USERS
		devs += LAUNCH_DEVS
	elif press:
		users += PRESS_USERS
		devs += PRESS_DEVS


## Peinlicher Release: ein Teil der Nutzer geht, und eine Weile schließt kaum jemand ab.
func scandal() -> void:
	scandal_h = SCANDAL_H
	users *= 1.0 - SCANDAL_LOSS
	subscribers *= 1.0 - SCANDAL_LOSS
	devs *= 1.0 - SCANDAL_LOSS


## Die Konkurrenz bringt etwas Besseres zum Kampfpreis: ein Teil der Kunden probiert es aus.
func shock() -> void:
	users *= 1.0 - SHOCK_USERS
	subscribers *= 1.0 - SHOCK_USERS
	devs *= 1.0 - SHOCK_DEVS


## Durchsatz in Mio. Tokens pro CE-Stunde.
func tokens_per_ce() -> float:
	return TOKENS_PER_CE * maxf(efficiency, 0.1)


func set_prices(sub: float, api: float) -> void:
	sub_price = clampf(sub, 0.0, 500.0)
	api_price = clampf(api, 0.0, 100.0)


## Preis, den Kunden bei uns für normal halten: Marktpreis plus Aufschlag für erste Plätze
func fair_sub_price() -> float:
	return ref_sub_price * (1.0 + crown_premium)


func fair_api_price() -> float:
	return ref_api_price * (1.0 + crown_premium)


## Zulauf durch den Preis, 1 beim fairen Preis
static func price_pull(fair: float, seen: float, dear: float) -> float:
	if seen <= 0.01:
		return FREE_PULL
	return minf(pow(fair / seen, dear if seen > fair else CHEAP), FREE_PULL)


func _quality_factor(power: float) -> float:
	return pow(maxf(quality, 0.0) / maxf(ref_quality, 1.0), power)


## Anteil der Nutzer, die ein Abo abschließen (mit Gratis-Stufe).
func conversion() -> float:
	if seen_sub_price <= 0.01:
		return 0.6
	var t := trust * (SCANDAL_TRUST if scandal_h > 0.0 else 1.0)
	var price := pow(fair_sub_price() / seen_sub_price, DEAR_SUB if seen_sub_price > fair_sub_price() else CHEAP)
	return clampf(BASE_CONVERSION * t * price * _quality_factor(0.5), 0.0, 0.6)


func potential_users() -> float:
	if not released:
		return 0.0
	var p := BASE_USERS * _quality_factor(1.5)
	if not free_tier:
		p *= NO_FREE_REACH * price_pull(fair_sub_price(), seen_sub_price, DEAR_SUB)
	return p * demand_boost * crown_demand


func potential_devs() -> float:
	if not released:
		return 0.0
	return BASE_DEVS * _quality_factor(2.0) * price_pull(fair_api_price(), seen_api_price, DEAR_API) * demand_boost * crown_demand


## Tokenbedarf in Mio. pro Stunde.
func demand_tokens() -> float:
	return users * USER_TOKENS + devs * DEV_TOKENS


## Benötigte Inferenz-Rechenleistung in CE für vollen Service.
func demand_ce() -> float:
	return demand_tokens() / tokens_per_ce()


## Monatlich wiederkehrender Umsatz in Euro (Abos plus hochgerechnete API-Nutzung).
func mrr() -> float:
	return subscribers * sub_price + devs * DEV_TOKENS * service * HOURS_PER_MONTH * api_price


## Schlechte Presse: ein Anteil der Kunden geht. Gibt die Zahl der verlorenen Nutzer zurück.
func lose(frac: float) -> float:
	var f := clampf(frac, 0.0, 1.0)
	var lost := users * f
	users -= lost
	subscribers *= 1.0 - f
	devs *= 1.0 - f
	return lost


## Ein Schritt mit capacity_ce Inferenz-Leistung.
## Gibt {"used_ce", "abo", "api"} zurück (Einnahmen in Euro für diesen Schritt).
func step(dt_h: float, capacity_ce: float) -> Dictionary:
	if not released:
		service = 1.0
		served_tokens = 0.0
		return {"used_ce": 0.0, "abo": 0.0, "api": 0.0}
	scandal_h = maxf(0.0, scandal_h - dt_h)
	var lag := 1.0 - exp(-dt_h / PRICE_LAG_H)
	seen_sub_price += (sub_price - seen_sub_price) * lag
	seen_api_price += (api_price - seen_api_price) * lag

	var demand := demand_tokens()
	var cap := maxf(capacity_ce, 0.0) * tokens_per_ce()
	service = 1.0 if demand <= 0.0001 else clampf(cap / demand, 0.0, 1.0)
	served_tokens = minf(demand, cap)

	var income_api := devs * DEV_TOKENS * service * api_price * dt_h
	var income_abo := subscribers * sub_price / HOURS_PER_MONTH * dt_h

	users = _grown(users, potential_users(), USER_GROWTH * (1.0 if free_tier else 0.5), ORGANIC_USERS, dt_h)
	var target_subs := users * conversion() if free_tier else users
	subscribers += (target_subs - subscribers) * (1.0 - exp(-dt_h / SUB_LAG_H))
	devs = _grown(devs, potential_devs(), DEV_GROWTH, ORGANIC_DEVS, dt_h)

	return {"used_ce": served_tokens / tokens_per_ce(), "abo": income_abo, "api": income_api}


## Kundengruppe n nach einem Schritt: logistisches Wachstum Richtung Potenzial p, gebremst durch
## schlechten Service, der außerdem Kunden vertreibt.
func _grown(n: float, p: float, growth: float, organic: float, dt_h: float) -> float:
	n += _logistic(n, p, growth * service, organic * service, dt_h)
	n -= n * OUTAGE_CHURN * (1.0 - service) * dt_h
	return maxf(n, 0.0)


## Änderung einer Population n mit Potenzial p: Wachstum r, Grundzulauf organic.
## Über dem Potenzial schrumpft sie (z. B. nach einer Preiserhöhung).
static func _logistic(n: float, p: float, r: float, organic: float, dt_h: float) -> float:
	if p <= 0.001:
		return -n * 0.1 * dt_h
	var d := r * n * (1.0 - n / p) * dt_h
	if n < p:
		d += organic * (1.0 - n / p) * dt_h
	return maxf(d, -n)


func to_dict() -> Dictionary:
	return {"released": released, "model_name": model_name, "quality": quality, "free_tier": free_tier,
		"sub_price": sub_price, "api_price": api_price, "seen_sub": seen_sub_price, "seen_api": seen_api_price,
		"users": users, "subscribers": subscribers, "devs": devs, "scandal_h": scandal_h}


func load_dict(d: Dictionary) -> void:
	released = bool(d.get("released", false))
	model_name = String(d.get("model_name", ""))
	quality = float(d.get("quality", 0.0))
	free_tier = bool(d.get("free_tier", true))
	sub_price = float(d.get("sub_price", sub_price))
	api_price = float(d.get("api_price", api_price))
	seen_sub_price = float(d.get("seen_sub", sub_price))
	seen_api_price = float(d.get("seen_api", api_price))
	users = float(d.get("users", 0.0))
	subscribers = float(d.get("subscribers", 0.0))
	devs = float(d.get("devs", 0.0))
	scandal_h = float(d.get("scandal_h", 0.0))
