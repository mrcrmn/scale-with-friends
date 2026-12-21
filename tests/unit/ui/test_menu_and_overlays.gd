extends GutTest
## Hauptmenü, Profil und die Karten über dem Spiel (Kleiderschrank, Freunde einladen).

const Menu := preload("res://ui/main_menu.gd")
const PROFILE := "user://_test_profile.cfg"

var _path := ""


func before_each() -> void:
	_path = PlayerProfile.path
	PlayerProfile.path = PROFILE


func after_each() -> void:
	DirAccess.remove_absolute(PROFILE)
	PlayerProfile.path = _path
	Net.preferred_hat = ""
	Net.preferred_color = 0


func _menu() -> Control:
	var m: Control = Menu.new()
	add_child_autofree(m)
	return m


func test_profil_behaelt_andere_werte() -> void:
	assert_null(PlayerProfile.open(), "Noch kein Profil")
	PlayerProfile.save({"name": "Mira", "color": 2})
	PlayerProfile.save({"color": 3, "hat": "cap"})
	var cfg := PlayerProfile.open()
	assert_eq(PlayerProfile.value(cfg, "name", ""), "Mira")
	assert_eq(PlayerProfile.value(cfg, "color", 0), 3)
	assert_eq(PlayerProfile.value(cfg, "hat", ""), "cap")
	assert_eq(PlayerProfile.value(cfg, "nix", 7), 7)


func test_menue_liest_und_schreibt_das_profil() -> void:
	PlayerProfile.save({"name": "Mira", "color": 2, "hat": "cap"})
	var m := _menu()
	assert_eq(m._name_edit.text, "Mira")
	assert_eq(m._color, 2)
	m._select_color(1)
	m._name_edit.text = "  Jo "
	m._on_solo()
	assert_eq(PlayerProfile.value(PlayerProfile.open(), "name", ""), "Jo")
	assert_eq(PlayerProfile.value(PlayerProfile.open(), "color", 0), 1)
	assert_eq(PlayerProfile.value(PlayerProfile.open(), "hat", ""), "cap")
	assert_eq(Net.preferred_color, 1)
	assert_not_null(m._loading, "Ladebildschirm steht")


func test_beitreten_klappt_auf_und_startet() -> void:
	var m := _menu()
	watch_signals(m)
	assert_false(m._join_panel.visible)
	m._toggle_join()
	assert_true(m._join_panel.visible)
	m._ip_edit.text = " 10.0.0.7 "
	m._port_edit.text = "1234"
	m._name_edit.text = "Jo"
	m._on_join()
	await wait_seconds(Menu.LOAD_DELAY + 0.3)
	assert_signal_emitted_with_parameters(m, "join_pressed", ["Jo", "10.0.0.7", 1234])


func test_kleiderschrank_baut_und_schliesst() -> void:
	var w := WardrobeOverlay.new(null)
	add_child_autofree(w)
	watch_signals(w)
	assert_eq(String(w.name), "Wardrobe")
	assert_eq(w._color_buttons.size(), Palette.BLOBS.size())
	assert_eq(w._hat_buttons.size(), Wardrobe.all().size() + 1)
	w._pick_color(3)
	assert_eq(PlayerProfile.value(PlayerProfile.open(), "color", 0), 3)
	w.close()
	w.close()
	assert_signal_emit_count(w, "closed", 1)


func test_freundesliste_mit_beispielfreunden() -> void:
	var f := FriendsOverlay.new(null, Net.steam)
	add_child_autofree(f)
	assert_eq(String(f.name), "Friends")
	assert_eq(f._rows.get_child_count(), f._friends.size())
	var before := f._shown
	f._search.text = "gibt es nicht"
	f._redraw()
	assert_ne(f._shown, before)
	var friend: Dictionary = f._friends.filter(SteamFriends.can_invite)[0]
	f._invite(int(friend.id), null)
	assert_true(f._invited.has(int(friend.id)))
