extends GutTest
## Was ein Angelausflug einbringt: Der Bot wirft, wartet, drillt und verkauft nach denselben Regeln wie das Spiel.
## Ein Spieltag dauert 20 echte Minuten; ein Ausflug sind 11 davon, Weg und Verkauf abgezogen bleiben gut acht am Wasser.
## Wird hier etwas rot, zahlt die Genossenschaft zu gut oder zu schlecht (data/fish/*.tres, FishBook).

const WATER_S := 8.5 * 60.0
const DAY_S := 15.0 * 60.0       ## mehr geht an einem Tag kaum: von morgens bis abends auf dem See
const CAST_S := 5.5              ## Ausholen, Flug, Fang ansehen
const TRIPS := 60
const LAKE_DEPTH := 7.0


## Ein Ausflug: {"sum", "n", "tiers"}
func _trip(skill: float, boat: bool, on_spot: bool, seconds: float, s: int, anglers := 1) -> Dictionary:
	var book := FishBook.new()
	var tiers := [0, 0, 0, 0, 0]
	var bag := []
	for who in anglers:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([s, who])
		var t := 0.0
		while true:
			var hour := 9.0 + t / 50.0                               # 50 s sind eine Spielstunde
			var spot := {"shiny": rng.randf() < FishPlan.SHINY / FishPlan.LAKE_SPOTS} if on_spot else {}
			var f := FishPlan.draw(FishBook.fish(), {"depth": LAKE_DEPTH if boat else 2.6, "hour": hour, "rain": 0.0, "river": false, "pier": not boat,
				"luck": FishPlan.luck(spot, hour, 0.0, book.dry(str(who))), "legends": book.legends_left(1, hour)}, rng)
			t += CAST_S + FishPlan.wait(spot, rng)
			var fight := FishBot.play(f, 12.0, skill, rng.randi())
			t += fight.time + (4.0 if f.needs_net else 0.0)
			if t > seconds:
				break
			book.hooked(f, 1, hour)
			if fight.result != FishFight.Result.LANDED:
				continue
			var kg := FishPlan.weigh(f, rng)
			book.caught(f, kg, str(who))
			tiers[f.rarity] += 1
			bag.append({"id": f.id, "kg": kg})
	return {"sum": book.sell(bag, 1, 20.0).sum, "n": bag.size(), "tiers": tiers}


func _mean(text: String, skill: float, boat: bool, on_spot: bool, seconds := WATER_S, anglers := 1) -> float:
	var sum := 0.0
	var n := 0.0
	var tiers := [0.0, 0.0, 0.0, 0.0, 0.0]
	var most := 0.0
	for s in TRIPS:
		var r := _trip(skill, boat, on_spot, seconds, s, anglers)
		sum += r.sum / TRIPS
		n += r.n / float(TRIPS)
		most = maxf(most, r.sum)
		for i in 5:
			tiers[i] += r.tiers[i] / float(TRIPS)
	gut.p("%-34s %5.0f € (höchstens %5.0f), %4.1f Fische: %4.1f C, %4.1f U, %4.1f R, %4.2f E, %4.2f L" % ([text, sum, most, n] + tiers))
	return sum


func test_ausflug_lohnt_sich_und_bleibt_ein_nebenjob() -> void:
	var pizza := float(GigBoard.new().find(GigBoard.PIZZA).most_per_day())
	var pier := _mean("Anfänger vom Steg", 0.3, false, false)
	var open := _mean("Geübt, irgendwo auf dem See", 0.75, true, false)
	var gulls := _mean("Geübt, unter den Möwen", 0.75, true, true)
	var day := _mean("Geübt, den ganzen Tag", 0.85, true, true, DAY_S)
	var crew := _mean("Zu viert, den ganzen Tag", 0.75, true, true, DAY_S, 4)
	gut.p("zum Vergleich Pizza, höchstens %.0f € am Tag" % pizza)
	assert_between(pier, 200.0, 700.0, "auch ohne Boot ein Zubrot")
	assert_gt(gulls, open * 1.15, "die Möwen zu suchen lohnt sich")
	assert_between(gulls, 700.0, 1300.0, "ein Ausflug bringt rund 1.000 €")
	assert_lt(day, 1900.0, "auch ein ganzer Tag wird nicht zum Hauptgeschäft")
	assert_lt(crew, 2800.0, "zu viert fällt der Preis")
	var taxi := float(GigBoard.new().find(GigBoard.TAXI).most_per_day())
	assert_lt(crew + pizza + taxi, 6200.0, "alle Minijobs zusammen")
