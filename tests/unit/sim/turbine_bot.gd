extends "res://tests/unit/sim/campaign_bot.gd"
## Kampagnen-Bot, der die Wartezeit auf den Netzausbau mit Gasturbinen überbrückt: mietet, holt mit dem
## Van, schließt an, tankt nach und gibt sie zurück, sobald das Netz reicht. Mit use_turbines = false
## spielt er genau wie der gewöhnliche Bot (Vergleich im selben Lauf).

const TOW_H := 6.0                     ## holen, hinfahren, abstellen (rund fünf Minuten am Stück)
const PLUG_H := 0.4
const FUEL_H := 0.6

var use_turbines := true
var keep_forever := false              ## gibt nie zurück und bestellt keinen Netzausbau: der faule Weg
var turbine_h := 0.0                   ## Stunden, in denen mindestens eine lief
var hired := 0
var fuel_cost := 0.0
var broke_with_turbine_h := 0.0        ## zahlungsunfähig, während eine gemietet war


func _think() -> void:
	super()
	var dc := TurnkeyFloor.DATACENTER
	if not use_turbines or not sim.sites.is_rented(dc):
		return
	var hookup: Hookup = sim.sites.get_site(dc).hookup
	var fleet := TurbineFleet.all(sim.sources)
	var need := sim.planned_kw(dc) + _floor_coming(dc, "max_kw") * 1.1
	var room := hookup.kw() + fleet.size() * TurbineSource.KW
	var cash := float(sim.stats().cash)
	if (hookup.is_pending() or keep_forever) and need > room - 250.0 and fleet.size() < TurbineFleet.MAX and cash > TurbineFleet.RENT_DAY * 4.0:
		decide("Turbine mieten", _hire)
	for t in fleet:
		if t.socket >= 0 and t.fuel < 0.45:
			_refuel(t.id)
	if not keep_forever and not fleet.is_empty() and not hookup.is_pending() and need < hookup.kw() + (fleet.size() - 1) * TurbineSource.KW:
		var last := fleet[-1]
		if last.socket >= 0:
			decide("Turbine zurückgeben", func() -> void:
				TurbineFleet.plug(sim, last.id, -1)
				TurbineFleet.command(sim, TurbineFleet.GIVE_BACK, last.id))


func _hire() -> void:
	var r := TurbineFleet.command(sim, TurbineFleet.RENT, &"")
	if not r.ok:
		return
	hired += 1
	var id: StringName = r.id
	work(TOW_H, "Turbine holen", func() -> void:
		work(PLUG_H, "Turbine anschließen", func() -> void:
			for k in TurbineFleet.MAX:
				if not TurbineFleet.taken(sim.sources).has(k):
					TurbineFleet.plug(sim, id, k)
					return))


func _refuel(id: StringName) -> void:
	var what := "Tanken %s" % id
	if not _queue.any(func(q: Dictionary) -> bool: return q.what == what):
		work(FUEL_H, what, func() -> void: fuel_cost += TurbineFleet.fill(sim, id, 1.0) * TurbineFleet.tank_price())


func _sample() -> void:
	super()
	if TurbineFleet.all(sim.sources).any(func(t: TurbineSource) -> bool: return t.is_running()):
		turbine_h += SAMPLE_H
	if not TurbineFleet.all(sim.sources).is_empty() and float(samples.back().available) <= 0.0:
		broke_with_turbine_h += SAMPLE_H


## Im faulen Weg gräbt niemand am Umspannwerk.
func decide(what: String, fn: Callable) -> void:
	if not (keep_forever and what == "Netzanschluss ausbauen"):
		super(what, fn)


## Einnahmen minus Kosten seit dem Bau des Rechenzentrums, in €
func earned_since_datacenter() -> float:
	var from := float(at.get(&"datacenter", INF))
	var sum := 0.0
	for s: Dictionary in samples:
		if s.t >= from:
			sum += (float(s.rev) - float(s.cost)) * SAMPLE_H / 24.0
	return sum


## Rechenleistung über die Zeit seit dem Bau des Rechenzentrums (Mittel in CE)
func mean_ce() -> float:
	var from := float(at.get(&"datacenter", INF))
	var list := samples.filter(func(s: Dictionary) -> bool: return s.t >= from)
	return list.reduce(func(a: float, s: Dictionary) -> float: return a + float(s.ce), 0.0) / maxf(list.size(), 1.0)
