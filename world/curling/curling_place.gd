class_name CurlingPlace
extends GamePlace
## „Rolling Release“: Curlingbahn des Vereins der Entlassenen hinter den Lagerhallen. Unterstand mit
## Bahn, Bürostühle, Vorhang zum Container, Tafel und alles, was herumsteht. Der Knoten liegt in den
## Koordinaten der Bahn (losgelassen wird bei 0, gerollt nach −Z). Zeigt nur; entschieden wird in CurlingSync.

const TOP := 0.10                              ## Höhe der Bahn
const FLAPS := 26
const ROWS := 4
const RACK := Vector3(-3.12, TOP, 0.75)
const CAKE := Vector3(2.98, TOP, 0.9)
const HOST_SPOT := Vector3(3.02, TOP, 2.28)      ## wer den Kuchen anschneidet
const LOUNGES := [[Vector3(3.08, TOP, -8.7), -PI * 0.5], [Vector3(-3.08, TOP, -8.7), PI * 0.5]]
const COOLER := Vector3(3.22, TOP, -6.1)
const BOARD := Vector3(0.0, 2.62, -15.74)
const BIN := Vector3(0.0, 0.0, -16.36)
const GIANT := Vector3(5.3, 0.0, 5.0)
const SIGN := Vector3(-4.2, 0.0, 11.4)
const PARK := Vector3(3.12, TOP, -3.45)           ## hier warten die Stühle, je Seite einer hinter dem anderen
const PARK_STEP := 0.72

var chairs: Array[CurlChair] = []              ## wie ChairSheet.chairs
var next: CurlChair                            ## steht an der Linie bereit
var rails: StaticBody3D
var fans: Array[GameFan] = []
var _strips: Array[Dictionary] = []            ## {"node", "speed"}
var _parked: Array[Array] = [[], []]
var _guide := ImmediateMesh.new()
var _roll: AudioStreamPlayer3D
var _brush: AudioStreamPlayer3D
var _bin: Node3D
var _bin_shake := 0.0
var _game_no := -1
var _sprint := -1
var _t := 0.0


func _init(w: Node) -> void:
	super(w, BroomArm.FILE)
	name = "Bahn"
	transform = frame()


static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), TownPlan.CURLING)


## Bahnkoordinaten (quer, nach vorn) → Koordinaten dieses Knotens.
static func local(p: Vector2, y := TOP) -> Vector3:
	return Vector3(p.x, y, -p.y)


func on_sheet(at: Vector3) -> Vector2:
	var p := to_local(at)
	return Vector2(p.x, -p.z)


func _ready() -> void:
	_build_shelter()
	_build_inside()
	_build_yard()
	_wear()
	var guide := MeshInstance3D.new()
	guide.mesh = _guide
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guide.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	guide.material_override = m
	add_child(guide)
	_roll = _loop("curl_roll")
	_brush = _loop("curl_sweep")


func _loop(sound: String) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = Sfx.loop(sound)
	a.bus = Sfx.BUS_WORLD
	a.unit_size = 5.0
	a.max_distance = 45.0
	a.volume_db = -60.0
	add_child(a)
	return a


# --- Aufbauen -------------------------------------------------------------------------------------

