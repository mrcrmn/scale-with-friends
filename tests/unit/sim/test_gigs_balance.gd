extends GutTest
## Obergrenze der Minijobs: Der Lohn hilft über die Durststrecke, ersetzt aber weder Training noch
## Investoren. Der Bot fährt bis zur Seed-Runde so viel Pizza aus, wie der Tag hergibt; die gierige Gruppe
## steckt alles sofort in mehr Hardware, einmal auch zusammen mit allen Funden.
## Dazu eine Gruppe, in der einer jeden Tag angelt, während der andere Pizza fährt und jedem Robotaxi hilft.
## Wird hier etwas rot, zahlen Raidolfo (data/gigs/pizza.tres) oder die Genossenschaft (data/fish/) zu gut.

const Bot := preload("res://tests/unit/sim/gigs_bot.gd")
const SEEDS := [1, 2, 3]
const HOURS := 70.0
const CATCH := 1000.0            ## ein Angelausflug am Tag, siehe test_fishing_day.gd


func _play(style: StringName, tours: int, greedy := false, with_finds := false, catch_day := 0.0, taxis := false) -> Dictionary:
	var out := {"release": 0.0, "seed": 0.0, "earned": 0.0, "low": INF, "cards": 0, "servers": 0, "rescues": 0}
	for s: int in SEEDS:
		seed(s)
		var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), s), style, s)
		bot.tours = tours
		bot.greedy = greedy
		bot.catch_day = catch_day
		bot.taxis = taxis
		bot.until = &"seed"
		if with_finds:
			for id: StringName in FindPlan.FINDS:
				bot.finds.append({"item": FindPlan.FINDS[id].get("item", &""), "condition": FindPlan.FINDS[id].get("condition", 1.0), "cash": FindPlan.cash(id)})
		bot.run(HOURS)
		out.release += float(bot.at.get(&"release", HOURS)) / SEEDS.size()
		out.seed += float(bot.at.get(&"seed", HOURS)) / SEEDS.size()
		out.earned += bot.earned / SEEDS.size()
		out.low = minf(out.low, float(bot.report().min_cash))
		out.cards += bot.extra
		out.rescues += bot.rescues
		out.servers += bot.extra_servers
	return out


## Lohn je Spielweise vergleichen
func _side_by_side(style: StringName) -> void:
	var without := _play(style, 0)
	var wage := _play(style, 4)
	var both := _play(style, 4, true, true)
	var walk := _play(style, 0, false, false, 0.0, true)
	var crew := _play(style, 4, true, false, CATCH, true)
	for row: Array in [["ohne", without], ["Pizza", wage], ["Robotaxis", walk], ["gierig + Funde", both], ["alle drei Jobs", crew]]:
		gut.p("%-7s %-15s Release %5.1f h, Seed %5.1f h, verdient %5.0f €, tiefste Kasse %6.0f €, dazu %d Karten, %d Server, %d Taxis" % [
			style, row[0], row[1].release, row[1].seed, row[1].earned, row[1].low, row[1].cards, row[1].servers, row[1].rescues])
	assert_gt(wage.earned, 1000.0, "Pizza lohnt sich")
	assert_gt(wage.low, without.low, "die Kasse steht am tiefsten Punkt besser da")
	# Nach oben mehr Luft: Wer jeden Tag alle Touren fährt, dem fehlt die Zeit am Rack (langsame Gruppe: gut 40 statt 36 h)
	assert_between(wage.release, without.release * 0.9, without.release * 1.3, "das Training bestimmt den Release")
	assert_gt(walk.earned, 600.0, "den Taxis zu helfen lohnt sich auch allein")
	assert_lt(walk.earned, wage.earned, "Pizza bringt mehr, dafür braucht man den Van")
	assert_gt(walk.release, without.release * 0.9, "auch nebenbei kein Schnelldurchlauf")
	assert_gt(both.release, without.release * 0.75, "auch gierig und mit allen Funden kein Schnelldurchlauf")
	assert_gt(both.seed, without.seed * 0.8, "Investoren kommen nicht viel früher")
	assert_gt(crew.release, without.release * 0.75, "auch alle Minijobs zusammen kürzen das Training nicht ab")
	assert_gt(crew.seed, without.seed * 0.8)


func test_normale_gruppe() -> void:
	_side_by_side(&"normal")


func test_langsame_gruppe() -> void:
	_side_by_side(&"slow")


func test_erster_tag_reicht_nicht_fuer_einen_zweiten_server() -> void:
	var sim := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	var cheapest := INF
	for id: StringName in sim.hardware:
		if sim.hardware[id].get("kind", &"") == &"server":
			cheapest = minf(cheapest, float(sim.store_offer(id).get("price", INF)))
	assert_lt(float(sim.gigs.find(GigBoard.PIZZA).most_per_day()), cheapest)
	assert_lt(float(sim.gigs.find(GigBoard.TAXI).most_per_day()), cheapest)
