extends GutTest
## Praktikanten-Hut: wer verliert, wie lange er sitzt, dass er nur überlagert, und das Modell.

const HAT := InternSync.HAT

class FakeHud extends Node:
	var toasts: Array[String] = []
	func toast(text: String, _c := Color.WHITE) -> void:
		toasts.append(text)

class FakeDarts extends RefCounted:
	var game := DartMatch.new()

class FakePool extends RefCounted:
	var game := PoolMatch.new()

class FakeSync extends RefCounted:
	var has_snapshot := true

class FakeWorld extends Node3D:
	var hud := FakeHud.new()
	var darts := FakeDarts.new()
	var pool := FakePool.new()
	var sync := FakeSync.new()
	var blobs := {}
	func _init() -> void:
		add_child(hud)

var _players := {}


func before_each() -> void:
	_players = Net.players.duplicate(true)
	Net.players = {1: {"name": "Ana", "color": 0, "hat": "cap"}, 7: {"name": "Ben", "color": 1, "hat": ""}}


func after_each() -> void:
	Net.players = _players


func _world() -> FakeWorld:
	var w: FakeWorld = autofree(FakeWorld.new())
	add_child(w)
	return w


func _sync(w: FakeWorld) -> InternSync:
	var s := InternSync.new(w)
	w.add_child(s)
	s.set_process(false)
	return s


func _blob(w: FakeWorld, id: int) -> Blob:
	var b := Blob.new()
	b.setup(id, false, Net.player_color(id), Net.player_name(id), Net.player_hat(id))
	w.blobs[id] = b
	w.add_child(b)
	b.set_physics_process(false)
	return b


func _run(s: InternSync, seconds: float) -> void:
	for i in ceili(seconds / 0.5):
		s._process(0.5)


## Partie bis kurz vor Schluss, dann macht peer sie aus.
func _win_darts(g: DartMatch, peer: int) -> void:
	for p in [1, 7]:
		g.join(p)
	g.start()
	while g.state.current() != peer:
		g._next()
	g.state.set_score(peer, 20)
	g.before = 20
	g.throw(peer, Vector2(0, 0.08))
	assert_eq(g.state.winners, [peer] as Array[int], "Partie zu Ende")


# --- Wer verliert -------------------------------------------------------------------------------

func test_dart_der_letzte_verliert() -> void:
	var g := DartMatch.new()
	assert_eq(g.loser(), 0)
	_win_darts(g, 7)
	assert_eq(g.loser(), 1)
	assert_eq(g.losers(), [1] as Array[int])


func test_dart_allein_oder_gleichstand_hat_keinen_verlierer() -> void:
	var g := DartMatch.new()
	g.join(1)
	g.start()
	g.state.finish([1] as Array[int])
	assert_eq(g.loser(), 0, "allein")
	g = DartMatch.new()
	g.join(1)
	g.join(7)
	g.start()
	g.state.finish(g.state.leaders(true))
	assert_eq(g.loser(), 0, "alle gleich gut")


func test_billard_die_ganze_seite_verliert() -> void:
	var g := PoolMatch.new()
	for p in [1, 7, 8, 9]:
		g.join(p)
	g.start()
	assert_eq(g.losers(), [] as Array[int], "läuft noch")
	g.match_state.finish(g.side_players(0))
	assert_eq(g.losers(), g.side_players(1))


func test_aussteigen_mitten_in_der_partie_heisst_verlieren() -> void:
	var m := MatchState.new(1, 4)
	var watch := LoserWatch.new()
	var nobody := func() -> Array[int]: return [] as Array[int]
	for p in [1, 7, 8]:
		m.join(p)
		assert_eq(watch.look(m, nobody), {}, "vor der Partie")
	m.leave(8)
	assert_eq(watch.look(m, nobody), {}, "vor dem Start darf man gehen")
	m.start()
	assert_eq(watch.look(m, nobody), {})
	m.leave(7)
	assert_eq(watch.look(m, nobody).lost, [7] as Array[int])
	m.leave(1)
	assert_eq(watch.look(m, nobody), {}, "allein darf man gehen")