func _build_shelter() -> void:
	var sheet := put(&"Sheet", Vector3.ZERO)
	write(sheet, "review", Fmt.t("CODE REVIEW LINE"), &"title", Color(Palette.INK, 0.72))
	write(sheet, "start", Fmt.t("LET GO HERE"), &"title", Color(Palette.INK, 0.72))
	for i in 3:
		write(sheet, "ring%d" % (i + 1), [Fmt.t("SHIPPED 5"), Fmt.t("BETA 3"), Fmt.t("DEMO 1")][i], &"title", UiKit.CREAM if i != 1 else Palette.INK, 30.0)
	var house := put(&"Shelter", Vector3.ZERO)
	write(house, "name", Fmt.t("ROLLING RELEASE"), &"title", UiKit.CREAM, 200.0)
	write(house, "sub", Fmt.t("Office chair curling · Laid off together since Tuesday"), &"bold", UiKit.CREAM, 90.0)
	write(house, "exit", Fmt.t("EXIT INTERVIEWS THIS WAY"), &"bold", UiKit.BUTTER)
	write(house, "rule0", Fmt.t("SWEEP IN FRONT:\nTHE CHAIR ROLLS\nFARTHER AND\nSTRAIGHTER"), &"bold", Palette.INK)
	write(house, "rule1", Fmt.t("BUMPING IS NOT\nA CONFLICT.\nIT IS A\nREORG"), &"bold", Palette.INK)
	write(house, "rule2", Fmt.t("NO FEET ON\nCHAIRS THAT\nARE STILL\nEMPLOYED"), &"bold", Palette.INK)
	for part: String in ["Bulbs", "Tubes", "Fittings"]:
		glass(house.get_node(part), ["light", "home_bulb", "sig_white"] if part == "Tubes" else ["light", "home_bulb"])
	for at: Array in (extras(house).lamps as Dictionary).values():
		lamp(Vector3(at[0], at[1], at[2]), Vector3.DOWN)
	var lane: Dictionary = extras(sheet).lane
	var roof: Dictionary = extras(house).roof
	var back := float(lane.end) + 0.65
	var deck := [[Vector3(0, TOP - 0.15, -6.78), Vector3(7.4, 0.3, 19.14)]]
	var tilt := atan2(float(roof.ridge) - float(roof.eave), float(roof.half))
	for s: float in [-1.0, 1.0]:
		deck.append([Vector3(s * 3.5, 1.1, -10.0), Vector3(0.14, 2.0, 12.4)])       # Wände hinten
		for z: float in [2.35, -2.2]:
			deck.append([Vector3(s * 3.55, 1.6, z), Vector3(0.2, 3.0, 0.2)])
		deck.append([Vector3(s * 2.6, 1.5, -back - 0.1), Vector3(2.0, 3.0, 0.16)])   # neben der Klappe
	deck.append([Vector3(0, 2.7, -back - 0.1), Vector3(3.4, 1.5, 0.16)])
	solid(deck)
	for s: float in [-1.0, 1.0]:                       # zwei Dachflächen
		var half := float(roof.half) + 0.5
		var plane := solid([[Vector3.ZERO, Vector3(half / cos(tilt), 0.12, 19.4)]])
		plane.transform = Transform3D(Basis(Vector3.BACK, -s * tilt), Vector3(s * half * 0.5, (float(roof.eave) + float(roof.ridge)) * 0.5, -6.6))
	rails = solid([[Vector3(-1.58, TOP + 0.12, -7.0), Vector3(0.14, 0.24, 17.6)], [Vector3(1.58, TOP + 0.12, -7.0), Vector3(0.14, 0.24, 17.6)]])
	rails.name = "Banden"
	for i in 10:
		var strip := take(StringName("Strip%d" % i))
		var at: Array = extras(strip).at
		strip.position = Vector3(at[0], at[1], at[2])
		add_child(strip)
		_strips.append({"node": strip, "speed": 0.0})


