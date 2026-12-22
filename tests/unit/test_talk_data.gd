extends GutTest
## Dialoge und Gefallen im Spiel: Jeder, der herumsteht, hat etwas zu sagen, jede Bitte ist lösbar,
## und während des ersten Trainings ist zu Fuß genug zu tun.

const Bot := preload("res://tests/unit/sim/campaign_bot.gd")
const SECONDS := Errands.SECONDS          ## echte Sekunden je Spielstunde
const WALK := 4.2                         ## m/s zu Fuß
const TALK_S := 25.0                      ## s je Gespräch, großzügig

var _town: TownPlan
var _plan: StoryPlan


func before_all() -> void:
	_town = TownPlan.new(ValleyLayout.new())
	_plan = StoryPlan.of(_town)


func _dialogs() -> Array[DialogData]:
	var out: Array[DialogData] = []
	for file in DirAccess.get_files_at("res://data/dialogs"):
		if file.ends_with(".tres"):
			out.append(load("res://data/dialogs/" + file))
	return out


func test_dialoge_heissen_wie_ihre_datei_und_sind_vollstaendig() -> void:
	assert_gt(_dialogs().size(), 30)
	for d in _dialogs():
		assert_same(DialogData.of(d.id), d, d.resource_path)
		assert_gt(d.names.size(), 0, d.id)
		for l in d.lines:
			assert_ne(l.text.strip_edges(), "", d.id)
			assert_lt(l.text.length(), 150, "%s: passt übersetzt nicht mehr in den Untertitel: %s" % [d.id, l.text])


func test_jeder_bewohner_hat_zu_jeder_zeit_etwas_zu_sagen() -> void:
	for story: StringName in Stories.TABLE.keys() + [&"doris"]:
		var people: Array = Stories.get_story(story).people
		if people.is_empty():
			continue
		var d := DialogData.of(story)
		assert_not_null(d, "%s hat keinen Dialog" % story)
		assert_eq(d.names.size(), people.size(), story)
		for who in people.size():
			for hours: float in [2.0, 9.0, 14.0, 20.0]:
				for stage in 4:
					var c := Conversation.new(d, {"who": who, "hours": hours, "stage": stage, "asks": false}, FavorBook.new())
					assert_between(c.beats.size(), 2, 3, "%s/%d um %d Uhr" % [story, who, hours])


func test_nachbarn_werden_mit_dem_aerger_deutlicher() -> void:
	for story: StringName in Stories.TABLE:
		if Stories.TABLE[story].people.is_empty():
			continue
		assert_true(DialogData.of(story).lines.any(func(l: DialogLine) -> bool: return l.stage > 0), "%s sagt nichts zur Garage" % story)


func test_leute_an_laeden_und_in_der_stadt_haben_dialoge() -> void:
	var spots := DecorSpots.new(_town)
	for p: Dictionary in ShopsPlan.new(spots).people:
		var id := StringName("%s_%s" % [p.site, String(ShopsPlan.Act.find_key(p.act)).to_lower()])
		assert_not_null(DialogData.of(id), "%s fehlt" % id)
	for p: Dictionary in CityPlan.new(spots).people:
		assert_not_null(DialogData.of(StringName("city_" + p.role)), "city_%s fehlt" % p.role)
	for id: StringName in [&"barkeeper", &"landlord", &"courier", &"protest"]:
		assert_not_null(DialogData.of(id), id)


func test_gefallen_sind_vollstaendig_und_loesbar() -> void:
	var book := FavorBook.new()
	assert_eq(book.favors.size(), 5)
	var site := SimConfig.load_site()
	var ids := {}
	for f in book.favors:
		ids[f.id] = true
		assert_ne(TalkSync.nearest_home(_town, f.giver), "", "%s: niemand wohnt hier" % f.id)
		assert_lt(f.person, DialogData.of(f.giver).names.size(), f.id)
		for text: String in [f.title, f.task, f.yes, f.no, f.accepted, f.refused, f.waiting, f.after]:
			assert_ne(text, "", f.id)
		assert_gt(f.ask.size() * f.thanks.size(), 0, f.id)
		assert_gt(f.cash + f.gifts.size() + int(f.candidate != &""), 0, "%s: Dank fehlt" % f.id)
		for id in f.gifts:
			assert_not_null(ItemDB.get_item(id), id)
		match f.goal:
			FavorData.Goal.BRING:
				assert_not_null(ItemDB.get_item(f.item), f.id)
				assert_ne(f.hand_over, "", f.id)
			FavorData.Goal.LEND:
				assert_true(ItemDB.all().any(func(d: ItemData) -> bool: return d.kind() == f.item), f.id)
				assert_ne(f.hand_over, "", f.id)
			FavorData.Goal.TELL:
				assert_gt(f.message.size(), 0, f.id)
				assert_ne(TalkSync.nearest_home(_town, f.target), "", f.id)
		if f.candidate != &"":
			var c: Array = Array(site.candidates).filter(func(d: CandidateData) -> bool: return d.id == f.candidate)
			assert_eq(c.size(), 1, f.id)
			assert_eq(c[0].unlock, &"favor", "erst nach dem Gefallen")
	assert_eq(ids.size(), 5)