func test_gegen_den_stammgast_darf_man_gehen() -> void:
	var g := PoolMatch.new()
	var watch := LoserWatch.new()
	g.join(1)
	g.start()
	watch.look(g.match_state, g.losers)
	g.leave(1)
	assert_eq(watch.look(g.match_state, g.losers), {})


func test_ergebnis_zaehlt_nur_einmal() -> void:
	var g := DartMatch.new()
	var watch := LoserWatch.new()
	var seen: Array[Dictionary] = []
	g.changed.connect(func() -> void:
		var r := watch.look(g.state, g.losers)
		if not r.is_empty():
			seen.append(r))
	_win_darts(g, 1)
	g.leave(7)                     # nach der Partie gehen
	g.leave(1)
	for c in g.changed.get_connections():
		g.changed.disconnect(c.callable)
	assert_eq(seen, [{"lost": [7], "won": [1]}] as Array[Dictionary])


# --- Liste --------------------------------------------------------------------------------------

func test_liste_laeuft_ab_und_faengt_beim_naechsten_mal_neu_an() -> void:
	var r := InternRoster.new()
	r.give(7, 10.0)
	assert_eq(r.step(6.0), [] as Array[int])
	r.give(7, 10.0)
	assert_eq(r.step(6.0), [] as Array[int], "wieder verloren: Uhr von vorn")
	assert_true(r.wears(7))
	assert_eq(r.step(4.0), [7] as Array[int])
	assert_false(r.wears(7))
	assert_false(r.take(7))


func test_liste_uebersteht_das_netz_und_muell() -> void:
	var r := InternRoster.new()
	r.give(7, 12.5)
	r.give(-1, 3.0)
	var late := InternRoster.new()
	late.apply_dict(bytes_to_var(var_to_bytes(r.to_dict())))
	assert_eq(late.left, r.left)
	late.apply_dict({"x": 3.0, 5: "lang", 0: 9.0, 6: 1e9})
	assert_eq(late.left, {6: InternRoster.SECONDS})
	late.apply_dict(null)
	assert_eq(late.left, {})


# --- In der Welt ----------------------------------------------------------------------------------

func test_verlierer_traegt_ihn_auf_zeit_und_bekommt_seinen_hut_zurueck() -> void:
	var w := _world()
	var s := _sync(w)
	var ana := _blob(w, 1)
	var ben := _blob(w, 7)
	_win_darts(w.darts.game, 7)
	s._process(0.1)
	assert_eq(ana.hat, &"cap", "erst fliegt der letzte Pfeil")
	_run(s, 3.0)
	assert_eq(ana.hat, HAT)
	assert_eq(ben.hat, &"")
	assert_eq(Net.player_hat(1), &"cap", "der gewählte Hut bleibt, wie er ist")
	Net.players[1].hat = "beanie"      # umziehen am Spiegel
	s.dress()
	assert_eq(ana.hat, HAT, "der Hut bleibt oben")
	_run(s, InternRoster.SECONDS)
	assert_eq(ana.hat, &"beanie")
	assert_eq(w.hud.toasts.size(), 2, "aufgesetzt und abgelaufen: %s" % [w.hud.toasts])


func test_gewonnene_revanche_erloest() -> void:
	var w := _world()
	var s := _sync(w)
	var ana := _blob(w, 1)
	var ben := _blob(w, 7)
	s.give([1])
	assert_eq(ana.hat, HAT)
	_win_darts(w.darts.game, 1)
	_run(s, 3.0)
	assert_eq(ana.hat, &"cap")
	assert_eq(ben.hat, HAT)


func test_wer_geht_nimmt_ihn_nicht_mit() -> void:
	var w := _world()
	var s := _sync(w)
	_blob(w, 1)
	s.give([7])
	assert_true(s.wears(7))
	Net.players.erase(7)
	Net.player_left.emit(7)
	assert_false(s.wears(7))
	s.give([7])
	assert_false(s.wears(7), "nach dem Trennen kommt keiner mehr nach")