func _build_inside() -> void:
	var rack := put(&"BroomRack", RACK, PI * 0.5)
	write(rack, "rack", Fmt.t("CLEAN EXIT"), &"title", UiKit.CREAM)
	write(rack, "sub", Fmt.t("Take a broom. Leave the grudge."), &"bold", UiKit.CREAM, 25.0)
	for i in 3:
		write(rack, "d%d" % i, [Fmt.t("KEYS"), Fmt.t("LANYARDS"), Fmt.t("FEELINGS")][i], &"bold", Palette.INK, 14.0)
	for spot: Array in (extras(rack).brooms as Dictionary).values():
		var broom := take(&"Broom")
		broom.transform = Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(spot[0], spot[1], spot[2]))
		rack.add_child(broom)
	solid([[Vector3(0.16, 0.9, 0), Vector3(1.95, 1.8, 0.56)]], rack.transform)
	var cake := put(&"Cake", CAKE, -PI * 0.5)
	write(cake, "banner", Fmt.t("SORRY TO SEE YOU GO"), &"title", Palette.INK)
	write(cake, "sub", Fmt.t("(all 140 of you)"), &"bold", Palette.INK, 25.0)
	solid([[Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 0.7)]], cake.transform)
	for i in LOUNGES.size():
		var sofa := put(&"Lounge", LOUNGES[i][0], LOUNGES[i][1])
		write(sofa, "seat", Fmt.t("BOARD\nSEAT"), &"bold", Palette.INK, 20.0)
		solid([[Vector3(0, 0.3, 0), Vector3(2.5, 0.6, 0.52)]], sofa.transform)
	put(&"Cooler", COOLER, -PI * 0.5)
	solid([[COOLER + Vector3(0, 0.7, 0), Vector3(0.45, 1.4, 0.45)]])
	var board := put(&"Board", BOARD)
	write(board, "head", Fmt.t("RELEASE NOTES"), &"title", UiKit.CREAM)
	for i in ROWS:
		add_line(board, "row%d" % i, FLAPS)
	glass(board)
	for team in 2:
		for k in CurlMatch.PER_SIDE + 1:
			var c := CurlChair.new(self, team, k == 0, 5 * k + team * 3 + 1)
			c.follow(_parking(team, k), 1.2 * k + team, 0.0)
			add_child(c)
			_parked[team].append(c)
	var watch := func() -> Variant:
		for c in chairs:
			if c.gone == &"" and c.has_meta("live"):
				return c.global_position + Vector3.UP * 0.4
		return to_global(Vector3(0, 0.5, 0)) if next else to_global(local(ChairSheet.HOUSE, 0.4))
	var host := GameFan.new(Color("e8a0c0"), &"party", false, &"curling_host")
	host.position = HOST_SPOT
	host.rotation.y = 0.9
	_add_fan(host, watch)
	for f: Array in [[0, -0.55, Color("9ccf7a"), &"cap", &"curling_fan"], [1, 0.5, Color("f0b46a"), &"beanie", &""], [1, -0.6, Color("88b7ea"), &"", &""]]:
		var fan := GameFan.new(f[2], f[3], true, f[4])
		var sofa: Array = LOUNGES[f[0]]
		fan.transform = Transform3D(Basis(Vector3.UP, sofa[1]), sofa[0]) * Transform3D(Basis(Vector3.UP, PI), Vector3(f[1], 0.36, 0.02))
		_add_fan(fan, watch)


func _add_fan(fan: GameFan, watch: Callable) -> void:
	fan.watch = watch
	add_child(fan)
	fans.append(fan)


func _parking(team: int, k: int) -> Vector3:
	return Vector3(PARK.x * (-1.0 if team == 0 else 1.0), TOP, PARK.z - (CurlMatch.PER_SIDE - k) * PARK_STEP)


func _build_yard() -> void:
	_bin = put(&"Dumpster", BIN)
	write(_bin, "name", Fmt.t("LEGACY SYSTEMS"), &"title", UiKit.CREAM, 90.0)
	write(_bin, "sub", Fmt.t("No refactoring after 6 pm"), &"bold", UiKit.CREAM)
	solid([[Vector3(0, 0.6, -0.85), Vector3(4.0, 1.2, 1.7)]], _bin.transform)
	var at := ground(GIANT)
	var giant := put(&"Giant", at, -2.55)
	solid([[Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.5)], [Vector3(0, 1.7, 0.35), Vector3(1.8, 1.7, 0.9)]], giant.transform)
	at = ground(SIGN)
	var sign_board := put(&"Sign", at, 0.35)
	for side: String in ["", "_b"]:
		write(sign_board, "name" + side, Fmt.t("CHAIR\nCURLING"), &"title", UiKit.CREAM, 90.0)
		write(sign_board, "sub" + side, Fmt.t("Now hiring:\nnobody"), &"bold", Palette.INK, 45.0)
	solid([[Vector3(0, 0.9, 0), Vector3(1.6, 1.8, 0.4)]], sign_board.transform)
	lamp(Vector3(0, 3.0, 3.9), Vector3.BACK)


