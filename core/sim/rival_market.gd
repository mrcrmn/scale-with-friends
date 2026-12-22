class_name RivalMarket
extends RefCounted
## KI-Konkurrenten mit eigener Strategie (siehe RivalData): Ankündigungen, Releases,
## Vorstandsdrama, Preiskampf und Marktschock. Läuft nur auf dem Host.
##
## Liefert dem InferenceMarket die Vergleichswerte (Qualität der Spitze, Marktpreise).
## Sie sind auf die Startwerte normiert: zu Spielbeginn gelten genau die Bezugsgrößen
## des Markts, danach verschieben Releases und Preiskämpfe die Nachfrage.
## Eigener Zufallsgenerator, damit Konkurrenten den übrigen Spielverlauf nicht verändern.

const HYPE := &"hype"
const CHEAP := &"cheap"
const SAFETY := &"safety"
const EDGY := &"edgy"
## Reaktionszeit der Platzhirsche im Preiskampf (Spielstunden nach dem Marktschock)
const REACT_H := 8.0
## Nach einem Release erholen sich gesenkte Preise um diesen Anteil Richtung Startpreis
const PRICE_RECOVERY := 0.5
## Varianten der Hype- und Drama-Meldungen (Texte in PhoneFeed)
const TEASERS := 4
const DRAMAS := 3
const REFUSALS := 4
const PAUSES := 2
const POSTS := 3
const SCANDALS := 4
## Zähler dazu im Zustand eines Labs (−1 = noch keine gezeigt)
const COUNTERS: Array[String] = ["teaser", "drama", "quip", "post", "scandal"]
## safety: Seiten der System Card beim ersten Release, Wachstum je Version
const CARD_PAGES := 120.0
const CARD_GROWTH := 1.35
## edgy: Lieferung zwischen diesen Vielfachen von release_every_h nach der Kurznachricht
const EDGY_DUE_MIN := 0.2
const EDGY_DUE_MAX := 2.0
## Marktanteil: Gewicht von Qualität und Preis in der Attraktivität
const SHARE_Q_POWER := 2.0
const SHARE_PRICE_POWER := 0.4
## Bekanntheit des eigenen Labs: Grundwert und Nutzer bis zur vollen Bekanntheit
const PLAYER_BRAND := 0.02
const PLAYER_BRAND_USERS := 20000.0

## Zustände: Konfiguration plus version, quality, sub, api, brand, next_h, deliver_h,
## promised, react_h, teaser, drama, delayed (1, sobald die laufende Ankündigung schon verschoben wurde),
## quip, post, scandal (Zähler der Meldungsvarianten)
var rivals: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
## Startwerte für die Normierung
var base_quality := 0.0
var base_sub := 0.0
var base_api := 0.0
## Das eigene Lab aus Sicht der Konkurrenz (watch), Qualität 0 = noch kein Modell
var player_quality := 0.0
var mercy := 0.0


## configs: Dictionaries aus SimConfig.rival_dict (bzw. der Test-Fixture).
func _init(configs: Array = [], seed := 1) -> void:
	rng.seed = hash(seed * 7919 + 17)
	for c: Dictionary in configs:
		var r := c.duplicate(true)
		r.id = StringName(r.get("id", &""))
		r.strategy = StringName(r.get("strategy", HYPE))
		r.version = int(r.get("start_version", 1))
		r.quality = float(r.get("start_quality", 50.0))
		r.start_sub = float(r.get("sub_price", 10.0))
		r.start_api = float(r.get("api_price", 2.0))
		r.sub = r.start_sub
		r.api = r.start_api
		r.brand = float(r.get("brand", 0.5))
		r.start_brand = r.brand
		r.next_h = maxf(0.0, float(r.get("first_h", 24.0)) + _jitter(r))
		r.deliver_h = -1.0
		if r.strategy == SAFETY:
			# Releases im festen Takt, dazwischen Verweigerungs-Meldungen
			r.deliver_h = r.next_h
			r.next_h = maxf(float(r.get("announce_every_h", 0.0)), 1.0) * 0.5
		r.promised = 0.0
		r.react_h = -1.0
		r.delayed = 0
		for counter: String in COUNTERS:
			r[counter] = -1
		rivals.append(r)
	if not rivals.is_empty():
		base_quality = frontier()
		base_sub = _mean("sub")
		base_api = _mean("api")


func _jitter(r: Dictionary) -> float:
	var j := float(r.get("release_jitter_h", 0.0))
	return rng.randf_range(-j, j) if j > 0.0 else 0.0


