extends GutTest
## Effekte und Klänge: Wackeln, Serien, Vorräte, Blitzbremse, Geldanzeige, Meilensteine, Einstellungen.

const DT := 1.0 / 60.0


# --- Kamerawackeln ---------------------------------------------------------

func test_trauma_bleibt_im_rahmen_und_laeuft_aus() -> void:
	var t := Trauma.new()
	assert_eq(t.tilt(), Vector3.ZERO, "ohne Stoß steht das Bild")
	for i in 10:
		t.add(0.4)
	assert_eq(t.level, 1.0, "viele Stöße gehen nie über das Maximum")
	for i in 120:
		t.step(DT)
		var tilt := t.tilt().abs()
		assert_true(tilt.x <= Trauma.MAX_TILT.x and tilt.y <= Trauma.MAX_TILT.y and tilt.z <= Trauma.MAX_TILT.z)
	assert_eq(t.level, 0.0, "nach zwei Sekunden ist Ruhe")
	assert_false(t.active())


func test_kleine_stoesse_bleiben_klein() -> void:
	var small := Trauma.new()
	small.add(0.2)
	var big := Trauma.new()
	big.add(0.8)
	assert_almost_eq(big.power() / small.power(), 16.0, 0.01, "der Ausschlag wächst mit dem Quadrat")


func test_regler_auf_null_heisst_kein_wackeln() -> void:
	var t := Trauma.new()
	t.strength = 0.0
	t.add(1.0)
	t.step(DT)
	assert_eq(t.tilt(), Vector3.ZERO)
	assert_false(t.active())


# --- Serien ----------------------------------------------------------------

func test_serie_klingt_mit_jedem_treffer_hoeher() -> void:
	var c := Combo.new(2.0, 9)
	var before := 0.0
	for i in 10:
		var pitch := Combo.pitch(c.hit(i * 0.5))
		assert_gt(pitch, before)
		before = pitch
	assert_almost_eq(Combo.pitch(0), 1.0, 0.0001)
	assert_almost_eq(Combo.pitch(5), 2.0, 0.0001, "nach fünf Stufen eine Oktave höher")
	assert_eq(c.hit(5.0), 9, "oben ist Schluss")
	assert_eq(c.hit(8.0), 0, "nach einer Pause geht es unten los")
	c.hit(8.5)
	c.reset()
	assert_eq(c.hit(8.6), 0)


# --- Teilchen und Blitze ---------------------------------------------------

func test_vorrat_laeuft_nie_ueber() -> void:
	var ring := ParticleRing.new(50)
	for i in 1000:
		var slot := ring.take(i * 0.001, 5.0)
		assert_between(slot, 0, 49)
	assert_eq(ring.count(1.0), 50, "mehr als der Vorrat lebt nie")
	assert_true(ring.alive(5.9))
	assert_false(ring.alive(6.1), "danach wird nichts mehr gezeichnet")


func test_hoechstens_drei_blitze_je_sekunde() -> void:
	var gate := FlashGate.new()
	var flashes := 0
	for i in 60:
		flashes += 1 if gate.allow(100.0 + i / 60.0) else 0
	assert_between(flashes, 1, 3)
	assert_true(gate.allow(200.0))
	assert_true(gate.allow(200.001), "Licht und Bildrand im selben Augenblick sind ein Blitz")


# --- Geldanzeige -----------------------------------------------------------

func test_geldanzeige_zaehlt_hoch_und_wirft_muenzen() -> void:
	var m := CashMeter.new()
	assert_eq(m.step(10000.0, DT), 0, "der erste Stand ist keine Einnahme")
	assert_eq(m.shown, 10000.0)
	assert_eq(m.step(260000.0, DT), CashMeter.MAX_COINS, "große Beträge regnen")
	assert_between(m.shown, 10000.0, 260000.0)
	for i in 180:
		assert_eq(m.step(260000.0, DT), 0)
	assert_eq(m.shown, 260000.0, "am Ende stimmt die Zahl genau")
	assert_eq(m.step(100.0, DT), 0, "Ausgaben werfen keine Münzen")