func test_kuchen_und_bier_kann_man_kaufen() -> void:
	var cafe := DialogData.of(&"cafe_serve")
	assert_true(cafe.wares.any(func(w: CatalogEntry) -> bool: return w.item.id == &"cake" and w.price() > 0))
	assert_not_null(ItemDB.get_item(&"beer"))


# --- Leerlauf beim ersten Training ----------------------------------------------------------------------

## Tür des Hauses, in dem diese Geschichte bittet
func _home(story: StringName) -> Dictionary:
	var id := TalkSync.nearest_home(_town, story)
	for lot in _town.of_kind(&"house"):
		if lot.id == id:
			return lot
	return {}


## Wann (Spielstunden seit Start) man ab „at“ mit dieser Person fertig gesprochen hat, wenn man wartet.
func _meet(story: StringName, person: int, at: float, limit: float) -> float:
	var lot := _home(story)
	var errands := Errands.of(_plan.homes[lot.id], _plan.facades[lot.id])
	while at < limit:
		if errands.pose(person, fposmod(at, 24.0)).out:
			return at + TALK_S / SECONDS
		at += 0.05
	return INF


func _walk(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) * 1.3 / WALK / SECONDS       # Umweg um Häuser und Zäune


## Ende dieses Gefallens in Spielstunden, wenn man an der Garage losläuft (INF: geht nicht).
func _done(f: FavorData, start: float, limit: float) -> float:
	var door := TalkSync.FRONT_DOOR
	var home := Vector2(_home(f.giver).pos)
	var t := _meet(f.giver, f.person, start + _walk(door, home), limit)
	var stop := door
	match f.goal:
		FavorData.Goal.TELL:
			stop = _home(f.target).pos
			t = _meet(f.target, 0, t + _walk(home, stop), limit)
		FavorData.Goal.BRING:
			stop = Places.new(_town.layout, _town).get_place(f.source).pos
			t += _walk(home, stop) + 20.0 / SECONDS
		_:
			t += _walk(home, stop) + 10.0 / SECONDS
	return _meet(f.giver, f.person, t + _walk(stop, home), limit) + _walk(home, door)


func test_waehrend_des_ersten_trainings_schafft_man_zwei_gefallen_zu_fuss() -> void:
	for style: StringName in [&"slow", &"normal", &"skilled"]:
		var span := _first_training(style)
		assert_gt(span.y, span.x, style)
		var now := span.x
		var count := 0
		var left := FavorBook.new().favors
		while not left.is_empty():
			var best: FavorData = null
			var ends := span.y
			for f in left:
				var t := _done(f, now, span.y)
				if t < ends:
					ends = t
					best = f
			if best == null:
				break
			left.erase(best)
			now = ends
			count += 1
		gut.p("%s: Training %.1f–%.1f h (%d s), %d Gefallen nacheinander" % [style, span.x, span.y, (span.y - span.x) * SECONDS, count])
		assert_gte(count, 2, "%s: zu wenig zu tun" % style)


## Vom Start des ersten Trainings bis zum ersten Release (Stunden seit Tag 1, 0 Uhr), gespielt vom Kampagnen-Bot
func _first_training(style: StringName) -> Vector2:
	var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), 1), style, 1)
	var from := -1.0
	var morning: float = fposmod(bot.sim.clock.hours - bot.sim.time_h, 24.0)
	while not bot.at.has(&"release") and bot.sim.time_h < 60.0:
		bot.run(bot.sim.time_h + 0.2)
		if bot.sim.training != null and from < 0.0:
			from = bot.sim.time_h
	return Vector2(from, bot.sim.time_h) + Vector2.ONE * morning


## „number 38“ im Text muss die Hausnummer auf der Karte sein.
func test_hausnummern_in_den_texten_stimmen() -> void:
	var f := FavorBook.new().find(&"grumbel_peace")
	var home: Household = StoryPlan.of(_town).homes[TalkSync.nearest_home(_town, f.target)]
	assert_string_contains(f.task, "No. %d" % home.number)
	assert_string_contains(" ".join(f.ask), "number %d" % home.number)