## Spuren vieler Partien: Rollen, Schrammen, Kaffee, Klebeband, Aufkleber.
func _wear() -> void:
	var up := Vector3.UP
	var y := TOP + 0.004
	Wear.add_all(self, [
		[&"curl_skid", Vector3(0.12, y, -1.9), up, Vector2(0.75, 2.6), 0.04, 0.8], [&"curl_skid", Vector3(-0.35, y, -4.4), up, Vector2(0.75, 2.4), -0.06, 0.7],
		[&"curl_skid", Vector3(0.5, y, -7.4), up, Vector2(0.7, 2.5), 0.09, 0.65], [&"curl_skid", Vector3(-0.1, y, -9.9), up, Vector2(0.75, 2.2), 3.2, 0.6],
		[&"curl_spin", Vector3(0.62, y, -11.4), up, Vector2(0.9, 0.9), 0.4, 0.8], [&"curl_spin", Vector3(-0.75, y, -13.7), up, Vector2(0.85, 0.85), 2.0, 0.7],
		[&"curl_spin", Vector3(-0.9, y, -5.7), up, Vector2(0.8, 0.8), 4.0, 0.55],
		[&"curl_swept", Vector3(-0.2, y, -8.6), up, Vector2(1.5, 1.7), 0.05, 0.5], [&"curl_swept", Vector3(0.25, y, -5.1), up, Vector2(1.4, 1.6), -0.08, 0.4],
		[&"curl_swept", Vector3(0.0, y, -11.0), up, Vector2(1.5, 1.4), 0.0, 0.4],
		[&"curl_tape", Vector3(0.0, y, 0.95), up, Vector2(0.42, 0.42), 0.1], [&"curl_tape", Vector3(-0.95, y, 0.05), up, Vector2(0.26, 0.26), 0.5], [&"curl_tape", Vector3(0.95, y, 0.05), up, Vector2(0.26, 0.26), 1.1],
		[&"curl_tape", Vector3(-2.35, y, -7.4), up, Vector2(0.40, 0.40), 0.3], [&"curl_tape", Vector3(2.35, y, -7.4), up, Vector2(0.40, 0.40), 0.9],
		[&"curl_steps", Vector3(-0.5, y, 2.0), up, Vector2(0.8, 1.5), 0.1, 0.9], [&"curl_steps", Vector3(-2.3, y, -1.2), up, Vector2(0.8, 1.6), 0.05, 0.8], [&"curl_steps", Vector3(2.2, y, -4.4), up, Vector2(0.8, 1.6), -0.05, 0.8],
		[&"curl_steps", Vector3(-2.35, y, -5.4), up, Vector2(0.8, 1.6), -0.1, 0.7],
		[&"curl_coffee", Vector3(2.35, y, 0.25), up, Vector2(0.5, 0.5), 0.6], [&"curl_coffee", Vector3(2.55, y, -7.9), up, Vector2(0.42, 0.42), 2.4, 0.9], [&"curl_coffee", Vector3(-2.5, y, 2.05), up, Vector2(0.45, 0.45), 1.2, 0.8],
		[&"curl_gum", Vector3(-1.9, y, -3.1), up, Vector2(0.13, 0.13), 0.7], [&"curl_gum", Vector3(1.95, y, 1.9), up, Vector2(0.11, 0.11), 2.7], [&"curl_gum", Vector3(2.1, y, -11.8), up, Vector2(0.12, 0.12), 4.0],
		[&"splat", Vector3(2.4, y, 1.65), up, Vector2(0.5, 0.5), 1.0, 0.5],
	])
	var inner := 1.505
	for s: float in [-1.0, 1.0]:                       # Banden innen: hier schrammen die Stühle entlang
		for e: Array in [[-9.4, 1.6, 0.95], [-11.9, 1.4, 0.8], [-6.2, 1.2, 0.7], [-13.6, 1.0, 0.9]]:
			Wear.add(self, &"curl_scrape", Vector3(s * inner, TOP + 0.12, e[0] + s * 0.5), Vector3(-s, 0, 0), Vector2(e[1], 0.22), 0.0, e[2])
		Wear.add(self, &"drips", Vector3(s * 3.42, 1.3, -5.0 - s), Vector3(-s, 0, 0), Vector2(0.8, 0.9), 0.0, 0.5)
		Wear.add(self, &"curl_sticker_broom", Vector3(s * 3.42, 1.15, -7.55 - s * 0.6), Vector3(-s, 0, 0), Vector2(0.26, 0.26), 0.15 * s)
	Wear.add_all(self, [
		[&"curl_sticker_chair", Vector3(-2.1, 1.35, -15.86), Vector3.BACK, Vector2(0.42, 0.42), -0.1], [&"curl_sticker_exit", Vector3(2.15, 1.45, -15.86), Vector3.BACK, Vector2(0.40, 0.40), 0.08],
		[&"tally", Vector3(2.5, 0.95, -15.86), Vector3.BACK, Vector2(0.5, 0.4), 0.0, 0.9], [&"curl_scrape", Vector3(-2.2, 0.5, -15.86), Vector3.BACK, Vector2(1.3, 0.6), 0.0, 0.7],
		[&"curl_sticker_broom", Vector3(-1.2, 0.95, -18.07), Vector3.FORWARD, Vector2(0.34, 0.34), 0.2], [&"curl_sticker_chair", Vector3(1.45, 0.85, -18.07), Vector3.FORWARD, Vector2(0.30, 0.30), -0.2],
		[&"tyre", ground(Vector3(0.7, 0, 5.4)) + up * 0.01, up, Vector2(1.6, 2.6), 0.2, 0.7], [&"oil", ground(Vector3(-1.1, 0, 4.7)) + up * 0.01, up, Vector2(1.0, 1.0), 0.0, 0.6],
		[&"curl_skid", ground(Vector3(0.2, 0, 3.9)) + up * 0.01, up, Vector2(0.9, 2.0), 0.4, 0.6],
	])


