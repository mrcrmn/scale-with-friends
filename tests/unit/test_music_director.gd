extends GutTest
## Musikwahl ohne Ton: passende Stimmung, Trägheit an Türen und Ampeln, Grenzen der Krise, Räume.

const DT := 0.1

var _dir: MusicDirector


## Welt mit einem Gebäude je Standort; Unbekanntes meldet wie im Spiel die Garage.
class FakeSite extends Node3D:
	const INNER := Vector3(6, 3, 8)


class FakeWorld extends Node3D:
	var buildings := {&"garage": FakeSite.new(), &"hall": FakeSite.new(), &"campus": FakeSite.new()}

	func building_of(id: StringName) -> Node3D:
		return buildings.get(id, buildings[&"garage"])


class FakeLook extends Node3D:
	signal reel_stopped
	signal finished

	func set_stops(_stops: PackedInt32Array) -> void:
		pass

	func set_text(_text: String, _color := Color.WHITE) -> void:
		pass


func before_each() -> void:
	_dir = MusicDirector.new()


func _run(facts: Dictionary, seconds: float) -> StringName:
	for i in roundi(seconds / DT):
		_dir.update(DT, facts)
	return _dir.mood


func test_jeder_ort_hat_seine_stimmung() -> void:
	assert_eq(_dir.wish({"menu": true, "crisis": true}), &"menu")
	assert_eq(_dir.wish({"tier": 1}), &"garage_day")
	assert_eq(_dir.wish({"tier": 1, "night": true}), &"garage_night")
	assert_eq(_dir.wish({"tier": 2, "night": true}), &"hall")
	assert_eq(_dir.wish({"casino": true}), &"casino")
	assert_eq(_dir.wish({"bar": true}), &"bar")
	assert_eq(_dir.wish({"tier": 0}), &"outside")
	assert_eq(_dir.wish({"tier": 1, "seated": true, "km_h": 50.0}), &"drive")
	assert_eq(_dir.wish({"tier": 1, "seated": true, "km_h": 0.0}), &"garage_day", "Einsteigen allein ist keine Fahrt")
	assert_eq(_dir.wish({"casino": true, "crisis": true}), &"crisis")


func test_jede_standortstufe_hat_platz() -> void:
	assert_eq(MusicDirector.site_mood(2), &"hall")
	assert_eq(MusicDirector.site_mood(3), &"datacenter")
	assert_eq(MusicDirector.site_mood(5, true), &"hyperscale")
	assert_eq(MusicDirector.site_mood(9), &"hyperscale", "mehr Stufen als Stimmungen: die größte bleibt")
	for m in MusicDirector.SITES:
		assert_true(m in MusicDirector.MOODS, m)


func test_die_erste_stimmung_gilt_sofort() -> void:
	assert_eq(_dir.update(DT, {}), &"", "ohne Fakten keine Stimmung")
	assert_eq(_dir.update(DT, {"tier": 1}), &"garage_day")


func test_an_der_garagentuer_springt_nichts() -> void:
	_run({"tier": 1}, 60.0)
	for i in 10:
		assert_eq(_run({"tier": 0}, 4.0), &"garage_day")
		assert_eq(_run({"tier": 1}, 1.0), &"garage_day")
	assert_eq(_run({"tier": 0}, 7.0), &"outside", "wer draußen bleibt, hört es")
	assert_eq(_run({"tier": 1}, 10.0), &"outside", "jede Stimmung bleibt eine Weile")
	assert_eq(_run({"tier": 1}, 15.0), &"garage_day")


func test_an_der_ampel_laeuft_die_fahrmusik_weiter() -> void:
	_run({"tier": 0}, 30.0)
	var go := {"tier": 0, "seated": true, "km_h": 60.0}
	var wait := {"tier": 0, "seated": true, "km_h": 0.0}
	assert_eq(_run(go, 4.0), &"drive")
	_run(go, 30.0)
	assert_eq(_run(wait, 30.0), &"drive")
	assert_eq(_run(go, 5.0), &"drive")
	assert_eq(_run(wait, MusicDirector.PARKED + 8.0), &"outside", "geparkt")