func _mean(key: String) -> float:
	var sum := 0.0
	for r: Dictionary in rivals:
		sum += float(r[key])
	return sum / maxf(rivals.size(), 1)


## Beste Qualität unter den Konkurrenten (ohne except).
func frontier(except := &"") -> float:
	var best := 0.0
	for r: Dictionary in rivals:
		if r.id != except:
			best = maxf(best, float(r.quality))
	return best


func find(id: StringName) -> Dictionary:
	for r: Dictionary in rivals:
		if r.id == id:
			return r
	return {}


# --- Vergleichswerte für den Markt ---------------------------------------------------

func ref_quality() -> float:
	if base_quality <= 0.0:
		return InferenceMarket.REF_QUALITY
	return InferenceMarket.REF_QUALITY * frontier() / base_quality


func ref_sub_price() -> float:
	if base_sub <= 0.0:
		return InferenceMarket.REF_SUB_PRICE
	return InferenceMarket.REF_SUB_PRICE * _mean("sub") / base_sub


func ref_api_price() -> float:
	if base_api <= 0.0:
		return InferenceMarket.REF_API_PRICE
	return InferenceMarket.REF_API_PRICE * _mean("api") / base_api


static func model_label(r: Dictionary, version := -1) -> String:
	return "%s %d" % [r.get("model_name", ""), int(r.version) if version < 0 else version]


## Name des Modells, an dem das Lab gerade arbeitet
static func next_label(r: Dictionary) -> String:
	return model_label(r, int(r.version) + 1)


# --- Takt ------------------------------------------------------------------------------