# --- Bild für Bild --------------------------------------------------------------------------------

## Stühle, Vorhang, Tafel an den Stand der Partie anpassen. aim: [x, Winkel, Ladung] oder [].
func show_game(game: CurlMatch, aim: Array, brushing: int, delta: float) -> void:
	_t += delta
	if game.game_no != _game_no or game.sprint != _sprint or game.sheet.chairs.size() < chairs.size():
		_game_no = game.game_no
		_sprint = game.sprint
		clear_chairs()
	var fresh := chairs.is_empty()
	while chairs.size() < game.sheet.chairs.size():
		var i := chairs.size()
		var c := game.sheet.chairs[i]
		var one := next
		next = null
		if one == null or one.side != c.side or one.heavy != (c.mass > 1.01):
			if one:
				_remove(one)
			one = _new_chair(c.side, c.mass > 1.01, _seed(game, i))
			one.follow(local(c.p), c.turn, 0.0)
		chairs.append(one)
		if fresh and not c.on():
			one.gone = c.out
			one.visible = false
	for i in chairs.size():
		_move(chairs[i], game.sheet.chairs[i], delta)
		if i == game.sheet.live and game.rolling:
			chairs[i].set_meta("live", true)
		elif chairs[i].has_meta("live"):
			chairs[i].remove_meta("live")
	_show_next(game, aim, delta)
	_show_parked(game)
	_sway_strips(delta)
	_draw_guide(game, aim)
	_play_loops(game, brushing)
	turn_flaps(delta)
	if _bin_shake > 0.0:
		_bin_shake = maxf(_bin_shake - delta, 0.0)
		_bin.position = BIN + Vector3(sin(_t * 70.0) * 0.012, absf(sin(_t * 41.0)) * 0.02, 0) * _bin_shake * 2.0


static func _seed(game: CurlMatch, index: int) -> int:
	return hash(Vector3i(game.salt, game.sprint, index)) & 0xffff


func _new_chair(side: int, heavy: bool, seeded: int) -> CurlChair:
	var c := CurlChair.new(self, side, heavy, seeded)
	add_child(c)
	_walk_through(c, true)
	return c


func _walk_through(c: CurlChair, on: bool) -> void:
	var player: GameSeat = world.curling.player
	if player:
		if on:
			player.let_through(c)
		else:
			player.forget_body(c)


func _remove(c: CurlChair) -> void:
	_walk_through(c, false)
	c.queue_free()


func clear_chairs() -> void:
	for c in chairs:
		_remove(c)
	chairs.clear()
	if next:
		_remove(next)
		next = null


func _move(view: CurlChair, c: ChairSheet.Chair, delta: float) -> void:
	if not view.visible:
		return
	if c.out == ChairSheet.PAST:
		view.gone = c.out
		view.visible = not view.tumble(delta)
	elif c.out == ChairSheet.SHORT:
		if view.gone == &"":
			Sfx.play("pop", view.global_position, -8.0, 0.8)
		view.gone = c.out
		view.visible = not view.puff(delta)
	else:
		view.follow(local(c.p), c.turn, delta)
	if not view.visible:
		view.collision_layer = 0


