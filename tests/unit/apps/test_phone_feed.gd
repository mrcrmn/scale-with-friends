extends GutTest
## Tests für Benachrichtigungen und Nachrichten des Telefons.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func test_sicherung_meldet_alarm() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"breaker_tripped", "circuit": 1, "t": 2.0}])
	assert_eq(n.size(), 1)
	assert_eq(n[0].level, PhoneFeed.ALERT)
	assert_true(n[0].buzz)
	assert_string_contains(n[0].body, "Circuit 2")
	assert_eq(f.unread(), 1)


func test_neuer_tag_bleibt_still() -> void:
	var f := PhoneFeed.new()
	assert_true(f.push_events([{"type": &"new_day", "day": 2, "t": 24.0}]).is_empty())


func test_abholung_nennt_den_laden() -> void:
	var f := PhoneFeed.new()
	var o := {"id": 1, "name": "RackLord R2 (2U)", "qty": 1, "kind": &"abholung", "shop": "Classified Kai", "total": 4200.0}
	var n := f.push_events([{"type": &"order_arrived", "order": o, "t": 1.0}])
	assert_eq(n[0].title, "Ready for pickup")
	assert_string_contains(n[0].body, "Classified Kai")


func test_angebot_landet_im_chat() -> void:
	var f := PhoneFeed.new()
	var offer := {"investor": "Henrike Hebel", "fund": "Leverage Ventures", "amount": 250000.0, "equity": 0.07,
		"conditions": ["One seat on the board"]}
	f.push_events([{"type": &"seed_offer", "offer": offer, "t": 50.0}])
	assert_eq(f.unread_messages(), 1)
	var threads := f.thread_list({"time_h": 50.0, "day": 3, "hour": 2.0})
	assert_eq(threads[0].name, "Henrike Hebel")
	assert_string_contains(f.threads["Henrike Hebel"].messages[0].text, "One seat on the board")
	f.open_thread("Henrike Hebel")
	assert_eq(f.unread_messages(), 0)
	assert_eq(f.unread(), 0, "Die Meldung gilt mit dem Verlauf als gelesen")


func test_gelesen_je_app() -> void:
	var f := PhoneFeed.new()
	f.push_events([{"type": &"overdrawn", "cash": -5.0, "t": 1.0}, {"type": &"gpu_failed", "uid": 3, "t": 1.5}])
	assert_eq(f.unread(PhoneFeed.BANK), 1)
	f.mark_app_read(PhoneFeed.BANK)
	assert_eq(f.unread(), 1)
	assert_eq(f.view({}, &"")[0].title, "GPU failure", "neueste zuerst")


func test_obergrenze() -> void:
	var f := PhoneFeed.new()
	for i in PhoneFeed.MAX_ITEMS + 10:
		f.push_events([{"type": &"overdrawn", "t": float(i)}])
	assert_eq(f.items.size(), PhoneFeed.MAX_ITEMS)


func test_speichern_und_laden() -> void:
	var f := PhoneFeed.new()
	f.push_events([{"type": &"candidate_available", "candidate": {"name": "Jonas", "salary": 1500.0}, "t": 3.0}])
	var g := PhoneFeed.new()
	g.load_dict(bytes_to_var(var_to_bytes(f.to_dict())))
	assert_eq(g.items.size(), 1)
	assert_eq(g.unread_messages(), 1)
	var n := g.push_events([{"type": &"overdrawn", "t": 4.0}])
	assert_gt(int(n[0].id), int(g.items[0].id), "IDs laufen nach dem Laden weiter")


func test_alle_sim_ereignisse_ohne_fehler() -> void:
	## Ein echter Spielverlauf darf keine Laufzeitfehler im Feed auslösen
	var s := Fixture.with_server(GameSim.new(Fixture.config()))
	var f := PhoneFeed.new()
	s.order(&"gpu_verdia")
	s.order(&"server_racklord_2u")
	s.set_allocation(0.0, 1.0, 0.0)
	s.start_training(&"v0_mini")
	for i in 60:
		s.step(1.0)
		f.push_events(s.take_events())
	assert_gt(f.items.size(), 3)


func test_halle_wird_angeboten_und_gemietet() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"site_available", "site": &"hall", "name": "Business park hall", "tier": 2,
		"rent_month": 6000.0, "deposit": 18000.0, "t": 10.0}])
	assert_eq(n.size(), 1)
	assert_eq(n[0].app, PhoneFeed.SITES)
	assert_string_contains(n[0].title, "Business park hall")
	assert_eq(f.unread_messages(), 1, "der Makler schreibt")
	n = f.push_events([{"type": &"site_rented", "site": &"hall", "name": "Business park hall", "tier": 2,
		"rent_month": 6000.0, "t": 11.0}])
	assert_eq(n[0].level, PhoneFeed.GOOD)


