extends "res://tests/unit/sim/finds_bot.gd"
## Kampagnen-Bot, der nebenbei Pizza ausfährt: So viele Touren, wie der Tag hergibt, solange an der Theke
## offen ist, und auf Wunsch jedem Robotaxi hilft. Wer unterwegs ist, fehlt solange in der Garage. Auf Wunsch steckt er den Lohn sofort in mehr Hardware.

const TOUR_H := 3.6              ## eine Tour mit drei Pizzen samt Rückweg (gut drei Minuten)
const RESCUE_H := 1.3            ## hingehen, helfen, zurück (gut eine Minute)
const SERVER := &"server_deskjockey_4u"
const CARD := &"gpu_verdia_lite"

var tours := 0                   ## höchstens so viele je Tag, 0 = fährt nie
var tip := 45.0                  ## mittleres Trinkgeld je Pizza
var catch_day := 0.0             ## so viel bringt ein Freund, der solange angelt, jeden Abend mit (test_fishing_day.gd)
var taxis := false               ## hilft jedem Robotaxi, das stehen bleibt
var rescues := 0
var greedy := false
var until := &""                 ## hört bei diesem Meilenstein auf
var earned := 0.0
var extra := 0                   ## vom Lohn gekaufte Karten
var extra_servers := 0
var _put := 0.0
var _back := 0.0
var _sold := -1


func _sample() -> void:
	super._sample()
	if tours > 0 and not (until != &"" and at.has(until)):
		_drive()
	if taxis and not (until != &"" and at.has(until)):
		_rescue()
	if catch_day > 0.0 and sim.clock.day != _sold and sim.clock.hours >= 19.0 and not (until != &"" and at.has(until)):
		_sold = sim.clock.day
		sim.gigs.earn(GigBoard.FISHING, catch_day, "Angler", sim.clock.day, sim.clock.hours)
		sim.ledger.book(catch_day, GigBoard.CATEGORY, "Gone Phishing", sim.time_h)
		earned += catch_day
	if greedy and not at.has(&"release"):
		_invest()


func _drive() -> void:
	var g := sim.gigs
	var j := g.find(GigBoard.PIZZA)
	if sim.time_h < _back or backlog() > 0.0 or g.refusal(j.id, sim.clock.day, sim.clock.hours) != "":
		return
	if j.tours_per_day - g.tours_left(j.id, sim.clock.day, sim.clock.hours) >= tours:
		return
	var homes := range(j.pieces).map(func(i: int) -> Dictionary: return {"lot": str(i), "number": i, "name": ""})
	g.begin(j.id, homes, sim.clock.day, sim.clock.hours, sim.time_h, "Bot")
	_back = sim.time_h + TOUR_H
	work(TOUR_H / (float(profile.pace) * drag), "Pizza ausfahren", func() -> void:
		var pay := (j.pay + tip) * j.pieces
		g.stop()
		g.earn(j.id, pay, "Bot", sim.clock.day, sim.clock.hours)
		sim.ledger.book(pay, GigBoard.CATEGORY, j.title, sim.time_h)
		earned += pay)


## Was der Host im Spiel macht (TaxiSync), ohne Straße: Taxi steht sofort da, der Bot geht hin.
func _rescue() -> void:
	sim.gigs.tipped = true
	var desk := sim.taxis
	if sim.time_h < _back or backlog() > 0.0 or not desk.due(sim.gigs, sim.time_h, sim.clock.day, sim.clock.hours):
		return
	desk.begin(desk.pick(sim.rng), 1).stuck(Vector3.ZERO, "Main Street", sim.time_h)
	desk.call.help("Bot")
	_back = sim.time_h + RESCUE_H
	work(RESCUE_H / (float(profile.pace) * drag), "Robotaxi befreien", func() -> void:
		var got := desk.solve(sim.gigs, sim.time_h, sim.clock.day, sim.clock.hours, sim.rng)
		desk.close()
		sim.ledger.book(got.pay + got.tip, GigBoard.CATEGORY, "Human in the Loop", sim.time_h)
		earned += got.pay + got.tip
		rescues += 1)


## Alles Verdiente gleich in Karten, und wenn kein Platz mehr ist, in einen Server dafür.
func _invest() -> void:
	var what := CARD if _free_slots() > 0 else SERVER
	if what == SERVER and extra_servers > 0:
		return
	var before := sim.ledger.cash
	if earned - _put < float(sim.store_offer(what).get("price", 0.0)) or not _order(what, 1):
		return
	_put += before - sim.ledger.cash
	if what == CARD:
		extra += 1
	else:
		extra_servers += 1