func _show_next(game: CurlMatch, aim: Array, delta: float) -> void:
	var wanted := game.playing() and not game.rolling and game.pause <= 0.0
	if not wanted:
		if next:
			_remove(next)
			next = null
		return
	var side := game.side_of(game.current())
	if next == null:
		next = _new_chair(side, game.heavy_next(), _seed(game, game.sheet.chairs.size()))
		next.follow(local(Vector2.ZERO), 0.0, 0.0)
		next.lean.kick(Vector3(0.8, 0, 0))
		Sfx.play("curl_bump", next.global_position, -14.0, 1.3)
	var x: float = aim[0] if aim.size() > 2 else 0.0
	var back: float = 0.22 * float(aim[2]) if aim.size() > 2 else 0.0      # ausholen
	var turn: float = aim[1] if aim.size() > 2 else 0.0
	next.follow(local(Vector2(lerpf(next.position.x, x, 1.0 - exp(-delta * 14.0)), -back)), turn, delta)


## Vorrat an der Wand: je Seite, was in diesem Sprint noch kommt.
func _show_parked(game: CurlMatch) -> void:
	for team in 2:
		var left := CurlMatch.PER_SIDE + 1
		if game.playing():
			left = game.chairs_left(team) if game.mode == CurlMatch.VERSUS else clampi(game.chairs_left(0) - team * 4, 0, 4)
			if not game.rolling and game.pause <= 0.0 and game.side_of(game.current()) == team:
				left -= 1
		for k in CurlMatch.PER_SIDE + 1:
			var c: CurlChair = _parked[team][k]
			var on := k < left
			if c.visible != on:
				c.visible = on
				c.collision_layer = SolidBuilder.LAYER if on else 0


## Klebender Pfeil auf der Bahn: wohin der Stuhl gerade geschoben würde.
func _draw_guide(game: CurlMatch, aim: Array) -> void:
	_guide.clear_surfaces()
	if next == null or aim.size() < 3:
		return
	var from := Vector2(aim[0], 0.0)
	var dir := Vector2(sin(aim[1]), cos(aim[1]))
	var out := Vector2(dir.y, -dir.x)
	_guide.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := UiKit.CORAL if game.side_of(game.current()) == 0 else UiKit.SKY
	for k in 7:
		var d := 0.62 + k * 0.62 + fmod(_t * 0.5, 0.62) * 0.35
		var at := from + dir * d
		var fade := Color(tint, 0.85 * (1.0 - k / 7.5))
		var wing := 0.15
		for s: float in [-1.0, 1.0]:
			var a := local(at + dir * 0.17, TOP + 0.012)
			var b := local(at + out * wing * s, TOP + 0.012)
			var c := local(at + out * wing * s - dir * 0.09, TOP + 0.012)
			var e := local(at + dir * 0.08, TOP + 0.012)
			for v: Vector3 in [a, b, c, a, c, e]:
				_guide.surface_set_color(fade)
				_guide.surface_add_vertex(v)
	_guide.surface_end()


## Vorhang aus Streifen: weicht aus, wo ein Stuhl hindurchrollt, sonst weht er leicht.
func _sway_strips(delta: float) -> void:
	for i in _strips.size():
		var s := _strips[i]
		var node: Node3D = s.node
		var want := 0.02 * sin(_t * 1.1 + i * 0.7)
		for c in chairs:
			if c.visible and absf(c.position.x - node.position.x) < 0.42:
				var deep := node.position.z + 0.30 - c.position.z
				if deep > 0.0 and deep < 1.4:
					want = -clampf(deep * 1.5, 0.0, 1.15)
		s.speed = float(s.speed) + ((want - node.rotation.x) * 60.0 - float(s.speed) * 5.0) * delta
		node.rotation.x = clampf(node.rotation.x + float(s.speed) * delta, -1.3, 0.6)


func _play_loops(game: CurlMatch, brushing: int) -> void:
	var c := game.sheet.live_chair() if game.rolling else null
	var pace := clampf(c.v.length() / 4.0, 0.0, 1.0) if c and c.on() else 0.0
	_loudness(_roll, pace, local(c.p) if c else Vector3.ZERO, -6.0)
	_roll.pitch_scale = 0.65 + 0.6 * pace
	_loudness(_brush, 1.0 if brushing > 0 and pace > 0.0 else 0.0, local(c.p) if c else Vector3.ZERO, -9.0 if brushing > 1 else -11.0)