func test_alarm_nennt_den_fremden_standort() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"breaker_tripped", "circuit": 0, "site": &"hall", "site_name": "Business park hall", "t": 2.0}])
	assert_string_contains(n[0].title, "Business park hall")
	n = f.push_events([{"type": &"overheat", "temp": 41.0, "site": &"garage", "site_name": "Suburban garage", "t": 3.0}])
	assert_false(n[0].title.contains("Suburban garage"), "die Garage braucht keinen Ortsnamen")


# --- Ereignisse ---------------------------------------------------------------------------

func _ev(type: StringName, id: StringName, fx: Dictionary, extra := {}) -> Dictionary:
	var e := {"type": type, "id": id, "name": "Heat wave", "desc": "It gets hot.", "end_text": "", "app": PhoneFeed.STATUS,
		"effects": fx, "t": 80.0}
	e.merge(extra, true)
	return e


func test_ereignis_beginnt_und_endet() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([_ev(&"event_started", &"heat_wave", {&"outside_temp": 8.0})])
	assert_eq(n.size(), 1)
	assert_eq(n[0].title, "Heat wave")
	assert_eq(n[0].level, PhoneFeed.WARN)
	assert_eq(n[0].app, PhoneFeed.STATUS)
	assert_true(f.push_events([_ev(&"event_ended", &"heat_wave", {})]).is_empty(), "ohne Endtext still")
	n = f.push_events([_ev(&"event_ended", &"heat_wave", {}, {"end_text": "It is over."})])
	assert_eq(n[0].level, PhoneFeed.GOOD)
	assert_eq(n[0].body, "It is over.")


func test_viraler_moment_ist_gut() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([_ev(&"event_started", &"viral_moment", {&"demand": 3.0}, {"app": PhoneFeed.PRICING})])
	assert_eq(n[0].level, PhoneFeed.GOOD)
	assert_eq(n[0].app, PhoneFeed.PRICING)


func test_netzausfall_eine_meldung_statt_vieler() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([
		_ev(&"event_started", &"blackout", {&"blackout": 1.0}),
		{"type": &"breaker_tripped", "circuit": -1, "site": &"garage", "site_name": "Garage", "blackout": true, "t": 80.0},
		{"type": &"blackout", "sites": ["Garage"], "saved": 1, "t": 80.0},
	])
	assert_eq(n.size(), 1)
	assert_eq(n[0].level, PhoneFeed.ALERT)
	assert_string_contains(n[0].body, "Garage")
	assert_string_contains(n[0].body, "backup power")
	n = f.push_events([{"type": &"blackout", "sites": [], "saved": 2, "t": 81.0}])
	assert_eq(n[0].level, PhoneFeed.GOOD, "USV hat alles gerettet")


func test_presse_bringt_chat_und_bankmeldung() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([_ev(&"event_started", &"press_outage", {&"credits_days": 1.0, &"churn": 0.05}),
		{"type": &"press_fallout", "credits": 320.0, "users": 41.6, "t": 80.0}])
	assert_eq(n.size(), 1)
	assert_eq(n[0].app, PhoneFeed.BANK)
	assert_string_contains(n[0].body, "42")
	assert_true(f.threads.has(PhoneFeed.REPORTER))


func test_abwerben_und_investor() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"staff_poached", "id": 2, "name": "Ada", "rival": "closedai", "t": 80.0}])
	assert_eq(n[0].level, PhoneFeed.ALERT)
	assert_string_contains(n[0].body, "closedai")
	n = f.push_events([{"type": &"poach_failed", "id": 2, "name": "Ada", "t": 81.0}])
	assert_eq(n[0].level, PhoneFeed.GOOD)
	n = f.push_events([{"type": &"investor_result", "ok": false, "amount": 0.0, "why": &"hot", "t": 82.0}])
	assert_eq(n[0].level, PhoneFeed.WARN)
	assert_string_contains(n[0].body, "overheating")
	n = f.push_events([{"type": &"investor_result", "ok": true, "amount": 20000.0, "t": 83.0}])
	assert_eq(n[0].level, PhoneFeed.GOOD)


func test_konferenz_kandidatin_schreibt_anders() -> void:
	var f := PhoneFeed.new()
	var c := {"id": &"noor", "name": "Noor", "role": &"researcher", "salary": 4200.0}
	f.push_events([{"type": &"candidate_available", "candidate": c, "conference": true, "t": 80.0}])
	assert_string_contains(f.threads["Noor"].messages[0].text, "Neural Nonsense Summit")


