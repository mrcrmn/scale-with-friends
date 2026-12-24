class_name StackPlace
extends GamePlace
## „Full Stack“ neben dem Mesa Diner: Drehteller auf einem Podest, Gittermast mit Kran und Messlatte,
## Pult mit Hebel, Bratplatte mit Koch, Rekordtafel und Lichterketten. Der Knoten liegt in den
## Koordinaten des Platzes: Ursprung unter dem Teller, +Z zur Straße. Zeigt nur; entschieden wird in
## StackSync.

const FLOOR := 0.12                            ## Höhe des Podests
const PLATE := 0.92                            ## Oberseite des Tellers
const ROWS := 6
const FLAPS := 24
const CONSOLE := Vector3(1.32, FLOOR, 1.05)
const CONSOLE_YAW := 0.9
const BOARD := Vector3(-3.25, 0, -1.55)
const BOARD_YAW := 0.62
const GRILL := Vector3(3.05, 0, -1.75)
const GRILL_YAW := -0.7
const COOK := Vector3(3.62, 0, -2.42)
const TANK := Vector3(-3.0, 0, 1.75)
const SACKS := Vector3(-4.5, 0, -0.2)
const STOOLS: Array[Vector3] = [Vector3(-2.35, 0, 3.45), Vector3(-1.35, 0, 3.8), Vector3(2.25, 0, 3.5)]
const POLES: Array[Vector3] = [Vector3(-3.55, 0, 3.1), Vector3(3.3, 0, 3.1)]
const MARKS: Array[StringName] = [&"mvp", &"seed", &"series_a", &"series_b", &"unicorn", &"ipo"]
const STAINS := 7                              ## so viele frische Kleckse bleiben höchstens liegen

var tower: StackTowerView
var fans: Array[GameFan] = []
var lever: Node3D
var marks := {}                                ## Name → Höhe des Turms (m)
var _crown: Node3D
var _plate: Node3D
var _count: Label3D
var _pull := 0.0                               ## Hebel gerade gezogen
var _shake := 0.0
var _stains: Array[Decal] = []
var _t := 0.0


func _init(w: Node) -> void:
	super(w, StackTowerView.FILE)
	name = "Platz"
	transform = frame()


static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), TownPlan.STACK)


static func mark_name(id: StringName) -> String:
	return {&"mvp": Fmt.t("MVP"), &"seed": Fmt.t("SEED"), &"series_a": Fmt.t("SERIES A"), &"series_b": Fmt.t("SERIES B"), &"unicorn": Fmt.t("UNICORN"), &"ipo": Fmt.t("IPO")}[id]


## Höchste Marke, über der ein so hoher Turm steht; &"" = noch keine.
func mark_at(height: float) -> StringName:
	var out := &""
	for id in MARKS:
		if height >= float(marks[id]):
			out = id
	return out


func _ready() -> void:
	_build_podium()
	_build_kitchen()
	_build_board()
	_build_lights()
	_wear()


func _build_podium() -> void:
	var podium := put(&"Podium", Vector3.ZERO)
	_plate = podium.get_node("Plate")
	var body := StaticBody3D.new()
	body.collision_layer = SolidBuilder.LAYER
	body.collision_mask = 0
	for c: Array in [[2.56, FLOOR + 0.28, FLOOR - (FLOOR + 0.28) * 0.5], [0.42, 0.10, FLOOR + 0.05], [0.17, PLATE - FLOOR, (PLATE + FLOOR) * 0.5], [0.62, 0.05, PLATE - 0.03]]:
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = c[0]
		shape.height = c[1]
		col.shape = shape
		col.position.y = c[2]
		body.add_child(col)
	add_child(body)
	var mast := put(&"Mast", Vector3.ZERO)
	_crown = mast.get_node("Crown")
	marks = extras(mast).marks
	for id in MARKS:
		write(mast, id, mark_name(id), &"bold", Palette.INK, 24.0)
	solid([[Vector3(0, 0.25, -1.35), Vector3(1.05, 0.3, 0.62)], [Vector3(0, 4.2, -1.35), Vector3(0.34, 8.4, 0.34)]])
	tower = StackTowerView.new(self)
	tower.position.y = PLATE
	add_child(tower)
	tower.landed.connect(_on_landed)
	for side: String in ["name", "name_b"]:
		write(tower.crane, side, Fmt.t("CLOUD KITCHEN"), &"bold", UiKit.CREAM, 30.0)
	var console := put(&"Console", CONSOLE, CONSOLE_YAW)
	lever = console.get_node("Lever")
	write(console, "label", Fmt.t("DEPLOY"), &"title", UiKit.CREAM, 25.0)
	write(console, "sub", Fmt.t("to production"), &"bold", Palette.INK, 14.0)
	solid([[Vector3(0, 0.42, 0), Vector3(0.64, 0.84, 0.44)]], console.transform)