static func _loudness(a: AudioStreamPlayer3D, level: float, at: Vector3, loud: float) -> void:
	if a.stream == null:
		return
	a.position = at
	a.volume_db = lerpf(a.volume_db, linear_to_db(maxf(level, 0.001)) + loud if level > 0.0 else -60.0, 0.2)
	if level > 0.0 and not a.playing:
		a.play()
	elif level <= 0.0 and a.playing and a.volume_db < -50.0:
		a.stop()


## Zusammenstöße seit dem letzten Mal hör- und sichtbar machen.
func hear(hits: Array[Dictionary]) -> void:
	for h in hits:
		var at := to_global(local(h.at, 0.5))
		var speed: float = h.speed
		var loud := linear_to_db(clampf(speed / 2.5, 0.08, 1.0))
		match h.kind:
			&"chair":
				Sfx.play("curl_bump", at, loud - 1.0, 1.0)
				for c in chairs:
					var way := Vector2(c.position.x, -c.position.z) - (h.at as Vector2)
					if way.length() < 0.5 and way.length() > 0.01:
						c.bump(way.normalized(), speed)
				if speed > 1.0:
					cheer(1.2)
			&"rail":
				Sfx.play("curl_bump", at, loud - 7.0, 0.8)
				Sfx.play("squeak", at, loud - 14.0, 1.2)
			&"past":
				Sfx.play("curl_past", to_global(BIN + Vector3.UP), -2.0)
				_bin_shake = 0.9
	hits.clear()


func cheer(seconds: float) -> void:
	for f in fans:
		f.cheer(seconds * randf_range(0.8, 1.3))


# --- Tafel ----------------------------------------------------------------------------------------

static func rows(game: CurlMatch, board: TownBoard, who: Callable) -> Array[String]:
	var out: Array[String] = []
	var names := func(side: int) -> String: return " & ".join(game.side_players(side).map(func(p: int) -> String: return String(who.call(p)).to_upper()))
	if game.playing() or game.over():
		if game.mode == CurlMatch.VERSUS:
			out.append(Fmt.t("FINAL SCORE") if game.over() else wide(Fmt.t("SPRINT %d OF %d") % [game.sprint, CurlMatch.SPRINTS], "%d:%d" % [game.chairs_left(0), game.chairs_left(1)], FLAPS))
			for side in 2:
				var mark := "+" if game.playing() and game.side_of(game.current()) == side else " "
				out.append(wide(mark + (names.call(side) as String).left(20), str(game.score(side)), FLAPS))
			out.append(_news(game, who))
		else:
			out.append(Fmt.t("RELEASE SHIPPED") if game.over() and game.score(0) >= CurlMatch.GOAL else (Fmt.t("RELEASE POSTPONED") if game.over() else wide(Fmt.t("CO-OP RELEASE"), Fmt.t("%d CHAIRS") % game.chairs_left(0), FLAPS)))
			out.append(wide(" " + Fmt.t("POINTS"), Fmt.t("%d OF %d") % [game.score(0), CurlMatch.GOAL], FLAPS))
			out.append(wide(" " + Fmt.t("LEGACY RETIRED"), Fmt.t("%d OF %d") % [game.sheet.retired(), CurlMatch.LEGACY_SPOTS.size()], FLAPS))
			out.append(wide(" " + Fmt.t("TOWN RECORD"), str(board.top()), FLAPS))
		return out
	out.append(Fmt.t("BEST CO-OP RELEASES"))
	for i in ROWS - 1:
		out.append(wide("%d %s" % [i + 1, String(board.best[i].name).to_upper()], str(int(board.best[i].score)), FLAPS) if i < board.best.size() else "%d ------" % (i + 1))
	return out


static func _news(game: CurlMatch, who: Callable) -> String:
	var v := game.verdict
	if v.is_empty():
		return ""
	var by := String(who.call(int(v.by))).to_upper()
	match v.kind:
		&"in":
			return (" %s +%d" % [by, int(v.points)]) if int(v.points) > 0 else " " + Fmt.t("%s: IN BACKLOG") % by
		&"short":
			return " " + Fmt.t("%s: STUCK IN REVIEW") % by
		&"past":
			return " " + Fmt.t("%s: DEPRECATED") % by
		&"time":
			return " " + Fmt.t("%s: IN A MEETING") % by
		&"left":
			return " " + Fmt.t("%s RAGE QUIT") % by
	return ""
