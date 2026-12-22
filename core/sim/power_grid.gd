class_name PowerGrid
extends RefCounted
## Stromkreise der Garage mit Sicherungen und Hauptsicherung.
## Jeder Kreis trägt circuit_kw; wer länger darüber liegt, wirft die Sicherung.
## Hinter den Steckdosenkreisen hängen die Abgänge der Stromschiene (feeds) für schlüsselfertige Racks.

## Standardwerte, der Standort (SiteData) kann sie überschreiben
const CIRCUIT_KW := 3.0
const SITE_KW := 15.0
## So lange darf ein Kreis überlastet sein, bevor die Sicherung fliegt (Spielstunden, ca. 1,5 s)
const TRIP_GRACE_H := 0.03
## Ab diesem Vielfachen fliegt die Sicherung sofort
const INSTANT_TRIP := 1.3

## Je Kreis: {"load_kw", "tripped", "over_h"}
var circuits: Array = []
var main_tripped := false
var _site_over_h := 0.0
## Zuletzt tatsächlich bezogene Leistung (kW)
var total_kw := 0.0
## Belastbarkeit je Kreis und Anschlussleistung des Standorts (kW)
var circuit_kw := CIRCUIT_KW
var site_kw := SITE_KW
## Abgänge der Stromschiene: die letzten Einträge in circuits, je feed_kw belastbar
var feeds := 0
var feed_kw := 0.0


func _init(count := 3, per_circuit_kw := CIRCUIT_KW, site_limit_kw := SITE_KW, feed_count := 0, per_feed_kw := 0.0) -> void:
	circuit_kw = per_circuit_kw
	site_kw = site_limit_kw
	feeds = feed_count
	feed_kw = per_feed_kw
	for i in count + feeds:
		circuits.append({"load_kw": 0.0, "tripped": false, "over_h": 0.0})


## Kreise mit Steckdosen (und einem Hebel im Sicherungskasten)
func sockets() -> int:
	return circuits.size() - feeds


func limit_kw(c: int) -> float:
	return circuit_kw if c < sockets() else feed_kw


func is_powered(c: int) -> bool:
	return c >= 0 and c < circuits.size() and not main_tripped and not circuits[c].tripped


## Nimmt den Bedarf je Kreis (kW) entgegen, prüft die Sicherungen und gibt
## die Nummern der Kreise zurück, die gerade ausgelöst haben (-1 = Hauptsicherung).
func evaluate(demand: Dictionary, dt_h: float) -> Array[int]:
	var tripped: Array[int] = []
	var site := 0.0
	for i in circuits.size():
		var c: Dictionary = circuits[i]
		var want := float(demand.get(i, 0.0))
		if not is_powered(i):
			c.load_kw = 0.0
			c.over_h = 0.0
			continue
		var limit := limit_kw(i)
		if want > limit:
			c.over_h = float(c.over_h) + dt_h
			if want > limit * INSTANT_TRIP or c.over_h >= TRIP_GRACE_H:
				c.tripped = true
				c.load_kw = 0.0
				c.over_h = 0.0
				tripped.append(i)
				continue
		else:
			c.over_h = 0.0
		c.load_kw = want
		site += want
	if site > site_kw and not main_tripped:
		_site_over_h += dt_h
		if _site_over_h >= TRIP_GRACE_H:
			main_tripped = true
			_site_over_h = 0.0
			tripped.append(-1)
			site = 0.0
			for c: Dictionary in circuits:
				c.load_kw = 0.0
	else:
		_site_over_h = 0.0
	total_kw = site
	return tripped


## Sicherung wieder einschalten (-1 = Hauptsicherung).
func reset(c: int) -> bool:
	if c == -1:
		var was := main_tripped
		main_tripped = false
		return was
	if c < 0 or c >= circuits.size() or not circuits[c].tripped:
		return false
	circuits[c].tripped = false
	circuits[c].over_h = 0.0
	return true


## Strompreis in €/kWh: nachts günstig, abends zur Spitzenlast teuer.
static func price_at(hour: float) -> float:
	var evening := exp(-pow(DayClock.wrapped_delta(19.0, hour) / 2.0, 2.0))
	var morning := exp(-pow(DayClock.wrapped_delta(8.0, hour) / 1.5, 2.0)) * 0.5
	var night := exp(-pow(DayClock.wrapped_delta(3.0, hour) / 3.0, 2.0))
	return 0.30 + 0.14 * evening + 0.06 * morning - 0.10 * night


func to_dict() -> Dictionary:
	var t: Array = []
	for c: Dictionary in circuits:
		t.append(c.tripped)
	return {"tripped": t, "main": main_tripped}


func load_dict(d: Dictionary) -> void:
	main_tripped = bool(d.get("main", false))
	var t: Array = d.get("tripped", [])
	for i in mini(t.size(), circuits.size()):
		circuits[i].tripped = bool(t[i])