func test_laufende_einnahmen_werfen_nur_ab_und_zu_muenzen() -> void:
	var m := CashMeter.new()
	var cash := 10000.0
	var throws := 0
	for i in 60 * 30:
		cash += 0.5
		var coins := m.step(cash, DT)
		assert_lte(coins, 5)
		throws += 1 if coins > 0 else 0
	assert_between(throws, 3, 5)


# --- Meilensteine ----------------------------------------------------------

func test_meilensteine_haben_die_richtige_groesse() -> void:
	for type: StringName in [&"model_released", &"seed_closed", &"series_a_closed"]:
		assert_eq(Milestones.of({"type": type}).tier, Milestones.Tier.HUGE)
	assert_eq(Milestones.of({"type": &"training_done"}).tier, Milestones.Tier.BIG)
	assert_eq(Milestones.of({"type": &"order_placed"}).tier, Milestones.Tier.MEDIUM)
	assert_true(Milestones.of({"type": &"gibt_es_nicht"}).is_empty())
	assert_true(Milestones.of({"type": &"investor_result", "ok": false}).bad, "eine Absage ist kein Fest")
	assert_eq(Milestones.of({"type": &"investor_result", "ok": true}).tier, Milestones.Tier.BIG)
	assert_gt(Milestones.confetti(Milestones.Tier.HUGE), Milestones.confetti(Milestones.Tier.BIG))
	assert_eq(Milestones.confetti(Milestones.Tier.MEDIUM), 0)


func test_grosse_meilensteine_haben_ein_vollstaendiges_banner() -> void:
	for type: StringName in Milestones.EVENTS:
		var m: Dictionary = Milestones.EVENTS[type]
		if m.tier >= Milestones.Tier.BIG:
			assert_true(m.has("kicker") and m.has("color") and m.sound != "", String(type))
	assert_eq(Milestones.headline({"type": &"model_released", "name": "Blobby v1"}), "Blobby v1")
	assert_eq(Milestones.headline({"type": &"contract_signed", "company": "Acme"}), "Acme")
	assert_true(Milestones.headline({"type": &"seed_closed", "amount": 250000.0}).begins_with("+"))


func test_alle_meilensteine_gibt_es_wirklich() -> void:
	var code := ""
	for path in _scripts("res://core/sim"):
		code += FileAccess.get_file_as_string(path)
	for type: StringName in Milestones.EVENTS:
		assert_true(code.contains("&\"%s\"" % type), "Ereignis %s wird nirgends ausgelöst" % type)


# --- Klänge ----------------------------------------------------------------

func test_alle_verwendeten_klangnamen_existieren() -> void:
	ArcherySounds.add()                      # entstehen sonst erst mit dem Bogenplatz
	CurlingSounds.add()
	StackSounds.add()
	var names := {}
	var call := RegEx.create_from_string("Sfx\\.play\\(([^,)]*(?:\\[[^\\]]*\\])?[^,)]*)")
	var quoted := RegEx.create_from_string("\"([a-z][a-z0-9_]*)\"")
	for dir: String in ["actors", "building", "casino", "core", "effects", "items", "minigames", "ui", "vehicles", "world"]:
		for path in _scripts("res://" + dir):
			for hit in call.search_all(FileAccess.get_file_as_string(path)):
				var arg := hit.get_string(1)
				# „was == "slip"“ ist ein Vergleich, kein Klang
				arg = RegEx.create_from_string("==\\s*\"[^\"]*\"").sub(arg, "", true)
				for q in quoted.search_all(arg):
					names[q.get_string(1)] = path
	for type: StringName in Milestones.EVENTS:
		names[Milestones.EVENTS[type].sound] = "milestones.gd"
	for sound: String in ["step_hard", "step_grass", "step_sand", "latch", "gpu_in", "skid", "gravel", "hum", "car"]:
		names[sound] = "fx.gd"
	names.erase("")
	assert_gt(names.size(), 40)
	for sound: String in names:
		assert_true(Sfx.streams.has(sound), "Klang „%s“ fehlt (%s)" % [sound, names[sound]])


