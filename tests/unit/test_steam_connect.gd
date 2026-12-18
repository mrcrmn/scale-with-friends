extends GutTest


func test_lobby_from_args_finds_separate_value() -> void:
	var args := PackedStringArray(["--path", ".", "+connect_lobby", "109775241064882612"])
	assert_eq(SteamConnect.lobby_from_args(args), 109775241064882612)


func test_lobby_from_args_finds_joined_value() -> void:
	assert_eq(SteamConnect.lobby_from_args(PackedStringArray(["+connect_lobby 42"])), 42)
	assert_eq(SteamConnect.lobby_from_args(PackedStringArray(["+connect_lobby=43"])), 43)


func test_lobby_from_args_ignores_garbage() -> void:
	assert_eq(SteamConnect.lobby_from_args(PackedStringArray()), 0)
	assert_eq(SteamConnect.lobby_from_args(PackedStringArray(["+connect_lobby"])), 0)
	assert_eq(SteamConnect.lobby_from_args(PackedStringArray(["+connect_lobby", "abc"])), 0)
	assert_eq(SteamConnect.lobby_from_args(PackedStringArray(["+connect_lobby", "-5"])), 0)


func test_connect_string_round_trip() -> void:
	var line := SteamConnect.connect_string(123456789012)
	assert_eq(line, "+connect_lobby 123456789012")
	assert_eq(SteamConnect.lobby_from_line(line), 123456789012)
	assert_eq(SteamConnect.lobby_from_line("  "), 0)


func test_enter_error_texts() -> void:
	assert_eq(SteamConnect.enter_error(SteamConnect.ENTER_SUCCESS), "")
	assert_eq(SteamConnect.enter_error(4), "This garage is full.")
	assert_string_contains(SteamConnect.enter_error(99), "99")


func test_should_start_only_in_real_windows() -> void:
	assert_true(SteamConnect.should_start(false, false, false))
	assert_false(SteamConnect.should_start(true, false, false))
	assert_false(SteamConnect.should_start(false, true, false))
	assert_false(SteamConnect.should_start(false, false, true))
