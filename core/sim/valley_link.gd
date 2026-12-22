class_name ValleyLink
extends RefCounted
## Verbindet das Stromnetz des Tals (ValleyGrid) mit der Firma: Verbrauch melden, bei Knappheit das
## Rechenzentrum drosseln, Ärger der Nachbarn, Wartezeit am Umspannwerk, Preis für Großkunden.
## Garage und Halle hängen am Haustarif und werden nie gedrosselt.

## So wütend macht ein dunkles Viertel (reicht vor der Garage für den Protest)
const ANGER := 0.85
## Weiter drosselt das Umspannwerk nicht, sonst fielen die Racks ganz aus
const MIN_CAP := 0.1


static func step(sim: GameSim, dt: float) -> void:
	var v := sim.valley
	var demand := 0.0
	for s: Dictionary in sim.sites.rented():
		demand += (s.grid as PowerGrid).total_kw
	for e in v.step(dt, sim.clock.hours, demand):
		if e.type == &"grid_tight":
			if v.told_day == sim.clock.day:
				continue
			v.told_day = sim.clock.day
		sim._emit(e)
		if e.type == &"grid_overload":
			_upset(sim)
	_throttle(sim, demand)


## Standorte mit eigenem Anschluss am Umspannwerk (das Rechenzentrum)
static func big_sites(sim: GameSim) -> Array[Dictionary]:
	return sim.sites.rented().filter(func(s: Dictionary) -> bool: return (s.hookup as Hookup).exists())


## Tagesmarkt für Großkunden; alle anderen zahlen den Haustarif (1).
static func price_factor(sim: GameSim) -> float:
	return sim.valley.price_factor(sim.clock.day) if not big_sites(sim).is_empty() else 1.0


## Anteil des Verbrauchs, der aus dem Netz kommt und bezahlt werden muss
static func grid_share(sim: GameSim) -> float:
	return sim.valley.grid_kw / sim.valley.own_kw if sim.valley.own_kw > 0.0 else 1.0


## Wie beliebt die Firma ist (0–1): Nachbarn der Garage und des Standorts, der mehr Strom will
static func popularity(sim: GameSim, site: StringName) -> float:
	var home: Footprint = sim.sites.main().footprint
	var there: Footprint = sim.sites.get_site(site).footprint
	return (home.acceptance() + there.acceptance()) * 0.5


static func wait_factor(sim: GameSim, site: StringName) -> float:
	return ValleyGrid.wait_factor(popularity(sim, site))


static func set_policy(sim: GameSim, policy: StringName) -> Dictionary:
	if not sim.valley.set_policy(policy):
		return {"ok": false, "reason": "Unknown command"}
	return {"ok": true}


## Dunkles Viertel: Die Leute wissen genau, wer den Strom verbraucht.
static func _upset(sim: GameSim) -> void:
	var main := sim.sites.main()
	for s: Dictionary in big_sites(sim):
		(s.footprint as Footprint).upset(ANGER)
	var fp: Footprint = main.footprint
	if fp.upset(ANGER):
		sim._emit({"type": &"neighbors", "site": main.id, "site_name": main.name, "stage": fp.stage, "up": true,
			"main": true, "why": &"outage"})


## Mehr, als das Umspannwerk durchlässt, bekommt das Rechenzentrum nicht: Die Racks rechnen langsamer.
static func _throttle(sim: GameSim, demand: float) -> void:
	sim.pool.caps.clear()
	var big := big_sites(sim)
	if big.is_empty():
		return
	var allowed := sim.valley.limit_kw() + sim.valley.source_kw() - demand
	var big_kw := 0.0
	for s in big:
		big_kw += (s.grid as PowerGrid).total_kw
	allowed += big_kw
	for s in big:
		var kw := (s.grid as PowerGrid).total_kw
		var it := sim.pool.it_kw(s.id)
		var span := sim.pool.span_kw(s.id)
		if it <= 0.0 or span.y <= 0.0 or kw <= 0.0:
			continue
		# Die Kühlung läuft mit: Auf jedes kW der Racks kommt ihr Anteil am Zähler
		var racks := allowed * (kw / big_kw) * (it / kw)
		var cap := clampf((racks - span.x) / span.y, MIN_CAP, 1.0)
		if cap < 1.0:
			sim.pool.caps[s.id] = cap


## Drosselung des Rechenzentrums jetzt (1 = keine)
static func cap(sim: GameSim) -> float:
	var out := 1.0
	for c: float in sim.pool.caps.values():
		out = minf(out, c)
	return out


## Stand des Netzes für Apps und Welt. "hours" ist die Vorschau auf den laufenden Tag.
static func public(sim: GameSim) -> Dictionary:
	var v := sim.valley
	var big := big_sites(sim)
	var tariff := sim.events.factor(&"power_price")
	var hours: Array = []
	for f in v.forecast(sim.clock.day, 48):
		hours.append({"hour": f.hour, "town_kw": f.town_kw, "ratio": f.ratio,
			"price": PowerGrid.price_at(f.hour) * tariff * (float(f.factor) if not big.is_empty() else 1.0)})
	var sources: Array = v.sources.values().map(func(s: Dictionary) -> Dictionary: return s.duplicate())
	return {"capacity_kw": v.capacity_kw, "town_kw": v.town_kw, "own_kw": v.own_kw, "grid_kw": v.grid_kw,
		"made_kw": v.made_kw, "source_kw": v.source_kw(), "surplus_kw": v.surplus_kw, "made_cost": v.made_cost,
		"rest_kw": maxf(v.capacity_kw - v.town_kw, 0.0), "evening_kw": v.rest_at(v.evening_hour), "evening_hour": v.evening_hour,
		"ratio": v.ratio, "state": v.state, "dark": v.dark, "dark_name": v.district_name(v.dark), "cuts": v.cuts,
		"policy": v.policy, "cap": cap(sim), "big": not big.is_empty(), "day_factor": v.day_factor(sim.clock.day),
		"price": sim.power_price(), "hours": hours, "sources": sources,
		"popularity": popularity(sim, big[0].id if not big.is_empty() else sim.sites.main().id),
		"wait": wait_factor(sim, big[0].id if not big.is_empty() else sim.sites.main().id)}