func test_schleifen_laufen_endlos() -> void:
	for sound: String in ["hum", "skid", "gravel", "car"]:
		assert_eq((Sfx.streams[sound] as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD, sound)


func test_echte_aufnahmen_gehen_vor_und_sind_eingemessen() -> void:
	for sound: String in Sfx.MEASURED:
		assert_true(Sfx.streams.get(sound) is AudioStreamOggVorbis, sound)
		assert_eq(float(Sfx._gain[sound]), Sfx.GAIN_WAV, sound)
	# Schritte hört man ständig: genug Varianten, damit sich keiner als Muster einprägt
	for sound: String in ["step_hard", "step_grass", "step_sand"]:
		assert_gt((Sfx._variants[sound] as Array).size(), 4, sound)


func test_busse_sind_getrennt_und_am_ende_sitzt_ein_limiter() -> void:
	for bus: StringName in [Sfx.BUS_WORLD, Sfx.BUS_UI]:
		assert_gt(AudioServer.get_bus_index(bus), 0)
		assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(bus)), &"Master")
	assert_true(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)


# --- Stauchen und Einstellungen --------------------------------------------

func test_stauchen_federt_zurueck_und_laesst_nichts_verbogen() -> void:
	var node := Node3D.new()
	add_child_autofree(node)
	node.position = Vector3(0, 0.2, 0)
	var squash := FxSquash.new()
	squash.hit(node, 0.25, Vector3(0.6, 0.4, 0.6))
	var low := 1.0
	for i in 240:
		squash.step(DT)
		low = minf(low, node.scale.y)
		# Die Unterseite bleibt am Boden
		assert_almost_eq(node.position.y - 0.2 * node.scale.y, 0.0, 0.001)
	assert_between(low, 1.0 - FxSquash.LIMIT, 0.95)
	assert_eq(squash.count(), 0)
	assert_eq(node.scale, Vector3.ONE)
	assert_eq(node.position, Vector3(0, 0.2, 0))


func test_einstellungen_werden_gespeichert() -> void:
	const PATH := "user://_test_fx.cfg"
	var a := FxSettings.new()
	a.put(&"shake", 0.35)
	a.put(&"world", 7.0)
	a.put(&"unbekannt", 1.0)
	assert_false(a.values.has(&"unbekannt"))
	a.write(PATH)
	var b := FxSettings.new()
	b.read(PATH)
	assert_almost_eq(float(b.values[&"shake"]), 0.35, 0.0001)
	assert_eq(float(b.values[&"world"]), 1.0, "auf 0 bis 1 begrenzt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	a.calm = true
	a.write(PATH)
	assert_false(FileAccess.file_exists(PATH), "--calm überschreibt die gespeicherten Werte nicht")


func test_ohne_buehne_passiert_nichts() -> void:
	assert_null(Fx.stage, "headless gibt es keine Bühne")
	assert_eq(Fx.count_cash(1234.0), 1234.0)
	Fx.crate(Vector3.ZERO, Color.BROWN, Vector3.ONE)
	Fx.milestone({"type": &"seed_closed", "amount": 1.0}, [Vector3.ZERO] as Array[Vector3])
	pass_test("kein Fehler ohne Bühne")


func test_einstellungsfeld_im_menue() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)
	assert_true(panel.is_open(), "im Menü geht es sofort auf")
	for key: StringName in FxSettings.DEFAULTS:
		assert_true(panel._sliders.has(key) or key in [&"invert_y", &"fullscreen", &"van_outside"], "Regler für %s" % key)
	panel.free()


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	return out