# --- Nachbarschaft ------------------------------------------------------------------------

func test_nachbarn_eskalieren_in_der_lokalzeitung() -> void:
	var f := PhoneFeed.new()
	var levels := []
	for stage in [1, 2, 3]:
		var n := f.push_events([{"type": &"neighbors", "site": &"garage", "site_name": "Suburban garage",
			"stage": stage, "up": true, "main": true, "t": float(stage)}])
		assert_eq(n.size(), 1)
		assert_eq(n[0].app, PhoneFeed.NEWS)
		assert_string_contains(n[0].title, PhoneFeed.LOCAL_PAPER)
		assert_false(n[0].title.contains("%s") or n[0].body.contains("%s"), "Platzhalter gefüllt")
		levels.append(n[0].level)
	assert_eq(levels, [PhoneFeed.INFO, PhoneFeed.WARN, PhoneFeed.ALERT])
	assert_eq(f.unread_messages(), 3, "Doris schreibt bei jeder Stufe")


func test_nachbarn_beruhigen_sich() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"neighbors", "site": &"garage", "site_name": "Suburban garage",
		"stage": 0, "up": false, "main": true, "t": 1.0}])
	assert_eq(n[0].level, PhoneFeed.GOOD)
	assert_eq(f.unread_messages(), 0)


func test_halle_ohne_nachbarin() -> void:
	var f := PhoneFeed.new()
	f.push_events([{"type": &"neighbors", "site": &"hall", "site_name": "Business park hall",
		"stage": 1, "up": true, "main": false, "t": 1.0}])
	assert_eq(f.unread_messages(), 0, "Doris wohnt neben der Garage")


func test_strassenfest() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"street_party", "site": &"garage", "site_name": "Suburban garage",
		"cost": 1500.0, "stage": 1, "before": 2, "main": true, "t": 1.0}])
	assert_eq(n[0].level, PhoneFeed.GOOD)
	assert_string_contains(n[0].body, "1,500")
	assert_eq(f.unread_messages(), 1)


func test_verlauf_als_anzeigedaten() -> void:
	var f := PhoneFeed.new()
	var st := {"time_h": 50.0, "day": 3, "hour": 2.0}
	assert_eq(f.conversation("Niemand", st), {"role": "", "messages": []})
	f.push_events([{"type": &"rebrand", "old": "Alt", "name": "Neu", "t": 48.0}])
	f.reply("Henrike", "Deal!", 49.0)
	var c := f.conversation("Henrike", st)
	assert_eq(c.messages, [{"text": "Deal!", "mine": true, "time_text": Fmt.stamp(49.0, st)}])


func test_stromnetz_meldet_engpass_ausfall_und_ende() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([
		{"type": &"grid_tight", "ratio": 0.94, "t": 1.0},
		{"type": &"grid_overload", "district": &"harbor", "name": "Harbor", "from": "", "t": 2.0},
		{"type": &"grid_overload", "district": &"industrial", "name": "Industrial Park", "from": "Harbor", "t": 3.0},
		{"type": &"grid_restored", "district": &"industrial", "name": "Industrial Park", "t": 4.0}])
	assert_eq(n.map(func(x: Dictionary) -> StringName: return x.level), [PhoneFeed.WARN, PhoneFeed.ALERT, PhoneFeed.INFO, PhoneFeed.GOOD])
	assert_eq(n[1].app, PhoneFeed.POWER, "führt zur App Power")
	assert_string_contains(n[2].body, "Harbor")
	for x: Dictionary in n:
		assert_false((x.title + x.body).contains("%s"), "Platzhalter gefüllt")
	assert_eq(f.unread_messages(), 1, "das Umspannwerk schreibt nur beim ersten Viertel")


func test_doris_weiss_welches_viertel_dunkel_ist() -> void:
	for home: bool in [true, false]:
		var f := PhoneFeed.new()
		f.push_events([{"type": &"neighbors", "site": &"garage", "site_name": "Suburban garage", "stage": 3, "up": true,
			"main": true, "why": &"outage", "district": "Harbor", "home": home, "t": 1.0}])
		var text := JSON.stringify(f.to_dict())
		assert_eq(text.contains("Harbor"), not home)
		assert_eq(text.contains("The whole street is dark"), home)


func test_umgefahrene_schilder_geben_eine_nachricht_der_stadt() -> void:
	var f := PhoneFeed.new()
	var n := f.push_events([{"type": &"street_wreck", "count": 8, "t": 30.0}])
	assert_eq(n.size(), 1)
	assert_string_contains(n[0].body, "8 items")
	assert_eq(f.threads["Valley Roadworks"].messages.size(), 1)
