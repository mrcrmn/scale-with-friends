extends GutTest
## Firmenkunden: Anfragen, Verträge mit Vorrang, SLA-Verstöße und Kündigung.


func _book_with_lead(quality := 90.0) -> EnterpriseBook:
	var b := EnterpriseBook.new(3)
	b.enabled = true
	b.step(0.1, 0.0, 0.0, quality)
	b.step(0.1, EnterpriseBook.FIRST_AFTER_H, 0.0, quality)
	return b


func test_ohne_freischaltung_keine_anfragen() -> void:
	var b := EnterpriseBook.new(3)
	for i in 100:
		b.step(1.0, float(i), 100.0, 90.0)
	assert_eq(b.leads.size(), 0)


func test_erste_anfrage_kommt_nach_kurzer_zeit() -> void:
	var b := _book_with_lead()
	assert_eq(b.leads.size(), 1)
	var l: Dictionary = b.leads[0]
	assert_between(float(l.ce), EnterpriseBook.NEED_CE.x, EnterpriseBook.NEED_CE.y)
	assert_has(EnterpriseBook.SLAS, float(l.sla))
	assert_gt(float(l.price), 0.0)


func test_anfragen_verfallen_und_sind_begrenzt() -> void:
	var b := _book_with_lead()
	var t := EnterpriseBook.FIRST_AFTER_H
	var most := 0
	while t < 200.0:
		t += 0.5
		b.step(0.5, t, 0.0, 90.0)
		most = maxi(most, b.leads.size())
		for l: Dictionary in b.leads:
			assert_lt(t, float(l.expires) + 0.001, "abgelaufene Anfragen verschwinden")
	assert_eq(most, EnterpriseBook.MAX_LEADS)


func test_annehmen_braucht_mindestqualitaet() -> void:
	var b := _book_with_lead()
	var l: Dictionary = b.leads[0]
	var r := b.accept(int(l.id), float(l.min_q) - 1.0, 5.0)
	assert_false(r.ok)
	assert_string_contains(r.reason, "quality")
	r = b.accept(int(l.id), float(l.min_q), 5.0)
	assert_true(r.ok)
	assert_eq(b.paying(), 1)
	assert_eq(b.leads.size(), 0)
	assert_eq(b.mrr(), float(l.price))


func test_vertrag_zahlt_und_belegt_rechenleistung() -> void:
	var b := _book_with_lead()
	var l: Dictionary = b.leads[0]
	b.accept(int(l.id), 99.0, 5.0)
	var r := b.step(1.0, 6.0, 1000.0, 99.0)
	assert_almost_eq(float(r.used_ce), float(l.ce), 0.001)
	assert_almost_eq(float(r.income), float(l.price) / EnterpriseBook.HOURS_PER_MONTH, 0.001)
	assert_eq(float(r.credit), 0.0)


func test_sla_bruch_gibt_gutschrift_und_dreimal_kuendigung() -> void:
	var b := _book_with_lead()
	var l: Dictionary = b.leads[0]
	b.accept(int(l.id), 99.0, 5.0)
	b.leads.clear()
	b._next_lead = 1.0e9
	var half := float(l.ce) * 0.5
	var credits := 0.0
	var lost := false
	var t := 5.0
	for i in 3 * int(EnterpriseBook.WINDOW_H):
		t += 1.0
		var r := b.step(1.0, t, half, 99.0)
		credits += float(r.credit)
		for e: Dictionary in r.events:
			lost = lost or e.type == &"contract_lost"
	assert_true(lost, "nach drei schlechten Tagen ist die Firma weg")
	assert_eq(b.paying(), 0)
	assert_almost_eq(credits, 3.0 * float(l.price) * EnterpriseBook.PENALTY, 0.01)


func test_genug_leistung_haelt_das_sla() -> void:
	var b := _book_with_lead()
	var l: Dictionary = b.leads[0]
	b.accept(int(l.id), 99.0, 5.0)
	var t := 5.0
	for i in 48:
		t += 1.0
		var r := b.step(1.0, t, float(l.ce), 99.0)
		assert_eq(float(r.credit), 0.0)
	assert_eq(int(b.contracts[0].strikes), 0)
	assert_almost_eq(float(b.contracts[0].uptime), 1.0, 0.001)


func test_vertrieb_bringt_mehr_anfragen() -> void:
	var count := func(skill: float) -> int:
		var b := EnterpriseBook.new(5)
		b.enabled = true
		var n := 0
		var t := 0.0
		while t < 300.0:
			t += 0.5
			var r := b.step(0.5, t, 0.0, 99.0, skill)
			for e: Dictionary in r.events:
				if e.type == &"lead_new":
					n += 1
			b.leads.clear()
		return n
	assert_gt(int(count.call(3.0)), int(count.call(0.0)))


func test_speichern_und_laden() -> void:
	var b := _book_with_lead()
	b.accept(int(b.leads[0].id), 99.0, 5.0)
	b.step(0.1, 30.0, 0.0, 99.0)
	var copy := EnterpriseBook.new(3)
	copy.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	assert_eq(copy.paying(), b.paying())
	assert_eq(copy.leads.size(), b.leads.size())
	assert_eq(copy.signed, 1)
	assert_true(copy.enabled)
	assert_eq(copy.mrr(), b.mrr())


## Große Aufträge zahlen je CE weniger: Sonst wächst der Umsatz im späten Spiel ohne Grenze.
func test_grosse_auftraege_bekommen_mengenrabatt() -> void:
	var per_ce := func(signed_before: int) -> float:
		var b := EnterpriseBook.new(7)
		b.signed = signed_before
		var sum := 0.0
		for i in 200:
			var l := b.make_lead(0.0)
			sum += float(l.price) / float(l.ce)
		return sum / 200.0
	var small: float = per_ce.call(0)
	var big: float = per_ce.call(60)
	gut.p("Preis je CE: erster Kunde %.0f €, nach 60 Kunden %.0f €" % [small, big])
	assert_lt(big, small * 0.85)
	assert_gt(big, small * 0.3, "auch große Kunden lohnen sich noch")


func test_grosskunden_brauchen_viel_leistung_und_wachsen() -> void:
	var b := _book_with_lead()
	var l := b.make_titan(10.0)
	assert_true(l.titan)
	assert_between(float(l.ce), EnterpriseBook.TITAN_CE.x, EnterpriseBook.TITAN_CE.y)
	assert_has(EnterpriseBook.TITANS, l.company)
	b.leads = [l]
	var before := b.signed
	assert_true(b.accept(int(l.id), 200.0, 11.0).ok)
	assert_eq(b.titans_signed, 1)
	assert_eq(b.signed, before, "gewöhnliche Anfragen wachsen dadurch nicht")


func test_grosskunden_melden_sich_nur_mit_rechenzentrum() -> void:
	for on: bool in [false, true]:
		var b := _book_with_lead()
		b.titans = on
		var seen := 0
		for i in 600:
			b.step(0.5, 10.0 + i * 0.5, 0.0, 200.0)
			seen += b.leads.filter(func(l: Dictionary) -> bool: return bool(l.get("titan", false))).size()
		assert_eq(seen > 0, on)
