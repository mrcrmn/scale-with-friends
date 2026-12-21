extends GutTest
## Lachgas: Phasen, doppeltes Tempo, dreifache Kraft, Züge in der Flasche, Mitspieler.

const DT := 1.0 / 60.0


func _run(g: GasBoost, seconds: float) -> int:
	var filled := 0
	for i in ceili(seconds / DT):
		filled += 1 if g.step(DT) else 0
	return filled


func test_ein_zug_blaest_auf_wirkt_und_laesst_nach() -> void:
	var g := GasBoost.new()
	assert_eq(g.speed(), 1.0)
	assert_eq(g.strength(), 1.0)
	assert_true(g.start(10.0))
	assert_lt(g.speed(), 1.0, "beim Inhalieren geht er langsamer")
	assert_gt(_max_mask(g), 0.95, "die Maske sitzt zwischendurch am Gesicht")
	assert_true(g.active())
	_run(g, 1.0)
	assert_almost_eq(g.level, 1.0, 0.001)
	assert_almost_eq(g.speed(), 2.0, 0.001, "doppelt so schnell")
	assert_almost_eq(g.strength(), 3.0, 0.001)
	assert_eq(g.extra_hands(), 2)
	_run(g, 10.0 + GasBoost.DEFLATE_TIME)
	assert_eq(g.phase, GasBoost.Phase.OFF)
	assert_eq(g.level, 0.0)
	assert_eq(g.speed(), 1.0, "danach wieder normal")


func _max_mask(g: GasBoost) -> float:
	var best := 0.0
	for i in ceili(GasBoost.INHALE_TIME / DT) + 1:
		g.step(DT)
		best = maxf(best, g.mask_pose())
	return best


func test_der_zug_zaehlt_genau_einmal_und_nur_wenn_er_voll_ist() -> void:
	var g := GasBoost.new()
	g.start(5.0)
	_run(g, 0.5)
	g.cancel()
	assert_eq(g.phase, GasBoost.Phase.OFF, "früh abgebrochen: nichts passiert")
	assert_eq(_run(g, 3.0), 0)
	g.start(5.0)
	assert_eq(_run(g, 3.0), 1)


func test_nachladen_erst_wenn_die_haelfte_weg_ist() -> void:
	var g := GasBoost.new()
	g.start(10.0)
	assert_false(g.start(10.0), "schon dabei")
	_run(g, GasBoost.INHALE_TIME + 1.0)
	assert_false(g.can_start(), "noch prall, der Zug wäre verschenkt")
	_run(g, 5.0)
	assert_true(g.start(10.0))
	for i in 200:
		g.step(DT)
		assert_eq(g.level, 1.0, "bleibt beim Nachladen aufgeblasen")
	assert_gt(g.left, 7.0)


func test_mitspieler_folgen_der_phase_aus_dem_netz() -> void:
	var g := GasBoost.new()
	g.follow(GasBoost.Phase.INHALE)
	_run(g, 4.0)
	assert_eq(g.phase, GasBoost.Phase.INHALE, "wartet auf das nächste Paket")
	g.follow(GasBoost.Phase.ACTIVE)
	_run(g, 120.0)
	assert_eq(g.strength(), 3.0, "endet nicht von selbst")
	g.follow(GasBoost.Phase.OFF)
	assert_eq(g.phase, GasBoost.Phase.DEFLATE, "schrumpft weich, auch wenn ein Paket fehlt")
	_run(g, 2.0)
	assert_eq(g.level, 0.0)


func test_flasche_hat_drei_zuege_und_merkt_sie_sich() -> void:
	var d := ItemDB.get_item(&"lachgas") as BoostData
	var it := ItemInstance.new(d, 5)
	assert_eq(d.puffs_left(it), 3)
	assert_eq(d.use_puff(it), 2)
	var copy := ItemInstance.from_dict(it.to_dict())
	assert_eq(d.puffs_left(copy), 2, "Füllstand wandert mit (Spielstand, Netz)")
	assert_almost_eq(d.fill(copy), 2.0 / 3.0, 0.001)
	d.use_puff(copy)
	assert_eq(d.use_puff(copy), 0)
	assert_true(Inventory.new().add(it), "passt in die Hotbar")


func test_kraft_macht_lasten_leichter() -> void:
	var c := CarryModel.new(28.0)
	assert_gt(c.load_ratio(), 1.0, "Server allein ist zu schwer")
	c.strength = 3.0
	assert_lt(c.load_ratio(), 0.5, "mit Lachgas trägt man ihn locker")
	assert_eq(CarryModel.max_hold_force(3.0), CarryModel.max_hold_force(1.0) * 3.0)


func test_im_laptop_bestellbar_und_kommt_im_karton() -> void:
	var cfg := SimConfig.from_site(SimConfig.load_site())
	var offer: Array = cfg.catalog.filter(func(o: Dictionary) -> bool: return o.id == &"lachgas")
	assert_eq(offer.size(), 1)
	assert_eq(offer[0].kind, &"paket")
	assert_false(offer[0].has("unlock"), "ab Start")
	assert_eq(cfg.hardware[&"lachgas"].kind, &"boost")
	assert_eq(Deliveries.crate_for(&"lachgas"), &"karton_lachgas")
	assert_eq(AppViews.specs(cfg.hardware[&"lachgas"]).size(), 3)


func test_blob_wird_groesser_und_wieder_normal() -> void:
	var v := BlobVisual.new(Color.WHITE, null)
	add_child_autofree(v)
	v.gas = GasBoost.new()
	v.gas.start(5.0)
	for i in 180:
		v.gas.step(DT)
		v._update_gas(DT)
	assert_between(v.size_factor(), 1.18, 1.3, "aufgeblasen")
	for i in 600:
		v.gas.step(DT)
		v._update_gas(DT)
	assert_almost_eq(v.size_factor(), 1.0, 0.01)