func test_krise_kommt_schnell_und_endet_von_selbst() -> void:
	var fine := {"tier": 1}
	var bad := {"tier": 1, "crisis": true}
	_run(fine, 5.0)
	assert_eq(_run(bad, 1.0), &"garage_day", "ein kurzer Aussetzer zählt nicht")
	assert_eq(_run(bad, 1.0), &"crisis")
	assert_eq(_run(bad, MusicDirector.CRISIS_MAX + 10.0), &"garage_day", "wer den Strom liegen lässt, hört wieder die Garage")
	assert_eq(_run(fine, 5.0), &"garage_day")
	assert_eq(_run(bad, 5.0), &"garage_day", "dieselbe Krise fängt nicht gleich wieder an")
	_run(fine, MusicDirector.CRISIS_REST + 1.0)
	assert_eq(_run(bad, 3.0), &"crisis")


func test_menue_intro_und_ladezeit() -> void:
	_run({"menu": true}, 3.0)
	assert_eq(_run({}, 20.0), &"menu", "beim Laden läuft die Menümusik weiter")
	assert_eq(_run({"intro": true, "seated": true, "km_h": 40.0, "tier": 0}, 20.0), &"menu", "im Intro auch")
	assert_eq(_run({"tier": 1}, 7.0), &"garage_day")
	assert_eq(_dir.update(DT, {"menu": true}), &"menu", "zurück ins Menü ohne Wartezeit")


func test_erzwungene_stimmung() -> void:
	_dir.forced = &"casino"
	assert_eq(_dir.update(DT, {"menu": true}), &"casino")


func test_raum_verlaesst_man_erst_hinter_der_wand() -> void:
	var node: Node3D = add_child_autofree(Node3D.new())
	node.position = Vector3(100, 0, 0)
	var rooms := {&"garage": {"node": node, "box": AABB(Vector3(-3, -1, -4), Vector3(6, 4, 8))}}
	assert_eq(MusicFacts.place_of(Vector3(100, 0, 5), rooms, &""), &"")
	assert_eq(MusicFacts.place_of(Vector3(100, 0, 3.5), rooms, &""), &"garage")
	assert_eq(MusicFacts.place_of(Vector3(100, 0, 5), rooms, &"garage"), &"garage")
	assert_eq(MusicFacts.place_of(Vector3(100, 0, 7), rooms, &"garage"), &"")
	assert_eq(MusicFacts.place_of(Vector3.ZERO, {}, &"casino"), &"")


func test_raeume_aus_standorten_und_automaten() -> void:
	var world: FakeWorld = autofree(FakeWorld.new())
	for b: Node3D in world.buildings.values():
		world.add_child(b)
	var sites := SiteRoster.new()
	for cfg: Dictionary in [{"id": &"garage", "tier": 1}, {"id": &"hall", "tier": 2}, {"id": &"campus", "tier": 4}, {"id": &"ohne_haus", "tier": 5}]:
		sites.add(cfg)
	var rooms := MusicFacts.rooms_of(world, sites)
	assert_eq(rooms.keys(), [&"garage", &"hall", &"campus"], "ohne Gebäude kein Raum, ohne Automaten kein Casino")
	assert_eq(rooms[&"campus"].tier, 4)
	var play := CasinoPlay.new()
	play.setup([FakeLook.new(), FakeLook.new()], [Transform3D(), Transform3D(Basis(), Vector3(3.0, 0, 0))])
	play.position = Vector3(50, 0, 0)
	world.add_child(play)
	add_child(world)
	rooms = MusicFacts.rooms_of(world, sites)
	assert_eq(MusicFacts.place_of(Vector3(51, 1, 2), rooms, &""), MusicFacts.CASINO)
	assert_eq(MusicFacts.place_of(Vector3(51, 1, 9), rooms, &""), &"")
	for m in play.machines:
		m.visual.free()


func test_krise_in_der_simulation() -> void:
	var sim := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	assert_false(MusicFacts.in_crisis(sim), "der Start mit wenig Geld ist keine Krise")
	sim.ledger.cash = -sim.ledger.credit_limit * 0.9
	assert_true(MusicFacts.in_crisis(sim))
	sim.ledger.cash = 5000.0
	var grid: PowerGrid = sim.sites.rented()[0].grid
	grid.circuits[0].tripped = true
	assert_true(MusicFacts.in_crisis(sim))
	grid.circuits[0].tripped = false
	assert_false(MusicFacts.in_crisis(sim))
