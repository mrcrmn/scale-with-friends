extends GutTest
## Umfahren: Jedes Modell, das draußen steht, hat genau eine Klasse (bricht, biegt sich, hält).
## Schlägt das hier fehl, fehlt ein neues Modell in data/breakage/<art>.tres.

## Dateien, deren Modelle alle draußen vorkommen
const OUTSIDE: Array[String] = ["street.glb", "nature.glb", "variants.glb", "variants_props.glb", "signals.glb", "city_decor.glb", "shops_decor.glb",
	"homes_decor.glb", "outdoor_decor.glb", "country_decor.glb", "industry_decor.glb", "backs.glb", "yard.glb", "walls.glb", "substation.glb",
	"stories.glb", "town.glb", "cooling.glb", "kit.glb", "logistics.glb", "jump.glb", "curling.glb", "stack.glb", "boats/docks.glb", "boats/fleet.glb"]


func test_jedes_modell_draussen_steht_in_der_tabelle() -> void:
	for file in OUTSIDE:
		var missing := ModelShelf.names(file).filter(func(n: Variant) -> bool: return BreakTable.find(file, StringName(n)) == null)
		assert_eq(missing, [], "%s: gehört in data/breakage/" % file)


func test_jeder_eintrag_meint_ein_modell_und_steht_nur_einmal() -> void:
	var seen := {}
	for kind in BreakTable.kinds():
		for file: String in kind.models:
			var names := ModelShelf.names(file).map(func(n: Variant) -> StringName: return StringName(n))
			for m in kind.models[file]:
				assert_true(names.has(StringName(m)), "%s: %s/%s gibt es nicht" % [kind.id, file, m])
				var key := "%s/%s" % [file, m]
				assert_false(seen.has(key), "%s steht in %s und %s" % [key, seen.get(key, ""), kind.id])
				seen[key] = kind.id


func test_arten_sind_vollstaendig() -> void:
	var modes := {}
	for kind in BreakTable.kinds():
		modes[kind.mode] = true
		assert_eq(kind.resource_path.get_file().get_basename(), String(kind.id))
		if kind.mode == BreakKind.Mode.HOLDS:
			continue
		assert_between(kind.min_speed, 1.0, 7.0, kind.id)
		assert_between(kind.loss, 0.05, 4.0, kind.id)
		assert_true(ResourceLoader.exists("res://assets/audio/%s.wav" % kind.sound), kind.sound)
		assert_true(FxBreak.WORDS.has(kind.effect), kind.effect)
	assert_eq(modes.size(), 3, "bricht, biegt sich und hält")


func test_beispiele() -> void:
	for name: StringName in [&"mailbox", &"bin", &"fence", &"delineator", &"sign_post", &"bench"]:
		assert_eq(BreakTable.of_piece(name).mode, BreakKind.Mode.BREAKS, name)
	assert_eq(BreakTable.of_piece(&"lamp").mode, BreakKind.Mode.BENDS)
	assert_eq(BreakTable.find("signals.glb", &"mast").mode, BreakKind.Mode.BENDS)
	for name: StringName in [&"guardrail", &"tree_round", &"wall", &"rock"]:
		assert_eq(BreakTable.of_piece(name).mode, BreakKind.Mode.HOLDS, name)
	assert_null(BreakTable.find("street.glb", &"gibt_es_nicht"))