## Rückt die Konkurrenten auf Spielzeit now vor. Gibt Ereignisse zurück:
## rival_announced, rival_hype, rival_drama, rival_released (mit shock und gpu_buyout),
## rival_price_cut, rival_refusal, rival_safety_pause, rival_post, rival_scandal.
func step(now: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in rivals:
		match r.strategy:
			CHEAP:
				_step_cheap(r, now, out)
			SAFETY:
				_step_safety(r, now, out)
			EDGY:
				_step_edgy(r, now, out)
			_:
				_step_hype(r, now, out)
		if float(r.react_h) >= 0.0 and now >= float(r.react_h):
			r.react_h = -1.0
			_cut_prices(r)
			out.append(_event(r, &"rival_price_cut", {"sub": r.sub, "api": r.api}))
	return out


func _event(r: Dictionary, type: StringName, extra := {}) -> Dictionary:
	var e := {"type": type, "rival": r.id, "name": String(r.get("display_name", "")), "model": model_label(r),
		"strategy": r.strategy}
	e.merge(extra, true)
	return e


## Nächste Textvariante eines Zählers (teaser, drama, quip …), reihum
static func _turn(r: Dictionary, counter: String, variants: int) -> int:
	r[counter] = (int(r[counter]) + 1) % variants
	return r[counter]


## Setzt, wie gut das eigene Live-Modell ist und wie stark der Welpenschutz gerade wirkt.
func watch(quality: float, strength: float) -> void:
	player_quality = quality
	mercy = strength


## Qualitätssprung eines Releases: üblicher Zuwachs mit Welpenschutz, dazu die Aufholjagd
func _gain(r: Dictionary) -> float:
	var usual := rng.randf_range(float(r.gain_min), float(r.gain_max))
	return usual * RivalPace.pace(player_quality, ref_quality(), mercy) \
		+ RivalPace.catch_up(player_quality, float(r.quality), float(r.get("chase", 0.0)))


## Neue Version mit dem üblichen Qualitätssprung
func _next_version(r: Dictionary) -> void:
	r.quality = float(r.quality) + _gain(r)
	r.version = int(r.version) + 1


## Liefert das angekündigte Modell, sobald es fällig ist (Platzhirsch und Milliardärs-Lab).
func _deliver_promised(r: Dictionary, now: float, out: Array[Dictionary]) -> void:
	if float(r.deliver_h) < 0.0 or now < float(r.deliver_h):
		return
	var promised := float(r.promised)
	_next_version(r)
	r.promised = 0.0
	r.deliver_h = -1.0
	_recover(r)
	out.append(_released(r, {"promised": promised}))


## Platzhirsch: kündigt an, teasert, liefert später und meist weniger als versprochen.
func _step_hype(r: Dictionary, now: float, out: Array[Dictionary]) -> void:
	_deliver_promised(r, now, out)
	if now < float(r.next_h):
		return
	r.next_h = now + maxf(float(r.get("announce_every_h", 0.0)), 1.0)
	if float(r.deliver_h) < 0.0:
		r.promised = float(r.quality) + float(r.get("promise", 0.0))
		r.deliver_h = now + maxf(float(r.release_every_h) + _jitter(r), 1.0)
		r.delayed = 0
		out.append(_event(r, &"rival_announced", {"model": next_label(r), "promised": r.promised}))
	elif int(r.delayed) == 0 and rng.randf() < float(r.get("drama_chance", 0.0)):
		var delay := float(r.get("drama_delay_h", 24.0))
		r.deliver_h = float(r.deliver_h) + delay
		r.delayed = 1
		out.append(_event(r, &"rival_drama", {"model": next_label(r), "delay_h": delay,
			"variant": _turn(r, "drama", DRAMAS)}))
	else:
		out.append(_event(r, &"rival_hype", {"model": next_label(r), "variant": _turn(r, "teaser", TEASERS)}))


## Billiganbieter: still, dann ein Überraschungs-Release nahe der Spitze zu Kampfpreisen.
func _step_cheap(r: Dictionary, now: float, out: Array[Dictionary]) -> void:
	if now < float(r.next_h):
		return
	r.next_h = now + maxf(float(r.release_every_h) + _jitter(r), 1.0)
	var target := frontier(r.id) + rng.randf_range(float(r.get("catch_up_min", 0.0)), float(r.get("catch_up_max", 0.0)))
	r.quality = maxf(float(r.quality) + _gain(r), target)
	r.version = int(r.version) + 1
	_cut_prices(r)
	r.brand = minf(1.0, float(r.brand) + float(r.get("brand_gain", 0.0)))
	for o: Dictionary in rivals:
		if o.id != r.id and o.strategy != CHEAP:
			o.react_h = now + REACT_H
	out.append(_released(r, {"shock": true}))


## Sicherheits-Lab: liefert ohne Ankündigung, verweigert dazwischen Harmloses und pausiert
## Releases für noch eine Richtlinie.
func _step_safety(r: Dictionary, now: float, out: Array[Dictionary]) -> void:
	if now >= float(r.deliver_h):
		if int(r.delayed) == 0 and rng.randf() < float(r.get("drama_chance", 0.0)):
			var delay := float(r.get("drama_delay_h", 24.0))
			r.deliver_h = now + delay
			r.delayed = 1
			out.append(_event(r, &"rival_safety_pause", {"model": next_label(r),
				"delay_h": delay, "variant": _turn(r, "drama", PAUSES)}))
		else:
			_next_version(r)
			r.delayed = 0
			r.deliver_h = now + maxf(float(r.release_every_h) + _jitter(r), 1.0)
			_recover(r)
			var n := int(r.version) - int(r.get("start_version", 1)) - 1
			out.append(_released(r, {"pages": roundi(CARD_PAGES * pow(CARD_GROWTH, maxf(n, 0.0)))}))
	if now >= float(r.next_h):
		r.next_h = now + maxf(float(r.get("announce_every_h", 0.0)), 1.0)
		out.append(_event(r, &"rival_refusal", {"variant": _turn(r, "quip", REFUSALS)}))


## Milliardärs-Lab: Ankündigung per Kurznachricht, Lieferung irgendwann, Skandale zwischendurch.
func _step_edgy(r: Dictionary, now: float, out: Array[Dictionary]) -> void:
	_deliver_promised(r, now, out)
	if now < float(r.next_h):
		return
	r.next_h = now + maxf(float(r.get("announce_every_h", 0.0)), 1.0)
	var fresh := float(r.deliver_h) < 0.0
	if not fresh and rng.randf() < float(r.get("drama_chance", 0.0)):
		r.brand = float(r.brand) * (1.0 - float(r.get("brand_loss", 0.0)))
		for o: Dictionary in rivals:
			if o.strategy == SAFETY:
				o.brand = minf(1.0, float(o.brand) + float(o.get("brand_gain", 0.0)))
		out.append(_event(r, &"rival_scandal", {"variant": _turn(r, "scandal", SCANDALS)}))
		return
	if fresh:
		r.promised = float(r.quality) + float(r.get("promise", 0.0))
		r.deliver_h = now + maxf(float(r.release_every_h) * rng.randf_range(EDGY_DUE_MIN, EDGY_DUE_MAX), 1.0)
	out.append(_event(r, &"rival_post", {"model": next_label(r), "promised": r.promised,
		"variant": _turn(r, "post", POSTS), "fresh": fresh}))


## Nach einem Release erholen sich gesenkte Preise und verlorene Bekanntheit zur Hälfte.
func _recover(r: Dictionary) -> void:
	r.sub = float(r.sub) + (float(r.start_sub) - float(r.sub)) * PRICE_RECOVERY
	r.api = float(r.api) + (float(r.start_api) - float(r.api)) * PRICE_RECOVERY
	if float(r.brand) < float(r.start_brand):
		r.brand = float(r.brand) + (float(r.start_brand) - float(r.brand)) * PRICE_RECOVERY


func _released(r: Dictionary, extra := {}) -> Dictionary:
	var e := _event(r, &"rival_released", {"quality": r.quality, "promised": 0.0, "shock": false,
		"gpu_buyout": float(r.get("gpu_buyout", 0.5))})
	e.merge(extra, true)
	return e


func _cut_prices(r: Dictionary) -> void:
	var keep := 1.0 - float(r.get("price_cut", 0.0))
	r.sub = maxf(float(r.get("min_sub_price", 0.5)), float(r.sub) * keep)
	r.api = maxf(0.05, float(r.api) * keep)


# --- Anzeige ---------------------------------------------------------------------------

static func player_brand(users: float) -> float:
	return clampf(PLAYER_BRAND + users / PLAYER_BRAND_USERS, PLAYER_BRAND, 1.0)


## Attraktivität eines Angebots für den Marktanteil (nur Anzeige).
static func appeal(quality: float, sub: float, api: float, brand: float, refs: Dictionary) -> float:
	var q := pow(maxf(quality, 0.0) / maxf(float(refs.quality), 1.0), SHARE_Q_POWER)
	var price := sqrt(float(refs.sub) / maxf(sub, 0.5) * float(refs.api) / maxf(api, 0.05))
	return brand * q * pow(price, SHARE_PRICE_POWER)


func refs() -> Dictionary:
	return {"quality": ref_quality(), "sub": ref_sub_price(), "api": ref_api_price()}


## Öffentlicher Stand für Snapshot und Apps: Konkurrenten mit Marktanteil, eigener Anteil.
## player: {"released", "model", "quality", "sub", "api", "users"}
func public(player: Dictionary) -> Dictionary:
	var rf := refs()
	var rows: Array = []
	var total := 0.0
	for r: Dictionary in rivals:
		var a := appeal(float(r.quality), float(r.sub), float(r.api), float(r.brand), rf)
		total += a
		rows.append({"id": r.id, "name": String(r.get("display_name", "")), "strategy": r.strategy,
			"model": model_label(r), "quality": float(r.quality), "sub": float(r.sub), "api": float(r.api),
			"appeal": a, "announced": next_label(r) if float(r.promised) > 0.0 else "",
			"promised": float(r.promised)})
	var mine := 0.0
	if bool(player.get("released", false)):
		mine = appeal(float(player.get("quality", 0.0)), float(player.get("sub", 10.0)), float(player.get("api", 2.0)),
			player_brand(float(player.get("users", 0.0))), rf)
		total += mine
	for row: Dictionary in rows:
		row.share = float(row.appeal) / total if total > 0.0 else 0.0
		row.erase("appeal")
	return {"rivals": rows, "share": mine / total if total > 0.0 else 0.0,
		"ref_quality": rf.quality, "ref_sub": rf.sub, "ref_api": rf.api}


# --- Speichern -------------------------------------------------------------------------

const SAVED := ["version", "quality", "sub", "api", "brand", "next_h", "deliver_h", "promised",
	"react_h", "teaser", "drama", "delayed", "quip", "post", "scandal"]


func to_dict() -> Dictionary:
	var out := {}
	for r: Dictionary in rivals:
		var s := {}
		for k: String in SAVED:
			s[k] = r[k]
		out[String(r.id)] = s
	return {"rivals": out, "rng_state": str(rng.state)}


## Lädt den Zustand; Konkurrenten, die im Spielstand fehlen, behalten ihren Startzustand.
func load_dict(d: Dictionary) -> void:
	var saved: Dictionary = d.get("rivals", {})
	for r: Dictionary in rivals:
		var s: Dictionary = saved.get(String(r.id), {})
		for k: String in SAVED:
			if s.has(k):
				r[k] = int(s[k]) if k in COUNTERS or k in ["version", "delayed"] else float(s[k])
	if d.has("rng_state"):
		rng.state = int(String(d.rng_state))
