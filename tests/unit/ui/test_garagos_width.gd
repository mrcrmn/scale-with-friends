extends GutTest
## Keine App darf breiter werden als der Laptop-Bildschirm, auch nicht mit Großhandel und allen Waren.

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")


func before_each() -> void:
	Fixture.start_game()


func after_each() -> void:
	Game.stop()


func test_alle_apps_passen_auf_den_bildschirm() -> void:
	Game.sim.sites.rent(&"hall")
	Game.sim.funding.seed_done = true
	Game.sim.funding.series_a_done = true
	Game.sim.market.released = true
	Game._snap_dirty = true
	var os := GaragOS.new()
	add_child_autofree(os)
	for a: Array in os.apps:
		os.open(a[0])
		await wait_process_frames(2)
		var row := os.get_child(1) as Control   # Kopfzeile, Dock und Inhalt
		assert_lte(row.get_combined_minimum_size().x, float(GaragOS.SIZE.x), "App %s" % a[0])
