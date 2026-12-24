extends GutTest
## Startargumente: jede Option landet mit dem richtigen Typ in ihrer Variable.

const ArgsScript := preload("res://core/args.gd")


func _args(line: String) -> Node:
	var a: Node = autofree(ArgsScript.new())
	a.parse(line.split(" ", false))
	return a


func test_ohne_argumente_bleibt_alles_beim_standard() -> void:
	var a := _args("")
	assert_eq(a.port, 24565)
	assert_eq(a.seat, -1)
	assert_eq(a.footprint, -1)
	assert_eq(a.drunk, -1)
	assert_eq(a.datacenter, -1.0)
	assert_eq(a.window_pos, Vector2i(-1, -1))
	assert_false(a.wants_direct_start())


func test_schalter() -> void:
	var names := {"--host": "host", "--steam": "steam", "--no-steam": "no_steam", "--offline": "offline",
		"--smoke": "smoke", "--autotest": "autotest", "--tools": "tools", "--dummy": "dummy", "--flop": "flop",
		"--kit": "kit", "--starter": "starter", "--carcam": "car_cam", "--wardrobe": "wardrobe", "--friends": "friends",
		"--boardtest": "board_test", "--jump": "jump", "--bartest": "bar_test", "--sleeptest": "sleep_test", "--pooltest": "pool_test", "--reactortest": "reactor_test", "--archerytest": "archery_test",
		"--curlingtest": "curling_test", "--stacktest": "stack_test", "--boattest": "boat_test", "--pizzatest": "pizza_test", "--fishingtest": "fishing_test", "--taxitest": "taxi_test"}
	for k: String in names:
		assert_false(_args("").get(names[k]), k)
		assert_true(_args(k).get(names[k]), k)
	assert_eq(_args("--intro").intro, "on")
	assert_eq(_args("--no-intro").intro, "off")
	assert_eq(_args("--archery").archery, "play")
	assert_eq(_args("--archery bot --dummy").archery, "bot")
	assert_eq(_args("--curling").curling, "play")
	assert_eq(_args("--curling coop:aim --dummy").curling, "coop:aim")
	assert_eq(_args("--stack versus").stack, "versus")
	assert_eq(_args("--robotaxi").robotaxi, "cone")
	assert_eq(_args("--robotaxi captcha:open --dummy").robotaxi, "captcha:open")
	assert_eq(_args("--fishing").fishing, "pier")
	assert_eq(_args("--fishing boat:the_whale,out --dummy").fishing, "boat:the_whale,out")


func test_werte_mit_passendem_typ() -> void:
	var want := {"--join 1.2.3.4": ["join_ip", "1.2.3.4"], "--port 77": ["port", 77], "--name Mo": ["player_name", "Mo"],
		"--load a": ["load_name", "a"], "--save b": ["save_name", "b"], "--lobby 109775241": ["steam_lobby", 109775241],
		"--screenshot x.png": ["screenshot_path", "x.png"], "--shot-at 2.5": ["shot_at", 2.5], "--shots 4": ["shots", 4], "--time 21.5": ["start_hour", 21.5],
		"--turbine run": ["turbine", "run"], "--pad xbox": ["pad", "xbox"],
		"--seat 1": ["seat", 1], "--trunk open": ["trunk", "open"], "--open trunk,hood": ["open", "trunk,hood"],
		"--perf 30": ["perf", 30.0], "--perf-tour lamps:garage": ["perf_tour", "lamps:garage"], "--perf-shots /x": ["perf_shots", "/x"], "--quality fast": ["quality", "fast"], "--drive 0.5": ["drive", 0.5], "--bail 3": ["bail", 3.0],
		"--minigame gpu": ["minigame", &"gpu"], "--scroll 120": ["scroll", 120], "--event heat_wave": ["event", "heat_wave"], "--weather storm": ["weather", "storm"], "--wind 2.5": ["wind", 2.5],
		"--minigame-bot 0.9": ["minigame_bot", 0.9], "--hat crown": ["hat", "crown"],
		"--music drive": ["music", &"drive"], "--drunk 2": ["drunk", 2], "--finds rack,dig": ["finds", "rack,dig"],
		"--grid overload": ["grid", "overload"], "--datacenter 0.4": ["datacenter", 0.4],
		"--power-station running:0.8": ["power_station", "running:0.8"],
		"--ram bin": ["ram", &"bin"],
		"--talk cats:ee1": ["talk", "cats:ee1"], "--favor all": ["favor", &"all"], "--damage 0.7": ["damage", 0.7], "--sleep cot": ["sleep", "cot"],
		"--surplus 900": ["surplus", 900.0], "--town-stage 4": ["town_stage", 4], "--plea ribbon": ["plea", "ribbon"], "--renewables run": ["renewables", "run"],
		"--reactor-bot 0.7": ["reactor_bot", 0.7], "--reactor-crew 3": ["reactor_crew", 3]}
	for line: String in want:
		var got: Variant = _args(line).get(want[line][0])
		assert_eq(got, want[line][1], line)
		assert_eq(typeof(got), typeof(want[line][1]), line)


func test_grenzen_und_vektoren() -> void:
	assert_eq(_args("--explode 3").explode, 1.0)
	assert_eq(_args("--footprint 9").footprint, Footprint.STAGES)
	assert_eq(_args("--footprint -2").footprint, 0)
	assert_eq(_args("--spawn 1,2,3").spawn, Vector4(1, 2, 3, 0))
	assert_eq(_args("--spawn 1,2,3,90").spawn, Vector4(1, 2, 3, 90))
	assert_eq(_args("--spawn 1,2").spawn.x, INF)
	assert_eq(_args("--pos -4000,50").window_pos, Vector2i(-4000, 50))
	assert_eq(_args("--size 800").window_size, Vector2i(-1, -1))


func test_app_ist_bei_laptop_und_telefon_optional() -> void:
	assert_eq(_args("--laptop").laptop, "1")
	assert_eq(_args("--laptop bank").laptop, "bank")
	assert_eq(_args("--phone map").phone, "map")
	assert_eq(_args("--whiteboard").whiteboard, "draw")
	assert_eq(_args("--whiteboard full").whiteboard, "full")
	assert_eq([_args("--pitch").pitch, _args("--pitch draw").pitch], ["guess", "draw"])
	assert_eq(_args("--bar").bar, "door")
	assert_eq(_args("--bar darts --tools").bar, "darts")
	assert_eq(_args("--cable box").cable, "box")
	assert_eq(_args("--pool").pool, "table")
	assert_eq(_args("--pool play").pool, "play")
	assert_eq(_args("--reactor").reactor, "start")
	assert_eq(_args("--reactor sync").reactor, "sync")
	var a := _args("--phone --laptop --seat 0")
	assert_eq([a.phone, a.laptop, a.seat], ["home", "1", 0], "die nächste Option ist kein App-Name")


func test_reihenfolge_und_unbekanntes() -> void:
	var a := _args("--host --was --port 5 --seat")
	assert_true(a.host and a.wants_direct_start())
	assert_eq(a.port, 5)
	assert_eq(a.seat, 0, "fehlender Wert zählt als leer")