func _build_kitchen() -> void:
	var grill := put(&"Griddle", ground(GRILL), GRILL_YAW)
	solid([[Vector3(0, 0.45, 0), Vector3(1.36, 0.9, 0.72)]], grill.transform)
	var tank := put(&"SyrupTank", ground(TANK), 0.75)
	write(tank, "label", Fmt.t("SYRUP"), &"title", Palette.INK)
	write(tank, "sub", Fmt.t("single point of failure"), &"bold", Palette.INK, 16.0)
	solid([[Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.8)]], tank.transform)
	var sacks := put(&"Sacks", ground(SACKS), 1.25)
	solid([[Vector3(0, 0.28, 0), Vector3(1.0, 0.56, 0.8)]], sacks.transform)
	put(&"Crumbs", Vector3(-0.95, FLOOR + 0.001, -0.35), 0.6)
	put(&"Crumbs", ground(Vector3(2.9, 0, 0.35)) + Vector3.UP * 0.004, 2.2)
	for at in STOOLS:
		put(&"Stool", ground(at))
		solid([[Vector3(0, 0.3, 0), Vector3(0.36, 0.6, 0.36)]], Transform3D(Basis(), ground(at)))
	var watch := func() -> Variant: return tower.global_position + Vector3.UP * maxf(tower._lift, 0.3)
	var cook := GameFan.new(Color("e9c27e"), &"cap", false, &"stack_cook")
	cook.position = ground(COOK)
	cook.rotation.y = GRILL_YAW + PI
	cook.busy = 0.75
	_add_fan(cook, Callable())
	for f: Array in [[0, Color("c98a6a"), &"cap", &"stack_fan"], [2, Color("8fb8a8"), &"", &""]]:
		var fan := GameFan.new(f[1], f[2], true, f[3])
		fan.position = ground(STOOLS[f[0]]) + Vector3.UP * 0.63
		fan.rotation.y = atan2(STOOLS[f[0]].x, STOOLS[f[0]].z)
		_add_fan(fan, watch)


func _add_fan(fan: GameFan, watch: Callable) -> void:
	fan.watch = watch
	add_child(fan)
	fans.append(fan)


func _build_board() -> void:
	var board := put(&"Board", ground(BOARD), BOARD_YAW)
	write(board, "head", Fmt.t("FULL STACK"), &"title", UiKit.CREAM, 120.0)
	write(board, "top", Fmt.t("MESA DINER"), &"title", UiKit.CREAM, 90.0)
	write(board, "days", Fmt.t("DAYS WITHOUT A COLLAPSE"), &"bold", Palette.INK, 40.0)
	_count = write(board, "count", "0", &"title", Palette.INK, 40.0)
	for i in ROWS:
		add_line(board, "row%d" % i, FLAPS)
	glass(board.get_node("BoardBulbs"))
	solid([[Vector3(0, 1.3, 0.02), Vector3(2.0, 2.6, 0.14)]], board.transform)
	lamp(board.transform * Vector3(0, 2.9, 0.5), board.basis * Vector3.BACK)


