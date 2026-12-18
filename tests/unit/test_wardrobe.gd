extends GutTest
## Hüte und Farbwahl ohne Szene.


func test_all_hats_loaded_and_sorted() -> void:
	var hats := Wardrobe.all()
	assert_eq(hats.size(), 6)
	for i in range(1, hats.size()):
		assert_true(hats[i - 1].order < hats[i].order, "sortiert nach order")


func test_every_hat_has_name_and_known_shape() -> void:
	for h in Wardrobe.all():
		assert_ne(h.display_name, "", "%s braucht einen Namen" % h.id)
		assert_true(h.shape in HatBuilder.SHAPES, "%s: Form %s bekannt" % [h.id, h.shape])
		if h.unlock != &"":
			assert_ne(h.hint, "", "%s: gesperrter Hut braucht einen Hinweis" % h.id)


func test_start_hats_are_free() -> void:
	assert_true(Wardrobe.unlocked(&"cap", {}))
	assert_true(Wardrobe.unlocked(&"beanie", {}))
	assert_true(Wardrobe.unlocked(&"", {}), "ohne Hut geht immer")


func test_milestone_hats_need_their_flag() -> void:
	assert_false(Wardrobe.unlocked(&"crown", {}))
	assert_false(Wardrobe.unlocked(&"crown", {&"released": true, &"seed": false}))
	assert_true(Wardrobe.unlocked(&"crown", {&"seed": true}))
	assert_true(Wardrobe.unlocked(&"party", {&"released": true}))


func test_allowed_falls_back_to_no_hat() -> void:
	assert_eq(Wardrobe.allowed(&"crown", {}), &"")
	assert_eq(Wardrobe.allowed(&"tophat_from_hacker", {&"seed": true}), &"")
	assert_eq(Wardrobe.allowed(&"cap", {}), &"cap")


func test_every_unlock_flag_exists_in_sim() -> void:
	var flags := GameSim.new().milestone_flags()
	for h in Wardrobe.all():
		if h.unlock != &"":
			assert_true(flags.has(h.unlock), "%s: Meilenstein %s bekannt" % [h.id, h.unlock])
			assert_false(Wardrobe.unlocked(h.id, flags), "%s: im neuen Spiel gesperrt" % h.id)


func test_free_color_keeps_wish_if_free() -> void:
	assert_eq(Wardrobe.free_color(2, [0, 1], 4), 2)


func test_free_color_takes_next_free() -> void:
	assert_eq(Wardrobe.free_color(1, [1, 2], 4), 3)
	assert_eq(Wardrobe.free_color(3, [3], 4), 0)


func test_free_color_all_taken_keeps_wish() -> void:
	assert_eq(Wardrobe.free_color(5, [0, 1, 2, 3], 4), 1)