func test_spaeter_gast_sieht_ihn() -> void:
	var w := _world()
	var s := _sync(w)
	s.give([7])
	var there := _world()
	var late := _sync(there)
	var ben := _blob(there, 7)
	late.apply_snapshot(bytes_to_var(var_to_bytes(s.snapshot())))
	assert_eq(ben.hat, HAT)
	assert_eq(late.hat_of(7), HAT)
	assert_eq(late.hat_of(1), &"cap")


func test_stammgast_kann_ihn_auch_tragen() -> void:
	var w := _world()
	var s := _sync(w)
	var g := w.pool.game
	g.join(1)
	g.start()
	g.match_state.finish([1] as Array[int])
	g.changed.emit()
	_run(s, 3.0)
	assert_true(s.wears(-1))
	assert_string_contains(w.hud.toasts[-1], PoolRegular.title(-1))


# --- Hut und Modell -------------------------------------------------------------------------------

func test_nicht_waehlbar_aber_tragbar() -> void:
	assert_null(Wardrobe.find(HAT))
	assert_eq(Wardrobe.allowed(HAT, {}), &"")
	assert_false(Wardrobe.all().any(func(h: HatData) -> bool: return h.id == HAT))
	assert_not_null(Wardrobe.wearable(HAT))
	assert_eq(Wardrobe.wearable(&"cap"), Wardrobe.find(&"cap"))
	assert_null(Wardrobe.wearable(&""))
	assert_null(Wardrobe.wearable(&"../cap"))
	assert_null(Wardrobe.wearable(&"tophat"))


func test_modell_sitzt_und_traegt_schrift() -> void:
	var m: BlobModel = autofree(BlobModel.new(Color.CORAL, HAT))
	add_child(m)
	assert_null(m.antenna)
	assert_between(m.top, HatBuilder.TOP, HatBuilder.TOP + 0.6)
	assert_not_null(m.find_child("InternTray", true, false))
	var labels := m._labels()
	assert_eq(labels.size(), 2)
	for l in labels:
		var wide := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
		assert_lt(absf(l.position.x) + wide * 0.5, InternHat.BADGE.x * 0.5, "%s passt aufs Schild" % l.text)
		assert_gt((l.global_basis * Vector3.BACK).dot(Vector3.FORWARD), 0.9, "Schrift zeigt nach vorn")
	m.set_shadow_only(true)
	assert_false(labels[0].visible, "in der Ich-Ansicht schwebt keine Schrift vor den Augen")
	m.show_in_mirror()
	assert_true(labels[0].visible)
	assert_eq(labels[0].layers, BlobModel.LAYER_SELF)
	m.set_shadow_only(false)
	assert_true(labels[0].visible)
	assert_eq(labels[0].layers, 1)


func test_im_van_bleibt_der_traeger_unter_dem_dach_weg() -> void:
	var walker: Node3D = add_child_autofree(Node3D.new())
	var v := BlobVisual.new(Color.CORAL, walker)
	v.hat = HAT
	add_child_autofree(v)
	var sway := v.find_child("Sway", true, false) as InternHat
	sway._process(0.016)
	assert_true(sway.tray.visible)
	v.seated = true
	sway._process(0.016)
	assert_false(sway.tray.visible)
	v.seated = false
	sway._process(0.016)
	assert_true(sway.tray.visible)


func test_traeger_schwankt_und_kommt_zur_ruhe() -> void:
	var m: BlobModel = autofree(BlobModel.new(Color.CORAL, HAT))
	add_child(m)
	var sway := m.find_child("Sway", true, false) as InternHat
	sway.set_process(false)
	sway._process(0.016)
	var most := 0.0
	for i in 30:                       # losrennen
		m.position.x += 0.016 * 4.0
		sway._process(0.016)
		most = maxf(most, sway.tray.rotation.length())
	assert_gt(most, 0.02)
	assert_lte(most, InternHat.TILT + 0.001)
	for i in 200:
		sway._process(0.016)
	assert_almost_eq(sway.tray.rotation.length(), 0.0, 0.01)