## Ketten von den beiden Masten zum Gittermast und zueinander.
func _build_lights() -> void:
	var tops: Array[Vector3] = []
	for at in POLES:
		var pole := put(&"Pole", ground(at))
		solid([[Vector3(0, 1.8, 0), Vector3(0.14, 3.6, 0.14)]], pole.transform)
		tops.append(pole.position + Vector3.UP * 3.52)
	var mast := Vector3(0, 4.6, -1.35)
	var bulbs := MultiMesh.new()
	bulbs.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.115
	ball.radial_segments = 10
	ball.rings = 6
	ball.material = PorchLights.glass()
	bulbs.mesh = ball
	var spots: Array[Transform3D] = []
	var wire := ImmediateMesh.new()
	wire.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for line: Array in [[tops[0], mast], [tops[1], mast], [tops[0], tops[1]]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var sag := a.distance_to(b) * 0.09
		var before := a
		for k in range(1, 25):
			var t := k / 24.0
			var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			_strand(wire, before, p)
			before = p
			if k % 3 == 1:
				spots.append(Transform3D(Basis(), p + Vector3.DOWN * 0.07))
	wire.surface_end()
	bulbs.instance_count = spots.size()
	for i in spots.size():
		bulbs.set_instance_transform(i, spots[i])
	var chain := MeshInstance3D.new()
	chain.mesh = wire
	chain.material_override = Palette.mat(Palette.INK)
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain.visibility_range_end = 120.0
	add_child(chain)
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = bulbs
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights.visibility_range_end = 160.0
	add_child(lights)
	for at in [Vector3(-1.5, 3.3, 1.6), Vector3(1.6, 3.3, 1.6), Vector3(0, 4.3, -0.9), Vector3(3.0, 2.2, -1.3)]:
		lamp(at, Vector3.DOWN)


static func _strand(mesh: ImmediateMesh, a: Vector3, b: Vector3) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized() * 0.008
	var up := side.cross(along).normalized() * 0.008
	var ring: Array[Vector3] = [side, up, -side, -up]
	for i in 4:
		var c := ring[i]
		var d := ring[(i + 1) % 4]
		mesh.surface_set_normal((c + d).normalized())
		for v: Vector3 in [a + c, b + d, b + c, a + c, a + d, b + d]:
			mesh.surface_add_vertex(v)


## Kleckse, Mehl, Fußspuren im Mehl, Brandflecken, Aufkleber.
func _wear() -> void:
	var up := Vector3.UP
	var y := FLOOR + 0.004
	Wear.add_all(self, [
		[&"stack_batter", Vector3(-1.1, y, 1.15), up, Vector2(0.95, 0.95), 0.4, 0.95], [&"stack_syrup", Vector3(0.85, y, -0.85), up, Vector2(0.9, 0.9), 2.1, 0.95],
		[&"stack_batter", Vector3(-1.75, y, -0.7), up, Vector2(0.6, 0.6), 3.0, 0.9], [&"stack_crumbs", Vector3(0.55, y, 0.75), up, Vector2(0.7, 0.7), 1.2], [&"stack_crumbs", Vector3(-0.6, y, 0.7), up, Vector2(0.6, 0.6), 4.0],
		[&"stack_steps", Vector3(1.55, y, 1.62), up, Vector2(0.7, 0.9), 0.9, 0.9], [&"stack_steps", Vector3(-1.45, y, 0.2), up, Vector2(0.7, 0.9), 1.6, 0.8],
		[&"stack_drip", Vector3(0.0, 0.70, 0.18), Vector3.BACK, Vector2(0.22, 0.34), 0.0, 0.9],
		[&"stack_sticker_tower", CONSOLE + Basis(up, CONSOLE_YAW) * Vector3(-0.312, 0.52, 0.02), Basis(up, CONSOLE_YAW) * Vector3.LEFT, Vector2(0.24, 0.24), 0.12],
		[&"stack_sticker_flip", CONSOLE + Basis(up, CONSOLE_YAW) * Vector3(0.312, 0.47, -0.02), Basis(up, CONSOLE_YAW) * Vector3.RIGHT, Vector2(0.23, 0.23), -0.15],
		[&"tally", CONSOLE + Basis(up, CONSOLE_YAW) * Vector3(0.0, 0.60, -0.212), Basis(up, CONSOLE_YAW) * Vector3.FORWARD, Vector2(0.3, 0.2), 0.0, 0.9],
	])
	for e: Array in [[&"stack_flour", Vector3(-4.0, 0, 0.35), 1.5, 0.3, 0.95], [&"stack_flour", Vector3(2.7, 0, -0.75), 1.1, 2.0, 0.8], [&"stack_steps", Vector3(-3.45, 0, 1.0), 0.9, 2.5, 0.8], [&"stack_steps", Vector3(-3.0, 0, 0.55), 0.9, 2.2, 0.6],
			[&"stack_syrup", Vector3(-2.55, 0, 2.35), 1.1, 0.9, 1.0], [&"stack_burn", Vector3(3.0, 0, -1.0), 1.0, 0.5, 0.9], [&"stack_batter", Vector3(2.75, 0, 0.6), 0.8, 1.9, 0.9], [&"stack_batter", Vector3(-1.1, 0, 3.05), 0.7, 5.0, 0.8],
			[&"curl_coffee", Vector3(-0.2, 0, 3.5), 0.4, 0.4, 0.8], [&"oil", Vector3(3.4, 0, -1.4), 0.8, 0.0, 0.6], [&"curl_gum", Vector3(0.75, 0, 3.55), 0.11, 1.0, 1.0], [&"curl_gum", Vector3(-1.3, 0, 3.45), 0.10, 2.0, 1.0], [&"splat", Vector3(1.6, 0, 3.2), 0.6, 1.0, 0.6]]:
		Wear.add(self, e[0], ground(e[1]) + up * 0.004, up, Vector2(e[2], e[2]), e[3], e[4])


## Frischer Klecks, wo etwas hingefallen ist (Welt).
func stain(at: Vector3) -> void:
	var p := to_local(at)
	p.y = (FLOOR if Vector2(p.x, p.z).length() < 2.55 else ground(p).y) + 0.004
	var d := Wear.add(self, [&"stack_batter", &"stack_syrup", &"stack_crumbs"].pick_random(), p, Vector3.UP, Vector2.ONE * randf_range(0.45, 0.8), randf() * TAU, 0.9)
	if d == null:
		return
	_stains.append(d)
	if _stains.size() > STAINS:
		_stains.pop_front().queue_free()


# --- Bild für Bild --------------------------------------------------------------------------------

func show_game(game: StackMatch, delta: float) -> void:
	_t += delta
	tower.show_game(game, delta)
	_crown.rotation.y = _t * 0.35
	_pull = move_toward(_pull, 0.0, delta * 2.2)
	lever.rotation.x = 1.15 * smoothstep(0.0, 1.0, minf(_pull * 2.0, 1.0))
	_shake = maxf(_shake - delta, 0.0)
	var sway := game.tower.sway_at(game.tower.time)
	_plate.basis = Basis.from_euler(Vector3(sway.y, 0, -sway.x) * 0.6 + Vector3(sin(_t * 57.0), 0, cos(_t * 49.0)) * 0.05 * _shake)
	turn_flaps(delta)


func pull_lever() -> void:
	_pull = 1.0


func rattle() -> void:
	_shake = 0.7
	tower.bounce(3.0)
	Sfx.play("stack_creak", to_global(Vector3.UP * PLATE), 0.0)


func _on_landed(result: Dictionary) -> void:
	var game: StackMatch = world.stack.game
	var top := to_global(Vector3(0, PLATE + game.tower.height(), 0))
	match StringName(result.get("kind", &"")):
		&"perfect":
			tower.bounce(4.6)
			Sfx.play("stack_pat", top, -1.0, 1.0)
			Sfx.play("bell", top, -10.0, 1.0 + 0.09 * mini(game.combo, 8))
			_over_top(game, Fmt.t("PERFECT MERGE") if game.combo < 2 else Fmt.t("PERFECT x%d") % game.combo, UiKit.MINT)
			if result.get("healed", false):
				_over_top(game, Fmt.t("+1 heart"), UiKit.CORAL)
			cheer(1.0)
		&"ok":
			tower.bounce(4.0)
			Sfx.play("stack_pat", top, -1.0, 0.92)
		&"miss":
			Sfx.play("stack_pat", top, -5.0, 1.25)
			Sfx.play("boing", top, -10.0, 0.8)
			_over_top(game, Fmt.t("MERGE CONFLICT"), UiKit.CORAL)
		&"fall":
			Sfx.play("stack_pat", top, -1.0, 0.85)
	world.stack.on_landed(result)


func _over_top(game: StackMatch, text: String, color: Color) -> void:
	pop(Vector3(0, PLATE + game.tower.height() + 0.35, 0), text, color, true)


func cheer(seconds: float) -> void:
	for i in range(1, fans.size()):                # der Koch hat zu tun
		fans[i].cheer(seconds * randf_range(0.8, 1.3))


# --- Tafel ----------------------------------------------------------------------------------------

func show_days(days: int) -> void:
	_count.text = str(clampi(days, 0, 999))


static func rows(game: StackMatch, board: TownBoard, who: Callable) -> Array[String]:
	var out: Array[String] = []
	if game.playing() or game.over():
		if game.mode == StackMatch.VERSUS:
			out.append(Fmt.t("CODE FREEZE") if game.over() else wide(Fmt.t("LAST ONE STANDING"), str(game.tower.size()), FLAPS))
			for p in game.state.players:
				var mark := "+" if game.playing() and game.current() == p else " "
				var hearts := Fmt.t("WINS") if game.over() and game.state.winners.has(p) else str(game.hearts_of(p))
				out.append(wide(mark + String(who.call(p)).to_upper().left(16), hearts, FLAPS))
			return out
		out.append(Fmt.t("SPRINT REVIEW") if game.over() else Fmt.t("WORK IN PROGRESS"))
		out.append(wide(" " + Fmt.t("LAYERS"), str(game.best), FLAPS))
		out.append(wide(" " + Fmt.t("HEARTS"), Fmt.t("%d OF %d") % [game.hearts_of(0), StackMatch.HEARTS[StackMatch.COOP]], FLAPS))
		out.append(wide(" " + Fmt.t("PERFECT"), str(game.perfects), FLAPS))
		out.append(wide(" " + Fmt.t("TOWN RECORD"), str(board.top()), FLAPS))
		out.append(wide(" " + Fmt.t("TODAY"), str(int(board.today.get("score", 0))), FLAPS))
		return out
	out.append(Fmt.t("TALLEST TOWERS"))
	for i in ROWS - 1:
		out.append(wide("%d %s" % [i + 1, String(board.best[i].name).to_upper()], str(int(board.best[i].score)), FLAPS) if i < board.best.size() else "%d ------" % (i + 1))
	return out
