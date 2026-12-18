extends GutTest
## Firmenauftritt: Namen säubern, Farben prüfen, Modellnamen, Speichern, Befehl über AppCommands.


func test_defaults() -> void:
	var b := Brand.new()
	assert_eq(b.company, Brand.DEFAULT_NAME)
	assert_eq(b.model_title("v0 Mini"), "Blob v0 Mini")
	assert_eq(b.initials(), "GL")
	assert_ne(b.primary, b.secondary)


func test_clean_strips_control_chars_and_spaces() -> void:
	assert_eq(Brand.clean("  Big\n\tCorp   AI ", 24), "Big Corp AI")
	assert_eq(Brand.clean("abcdefghij", 4), "abcd")
	assert_eq(Brand.clean(42, 10), "")
	assert_eq(Brand.clean(null, 10), "")


func test_set_identity_validates() -> void:
	var b := Brand.new()
	assert_false(b.set_identity("", "Foo", 0, 1).ok, "leerer Name")
	assert_false(b.set_identity("   ", "Foo", 0, 1).ok, "nur Leerzeichen")
	assert_false(b.set_identity("Acme", "", 0, 1).ok, "leere Familie")
	assert_false(b.set_identity("Acme", "Foo", 0, 0).ok, "gleiche Farben")
	assert_false(b.set_identity("Acme", "Foo", -1, 1).ok, "Farbe zu klein")
	assert_false(b.set_identity("Acme", "Foo", 0, Brand.COLORS.size()).ok, "Farbe zu groß")
	assert_false(b.set_identity("Acme", "Foo", "0", 1).ok, "Farbe als Text")
	assert_eq(b.revision, 0, "Fehlversuche ändern nichts")
	assert_true(b.set_identity("Acme Intelligence", "Wisp", 0, 3).ok)
	assert_eq(b.company, "Acme Intelligence")
	assert_eq(b.model_title("v1 Base"), "Wisp v1 Base")
	assert_eq(b.initials(), "AI")
	assert_eq(b.revision, 1)
	assert_true(b.set_identity("Acme Intelligence", "Wisp", 0, 3).ok)
	assert_eq(b.revision, 1, "gleicher Auftritt zählt nicht hoch")


func test_initials_single_word() -> void:
	var b := Brand.new()
	b.set_identity("zeta", "Z", 1, 2)
	assert_eq(b.initials(), "ZE")


func test_ink_is_readable() -> void:
	var b := Brand.new()
	b.set_identity("Acme", "Foo", 9, 0)  # cremeweiß
	assert_eq(b.ink_on_primary(), Color("3b3a4a"))
	b.set_identity("Acme", "Foo", 8, 0)  # dunkel
	assert_eq(b.ink_on_primary(), Color("fbf8f2"))


func test_round_trip_and_bad_save() -> void:
	var b := Brand.new()
	b.set_identity("Acme", "Wisp", 3, 4)
	var c := Brand.new()
	c.load_dict(b.to_dict())
	assert_eq(c.company, "Acme")
	assert_eq(c.family, "Wisp")
	assert_eq(c.primary, 3)
	assert_eq(c.secondary, 4)
	assert_eq(c.revision, b.revision)
	var d := Brand.new()
	d.load_dict({"company": "", "family": 7, "primary": 99, "secondary": "x"})
	assert_eq(d.company, Brand.DEFAULT_NAME)
	assert_eq(d.family, Brand.DEFAULT_FAMILY)
	assert_eq(d.primary, 5)
	assert_eq(d.secondary, 2)


func test_command_through_sim() -> void:
	var sim := GameSim.new()
	var raw := AppCommands.set_brand("Hyper\nScale", "Nimbus", 1, 6)
	var c := AppCommands.sanitize(raw)
	assert_false(c.is_empty())
	var r: Dictionary = AppCommands.apply(sim, c)
	assert_true(r.ok)
	assert_eq(sim.brand.company, "Hyper Scale")
	assert_eq(sim.brand.family, "Nimbus")
	var events := sim.take_events()
	assert_true(events.any(func(e: Dictionary) -> bool: return e.type == &"rebrand"), "Umbenennung meldet sich")
	var back := GameSim.new()
	back.load_dict(sim.to_dict())
	assert_eq(back.brand.company, "Hyper Scale")


func test_command_rejects_garbage() -> void:
	assert_true(AppCommands.sanitize({"cmd": AppCommands.SET_BRAND, "company": "A", "family": "B",
		"primary": "1", "secondary": 2}).is_empty())
	var sim := GameSim.new()
	var r: Dictionary = AppCommands.apply(sim, AppCommands.sanitize(AppCommands.set_brand("A", "B", 2, 2)))
	assert_false(r.ok)
	assert_eq(sim.brand.company, Brand.DEFAULT_NAME)


func test_release_uses_family() -> void:
	var sim := GameSim.new()
	sim.set_brand("Acme", "Wisp", 0, 1)
	assert_eq(sim.brand.model_title("v0 Mini"), "Wisp v0 Mini")
