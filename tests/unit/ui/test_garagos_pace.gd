extends GutTest
## Der Laptop baut seine Oberfläche nur neu, wenn jemand hinsieht.

var os: GaragOS


func before_each() -> void:
	os = GaragOS.new()
	add_child_autofree(os)
	os._sig = 7


func test_ruht_wenn_niemand_hinsieht() -> void:
	os.pace = INF
	os._dirty = true
	os._process(60.0)
	assert_true(os._dirty, "nichts aufgefrischt")
	os.pace = GaragOS.REFRESH_S
	os._process(0.01)
	assert_false(os._dirty, "holt es sofort nach")


func test_frischt_im_takt_auf() -> void:
	os._dirty = false
	os._since = 0.0
	os.pace = 4.0
	os._process(2.0)
	assert_eq(os._since, 2.0)
	os._process(2.5)
	assert_eq(os._since, 0.0)


func test_zeigt_vor_dem_ersten_aufbau_trotzdem_etwas() -> void:
	os._sig = 0
	os._dirty = true
	os.pace = INF
	os._process(0.1)
	assert_false(os._dirty)
