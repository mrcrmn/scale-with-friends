extends GutTest
## Bühne hinter dem Hauptmenü: baut sich in Schritten auf, und das Paket wandert vom Postvan in die Garage.

var stage: MenuStage


func before_all() -> void:
	stage = MenuStage.new()
	stage.dress(Color.CORAL, &"")
	add_child(stage)
	var tries := 0
	while not stage.ready_to_show and tries < 120:
		tries += 1
		await wait_process_frames(1)


func after_all() -> void:
	stage.free()


func test_steht_nach_wenigen_schritten() -> void:
	assert_true(stage.ready_to_show)
	assert_not_null(stage._garage)
	assert_eq(stage.find_children("*", "Courier", true, false).size(), 2, "Bote und eigener Blob")
	assert_eq(stage.find_children("*", "ReflectionProbe", true, false).filter(func(p: Node) -> bool: return not p.is_in_group(RoomLight.GROUP)), [],
		"jedes Raumlicht lässt sich neu aufnehmen")


func test_paket_kommt_an_und_wird_hineingetragen() -> void:
	assert_true(stage.ready_to_show)
	var seen := {}
	var parcel := false
	for i in 900:
		stage._process(0.05)
		stage._courier._process(0.05)
		stage._me._process(0.05)
		seen[stage._beat] = true
		parcel = parcel or is_instance_valid(stage._parcel)
		if stage._round == 1:
			break
	assert_eq(seen.size(), MenuStage.Beat.size(), "jeder Abschnitt kommt vor")
	assert_true(parcel, "das Paket stand auf der Einfahrt")
	assert_eq(stage._round, 1, "dann beginnt es von vorn")
	assert_almost_eq(stage._me.position.distance_to(MenuStage.HOME), 0.0, 0.3)
