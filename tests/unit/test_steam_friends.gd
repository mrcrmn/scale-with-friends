extends GutTest

const APP := 480


func _f(id: int, name: String, state: int, app := 0, in_lobby := false) -> Dictionary:
	return SteamFriends.make(id, name, state, app, in_lobby)


func test_offline_and_invisible_are_not_online() -> void:
	assert_false(SteamFriends.is_online(_f(1, "a", SteamFriends.OFFLINE)))
	assert_false(SteamFriends.is_online(_f(1, "a", SteamFriends.INVISIBLE)))
	assert_true(SteamFriends.is_online(_f(1, "a", SteamFriends.AWAY)))


func test_can_invite_only_online_friends_outside_the_lobby() -> void:
	assert_true(SteamFriends.can_invite(_f(1, "a", SteamFriends.ONLINE)))
	assert_true(SteamFriends.can_invite(_f(1, "a", SteamFriends.BUSY, 730)))
	assert_false(SteamFriends.can_invite(_f(1, "a", SteamFriends.ONLINE, APP, true)))
	assert_false(SteamFriends.can_invite(_f(1, "a", SteamFriends.OFFLINE)))


func test_sorted_puts_players_of_this_game_first_and_offline_last() -> void:
	var list := [
		_f(1, "offline", SteamFriends.OFFLINE),
		_f(2, "here", SteamFriends.ONLINE, APP, true),
		_f(3, "away", SteamFriends.AWAY),
		_f(4, "other game", SteamFriends.ONLINE, 730),
		_f(5, "free", SteamFriends.ONLINE),
		_f(6, "same game", SteamFriends.ONLINE, APP),
	]
	var names := SteamFriends.sorted(list, APP).map(func(f: Dictionary) -> String: return f.name)
	assert_eq(names, ["same game", "free", "other game", "away", "here", "offline"])


func test_sorted_orders_by_name_ignoring_case_and_keeps_input() -> void:
	var list := [_f(1, "bert", SteamFriends.ONLINE), _f(2, "Anna", SteamFriends.ONLINE), _f(3, "carl", SteamFriends.ONLINE)]
	var names := SteamFriends.sorted(list, APP).map(func(f: Dictionary) -> String: return f.name)
	assert_eq(names, ["Anna", "bert", "carl"])
	assert_eq(list[0].name, "bert", "Eingabe bleibt unverändert")


func test_filtered_matches_part_of_the_name() -> void:
	var list := [_f(1, "Pixelpilz", SteamFriends.ONLINE), _f(2, "Rack Rabbit", SteamFriends.ONLINE)]
	assert_eq(SteamFriends.filtered(list, "  rab ").size(), 1)
	assert_eq(SteamFriends.filtered(list, "PIX")[0].id, 1)
	assert_eq(SteamFriends.filtered(list, "").size(), 2)
	assert_eq(SteamFriends.filtered(list, "xyz").size(), 0)


func test_status_text_and_tone() -> void:
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.ONLINE, APP), APP), "In Scale with Friends")
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.ONLINE, 730), APP), "In another game")
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.SNOOZE), APP), "Away")
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.BUSY), APP), "Busy")
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.LOOKING_TO_PLAY), APP), "Online")
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.ONLINE, APP, true), APP), "In your garage")
	assert_eq(SteamFriends.status_text(_f(1, "a", SteamFriends.INVISIBLE), APP), "Offline")
	assert_eq(SteamFriends.status_tone(_f(1, "a", SteamFriends.ONLINE), APP), &"ok")
	assert_eq(SteamFriends.status_tone(_f(1, "a", SteamFriends.AWAY), APP), &"warn")
	assert_eq(SteamFriends.status_tone(_f(1, "a", SteamFriends.OFFLINE), APP), &"neutral")


func test_sample_covers_every_group() -> void:
	var ranks := {}
	for f: Dictionary in SteamFriends.sample(APP):
		ranks[SteamFriends.rank(f, APP)] = true
	assert_eq(ranks.size(), 6)
