class_name Bar
extends Node3D
## Bar „The Stand-up“ an der Birch Road: Tresen, Dart, Platz für Billardtisch und Whiteboard. Früher saß
## hier ein Startup; geblieben sind die Möbel, die Racks und die Schulden.
## Nur Raum, Kollision und Aussehen. Ursprung am Boden in der Mitte der Vorderkante, Eingang nach −Z;
## wer hereinkommt, hat links +X. Modell und Plätze der Schriften: tools/blender/bar_house.py, bar_room.py.

const MODELS := "bar.glb"
const HALF := 7.0                           ## halbe Breite außen
const DEPTH := 11.0
const WALL := 0.2
const IN := HALF - WALL                     ## halbe Breite innen
const INNER_H := 3.2
const FLOOR_Y := 0.02                       ## Dielen und Terrasse
const SPLIT := -2.4                         ## rechts davon steht der niedrigere Anbau
const DOOR := Vector3(1.3, 3.2, 2.5)        ## lichte Öffnung: x von, x bis, Höhe
const DECK := Vector3(-2.6, 7.0, 2.4)       ## Terrasse: x von, x bis, Tiefe vor dem Haus

## Platz des Billardtischs: Mitte am Boden, lange Seite entlang X. 5,0 × 4,0 m bleiben darum frei.
const POOL := Transform3D(Basis(), Vector3(-4.2, FLOOR_Y, 8.6))
const POOL_ROOM := Vector2(5.0, 4.0)
## Whiteboard an der Wand +X (wie Garage.BOARD: Mitte der Malfläche, +Z zeigt in den Raum)
const BOARD := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(HALF - WALL - Whiteboard.BACK, 1.55, 3.0))
## Dartscheibe: Mitte der Vorderseite an der Wand −X, +Z zeigt zum Werfer (siehe DartLane)
const DARTS := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-6.685, 1.46, 3.2))
## Kreidetafel neben der Scheibe: Mitte der Fläche, ebenso gedreht, und ihre Größe
const SLATE := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-6.748, 1.62, 4.68))
const SLATE_SIZE := Vector2(1.12, 1.30)

## Tresen für BarCounter: die Theke und der Platz des Barkeepers dahinter
const COUNTER := AABB(Vector3(0.4, 0.0, 8.2), Vector3(6.4, 1.06, 0.65))
const KEEPER_ROOM := AABB(Vector3(1.1, 0.4, 8.95), Vector3(5.6, 1.75, 1.15))
const STOOLS: Array[float] = [1.35, 2.35, 3.35, 4.35, 5.35]
const STOOL_Z := 7.74
const POST := Vector2(SPLIT, 5.55)
const TABLE := Vector2(-0.8, 3.1)
const STOVE := Vector2(6.15, 6.6)
const CHAIR := Vector3(5.72, 5.3, 1.22)     ## x, z und Drehung

const NEAR := 22.0                          ## bis hier ist der Barkeeper zu sehen (m)
const READ := 16.0                          ## bis hier Schriften innen
const SIGHT := 80.0                         ## bis hier sind Einrichtung und Lampen durch die Fenster zu sehen
const POLL := 0.25
const KEEPER_X := Vector2(1.9, 5.7)         ## Gang hinter dem Tresen
const KEEPER_Y := 0.36
const KEEPER_Z := 9.5
const KEEPER_STAY := 11.0
const KEEPER_SECONDS := 50.0                ## echte Sekunden je Spielstunde (20 min je Tag)
const KEEPER_COLOR := Color("e08f5c")       ## derselbe wie auf den Bildern „Mitarbeiter des Monats“

var _inside: Node3D                         ## Einrichtung, aus der Ferne unsichtbar
var _glow: MeshInstance3D                   ## leuchtende Fenster und Tür, wenn die Einrichtung ausgeblendet ist
var _fire: OmniLight3D
var _keeper: Node3D
var _keeper_visual: BlobVisual
var _time := 0.0
var _poll := 0.0
var _near := true
var _seen := true


func _init() -> void:
	name = "Bar"
	# Shell und Room behalten ihre Materialien: Holz, Putz und Stein haben eine Struktur
	add_child(ModelShelf.take(MODELS, &"Shell"))
	_baked(&"Outside", self, PorchLights.glass())
	_shadeless(_baked(&"Glass", self))
	_glow = _shadeless(_baked(&"Glow", self))
	_glow.visible = false
	var bulbs := ModelShelf.take(MODELS, &"Bulbs")
	add_child(_shadeless(bulbs))
	_inside = Node3D.new()
	_inside.name = "Innen"
	add_child(_inside)
	_inside.add_child(ModelShelf.take(MODELS, &"Room"))
	_baked(&"Inside", _inside)
	_shadeless(_baked(&"Lamps", _inside))
	_build_texts()
	_build_lights()
	_build_keeper()
	_build_wear()
	_build_collision()


## Einrichtung, die mit der Bar ein- und ausgeblendet wird (Dartscheibe, Billardtisch).
func inside() -> Node3D:
	return _inside


## lamp_glass: Glas der Außenlampen. Es bleibt eine eigene Fläche und leuchtet nur nachts (PorchLights).
func _baked(model: StringName, to: Node3D, lamp_glass: Material = null) -> MeshInstance3D:
	var mi := ModelShelf.take(MODELS, model)
	if lamp_glass:
		for s in mi.mesh.get_surface_count():
			if mi.get_active_material(s) == ModelLib.material("light"):
				mi.set_surface_override_material(s, lamp_glass)
	BakedMesh.bake(mi)
	to.add_child(mi)
	return mi


static func _shadeless(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- Schilder -------------------------------------------------------------------------------------

## id → Text, Schriftart (UiKit), Farbe
func _texts() -> Dictionary:
	var dark := Color("2b2231")
	var chalk := Color("ece6d6")
	var gold := Color("ffcf6b")
	var red := Color("8c2a24")
	return {
		"tagline": [tr("BEER · DARTS · NO AGENDA"), &"title", red],
		"board": [tr("TODAY'S\nSTAND-UP\n5 PM to\n???\nPlease sit"), &"title", chalk],
		"old_firm": [tr("SYNERGLY INC.\nWe are pivoting. Please use the other door."), &"title", Color("7d7260")],
		"parking": [tr("15 MIN PARKING\nlike every meeting\nthat took two hours"), &"title", red],
		"till": [tr("TAB: ALL OF THEM\nPAID: SOON"), &"mono", Color("8dffb8")],
		"tips": [tr("SEED\nROUND"), &"title", dark],
		"menu": [_menu(), &"body", chalk],
		"server": [tr("DO NOT\nUNPLUG\nit's prod"), &"title", dark],
		"rules": [tr("HOUSE RULES\n\n1  301, straight out\n2  Bust is bust\n3  Darts through a\ncolleague still count\n4  Loser buys, winner\ntalks about it"), &"title", dark],
		"pivots": [tr("THEY PIVOTED"), &"title", gold],
		"neon_sit": [tr("PLEASE SIT DOWN"), &"title", Color("ff8a66")],
		"neon_pool": [tr("CAR POOL"), &"title", Color("7fe0c8")],
		"restroom": [tr("RETRO ROOM\nwhat went well?"), &"title", dark],
		"employee": [tr("EMPLOYEE\nOF THE MONTH"), &"title", gold],
	}


## Karte über dem Tresen: was BarTab ausschenkt, mit den echten Preisen.
static func _menu() -> String:
	var drinks: Array[String] = []
	for id in BarTab.MENU:
		var d := BarTab.drink(id)
		drinks.append("%s %s" % [TranslationServer.translate(d.display_name).to_upper(), Fmt.money(d.price)])
	return "%s\n%s" % ["   ".join(drinks), TranslationServer.translate("Soft landing: sold out    Equity: not accepted")]


func _build_texts() -> void:
	var texts := _texts()
	for part: Array in [[get_node("Outside"), 45.0], [_inside.get_node("Inside"), READ]]:
		var places: Dictionary = (part[0].get_meta("extras", {}) as Dictionary).get("texts", {})
		for id: String in places:
			var at: Array = places[id]
			var text: Array = texts[id]
			var l := Shapes.label(text[0], 64, text[2])
			l.name = "Text_%s" % id
			l.font = UiKit.font(text[1])
			l.outline_size = 0
			l.double_sided = false
			# Leuchtschrift und Bildschirm strahlen, alles Gedruckte und Geschriebene nimmt das Licht an
			l.shaded = not (id.begins_with("neon") or id == "till")
			l.position = Vector3(at[0], at[1], at[2])
			l.rotation = Vector3(at[4], at[3], 0)
			l.visibility_range_end = part[1]
			SlotMachineVisual.fit(l, at[5], at[6])
			(part[0] as Node3D).add_child(l)


# --- Licht ----------------------------------------------------------------------------------------

func _build_lights() -> void:
	RoomLight.add(_inside, Vector3((HALF - WALL) * 2.0, INNER_H, DEPTH - WALL * 2.0) + Vector3.ONE * 0.1, Vector3(0, INNER_H * 0.5, DEPTH * 0.5), 0.42)
	var warm := Color("ffd09a")
	_lamp(_inside, Vector3(-0.8, 2.30, 3.1), 2.1, 9.0, warm, true)         # Schirm über dem Fasstisch
	_lamp(_inside, Vector3(3.5, 2.25, 8.0), 2.0, 5.0, warm, false)         # Pendel über dem Tresen
	_lamp(_inside, Vector3(3.9, 1.9, 10.1), 0.9, 2.6, Color("ffb266"), false)   # hinter den Flaschen
	_lamp(_inside, Vector3(-4.1, 2.30, 5.45), 1.5, 5.0, warm, false)       # zwischen Dart und Billard
	_lamp(_inside, Vector3(4.9, 2.30, 3.3), 1.4, 4.0, warm, false)         # vor dem Whiteboard
	_lamp(_inside, Vector3(-5.75, 2.45, 3.2), 1.5, 2.6, Color("ffe2b8"), false) # Spot auf die Scheibe
	_fire = _lamp(_inside, Vector3(5.62, 0.55, 6.6), 1.1, 2.6, Color("ff8a3c"), false)


func _lamp(to: Node3D, at: Vector3, energy: float, reach: float, color: Color, shadow: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 0.9
	l.shadow_enabled = shadow
	# Aus der Ferne aus: Dann leuchten die Öffnungen (_glow). Der Schatten bleibt so lange wie das Licht,
	# sonst fiele es durch die Wände.
	l.distance_fade_enabled = true
	l.distance_fade_begin = SIGHT - 10.0
	l.distance_fade_length = 10.0
	l.distance_fade_shadow = SIGHT
	to.add_child(l)
	return l


# --- Spuren ---------------------------------------------------------------------------------------

## Was die Gäste hinterlassen haben: Flecken, Schrammen, Strichlisten.
func _build_wear() -> void:
	var up := Vector3.UP
	Wear.add_all(_inside, [
		[&"scuff", Vector3(2.2, FLOOR_Y, 1.1), up, Vector2(1.5, 1.2), 0.3, 0.5],
		[&"scuff", Vector3(3.1, FLOOR_Y, 7.0), up, Vector2(2.2, 0.9), 0.1, 0.55],
		[&"splat", Vector3(1.9, FLOOR_Y, 7.15), up, Vector2(0.55, 0.5), 1.1, 0.4],
		[&"splat", Vector3(-1.5, FLOOR_Y, 4.2), up, Vector2(0.45, 0.4), 2.3, 0.35],
		[&"scuff", Vector3(-3.7, FLOOR_Y, 3.2), up, Vector2(1.1, 1.2), 0.0, 0.6],
		[&"tally", Vector3(-IN, 1.98, 5.95), Vector3.RIGHT, Vector2(0.50, 0.34), 0.05, 0.8],
		[&"drips", Vector3(-IN, 1.95, 9.3), Vector3.RIGHT, Vector2(0.7, 0.8), 0.0, 0.35],
		[&"crack", Vector3(IN, 2.45, 1.4), Vector3.LEFT, Vector2(0.9, 0.7), 0.2, 0.5],
		[&"sticker_rocket", Vector3(-0.42, 1.92, DEPTH - WALL - 0.045), Vector3.FORWARD, Vector2(0.16, 0.16), 0.2, 1.0],
		[&"sticker_chip", Vector3(-0.80, 0.72, DEPTH - WALL - 0.045), Vector3.FORWARD, Vector2(0.13, 0.13), -0.3, 1.0],
	])
	Wear.add_all(self, [
		[&"scuff", Vector3(2.2, FLOOR_Y, -1.0), up, Vector2(1.7, 1.6), 0.0, 0.5],
		[&"splat", Vector3(5.0, FLOOR_Y, -0.75), up, Vector2(0.5, 0.45), 0.7, 0.4],
		[&"drips", Vector3(-HALF - 0.03, 2.6, 7.8), Vector3.LEFT, Vector2(1.6, 1.4), 0.0, 0.5],
		[&"moss", Vector3(-6.0, 0.35, -0.06), Vector3.FORWARD, Vector2(1.4, 0.5), 0.0, 0.6],
	])

# --- Barkeeper ------------------------------------------------------------------------------------

## Blob mit Schiebermütze und Lederschürze hinter dem Tresen; bewegt sich wie die Spieler (BlobVisual).
func _build_keeper() -> void:
	_keeper = Node3D.new()
	_keeper.name = "Barkeeper"
	_keeper.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_keeper.position = Vector3(3.6, KEEPER_Y, KEEPER_Z)
	_inside.add_child(_keeper)      # Blick nach −Z, über den Tresen zur Tür
	_keeper_visual = BlobVisual.new(KEEPER_COLOR, _keeper)
	_keeper_visual.ready.connect(_dress_keeper, CONNECT_ONE_SHOT)
	_keeper.add_child(_keeper_visual)


func _dress_keeper() -> void:
	var body := _keeper_visual.model.pivot
	if _keeper_visual.model.antenna:
		_keeper_visual.model.antenna.visible = false
	body.add_child(ModelShelf.take(MODELS, &"Cap"))
	body.add_child(ModelShelf.take(MODELS, &"Apron"))
	for mi in ModelLib.meshes(_keeper):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # steht hinter dem Tresen


## Geht ab und zu ein Stück am Tresen entlang und schaut dann wieder zu den Gästen. Der Platz folgt aus
## der Spielzeit, also steht er bei Host und Gast an derselben Stelle.
func _move_keeper(delta: float) -> void:
	var now := _time
	if Game.sim:
		now = (Game.sim.clock.day * DayClock.HOURS + Game.sim.clock.hours) * KEEPER_SECONDS
	var way := keeper_goal(now) - _keeper.position.x
	var face := 0.0
	if absf(way) > 0.05:
		_keeper.position.x += signf(way) * minf(1.0 * delta, absf(way))
		face = -PI * 0.5 if way > 0.0 else PI * 0.5
	_keeper.rotation.y = lerp_angle(_keeper.rotation.y, face, 1.0 - exp(-7.0 * delta))


## Platz am Tresen (x) zu einer Zeit in Sekunden; alle KEEPER_STAY Sekunden ein neuer.
static func keeper_goal(seconds: float) -> float:
	return lerpf(KEEPER_X.x, KEEPER_X.y, fposmod(floorf(seconds / KEEPER_STAY) * 0.618, 1.0))


# --- Nähe -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if _near:
		_move_keeper(delta)
		# Das Feuer flackert, ohne dass es zappelt
		_fire.light_energy = 1.1 + 0.22 * sin(_time * 7.3) * sin(_time * 2.9 + 1.0) + 0.10 * sin(_time * 13.7)
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(to_global(Vector3(0, 1.5, DEPTH * 0.5))) if cam else 0.0
	_set_near(d < NEAR, d < SIGHT)


func _set_near(near: bool, seen: bool) -> void:
	if near != _near:
		_near = near
		_keeper.visible = near
		_keeper_visual.set_process(near)
	if seen != _seen:
		_seen = seen
		_inside.visible = seen
		_glow.visible = not seen


# --- Kollision ------------------------------------------------------------------------------------

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Kollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var h := 3.6
	# Boden innen und Terrasse, bündig, damit niemand an der Schwelle hängen bleibt
	_solid(body, Vector3(0, FLOOR_Y - 0.25, DEPTH * 0.5), Vector3(HALF * 2.0, 0.5, DEPTH))
	_solid(body, Vector3((DECK.x + DECK.y) * 0.5, FLOOR_Y - 0.25, -DECK.z * 0.5), Vector3(DECK.y - DECK.x, 0.5, DECK.z))
	_solid(body, Vector3(0, INNER_H + 0.2, DEPTH * 0.5), Vector3(HALF * 2.0, 0.4, DEPTH))
	_solid(body, Vector3(0, h * 0.5, DEPTH - WALL * 0.5), Vector3(HALF * 2.0, h, WALL))
	for s: float in [-1.0, 1.0]:
		_solid(body, Vector3(s * (HALF - WALL * 0.5), h * 0.5, DEPTH * 0.5), Vector3(WALL, h, DEPTH))
	_span(body, -HALF, DOOR.x, 0.0, h, 0.0, WALL)
	_span(body, DOOR.y, HALF, 0.0, h, 0.0, WALL)
	_span(body, DOOR.x, DOOR.y, DOOR.z, h, 0.0, WALL)
	_roof(body)
	# Türflügel, Fasstische, Schild und Kübel auf der Terrasse
	_span(body, 0.22, 1.20, 0.0, DOOR.z, -0.24, 0.0)
	_span(body, 3.30, 4.28, 0.0, DOOR.z, -0.24, 0.0)
	for x: float in [5.35, -1.05]:
		_round(body, Vector3(x, 0.49, -1.35), 0.40, 0.95)
	_solid(body, Vector3(0.35, 0.5, -1.85), Vector3(0.70, 1.0, 0.36), -0.30)
	_round(body, Vector3(SPLIT + 0.35, 0.40, -0.42), 0.30, 0.80)
	_round(body, Vector3(6.55, 0.40, -0.42), 0.30, 0.80)
	for x: float in [-2.45, 6.85]:
		_round(body, Vector3(x, 1.5, -2.25), 0.05, 3.0)
	# Vor dem Anbau: Fässer und Kästen, an der Seite Brennholz, vorn die Schwellen und das Schild
	_solid(body, Vector3(-5.90, 0.40, -0.52), Vector3(1.60, 0.80, 0.76))
	_solid(body, Vector3(-4.28, 0.26, -0.44), Vector3(0.98, 0.52, 0.40))
	_solid(body, Vector3(-HALF - 0.32, 0.52, 6.12), Vector3(0.52, 1.05, 2.40))
	for x: float in [-5.6, -2.9, 5.2]:
		_solid(body, Vector3(x, 0.08, -DECK.z - 1.15), Vector3(2.0, 0.17, 0.22))
	_round(body, Vector3(6.95, 1.0, -DECK.z - 1.16), 0.05, 2.0)
	_furniture(body)


func _furniture(body: StaticBody3D) -> void:
	_box(body, COUNTER)
	_solid(body, Vector3(0.71, 0.53, 9.82), Vector3(0.62, 1.06, 1.96))                         # Schenkel des Tresens
	# Platz des Barkeepers bis unter die Decke, damit niemand in ihm steht und nichts dort liegen bleibt
	_solid(body, Vector3(3.91, INNER_H * 0.5, 9.50), Vector3(5.78, INNER_H, 1.30))
	_solid(body, Vector3(3.93, 1.35, 10.49), Vector3(5.74, 2.70, 0.64))                        # Flaschenregale
	for x in STOOLS:
		_round(body, Vector3(x, 0.38, STOOL_Z), 0.2, 0.74)
	_solid(body, Vector3(POST.x, INNER_H * 0.5, POST.y), Vector3(0.20, INNER_H, 0.20))
	for z: float in [0.28, DEPTH - 0.28]:
		_solid(body, Vector3(SPLIT, INNER_H * 0.5, z), Vector3(0.20, INNER_H, 0.18))
	_round(body, Vector3(TABLE.x, 0.52, TABLE.y), 0.44, 1.0)
	for a: float in [0.7, 3.4]:
		_round(body, Vector3(TABLE.x + 0.74 * cos(a), 0.27, TABLE.y + 0.74 * sin(a)), 0.18, 0.5)
	_solid(body, Vector3(-4.75, 0.25, 0.56), Vector3(3.17, 0.50, 0.56))                        # Kirchenbank
	_solid(body, Vector3(-4.75, 0.75, 0.32), Vector3(3.17, 0.60, 0.16))
	_solid(body, Vector3(5.40, 0.28, 0.52), Vector3(2.40, 0.54, 0.50))                         # Fensterbank
	_round(body, Vector3(3.72, 0.35, 0.46), 0.14, 0.7)
	_round(body, Vector3(STOVE.x, 0.48, STOVE.y), 0.34, 0.92)
	_round(body, Vector3(STOVE.x + 0.05, 2.0, STOVE.y), 0.09, 2.4)
	_round(body, Vector3(STOVE.x - 0.02, 0.27, STOVE.y + 0.82), 0.26, 0.5)
	_solid(body, Vector3(CHAIR.x, 0.45, CHAIR.y), Vector3(0.94, 0.86, 0.90), CHAIR.z)
	_round(body, Vector3(CHAIR.x + 0.62, 0.27, CHAIR.y + 0.42), 0.22, 0.5)
	_solid(body, Vector3(-IN + 0.17, 1.06, 5.88), Vector3(0.34, 0.06, 1.10))                   # Wandbord
	_round(body, Vector3(0.02, 0.22, 10.52), 0.18, 0.42)
	_solid(body, Vector3(-1.32, 0.36, 10.52), Vector3(0.40, 0.70, 0.36))
	_solid(body, Vector3(-IN + 0.03, 1.80, DARTS.origin.z), Vector3(0.06, 1.56, 1.78))         # Bretter hinter der Scheibe
	_round_wall(body, Vector3(-IN + 0.08, DARTS.origin.y, DARTS.origin.z), 0.43, 0.12)
	_solid(body, Vector3(-IN + 0.03, SLATE.origin.y, SLATE.origin.z), Vector3(0.06, 1.42, 1.24))


## Dach: zwei Schrägen und das Pult des Anbaus, damit Kisten und Vans nicht hindurchfallen.
func _roof(body: StaticBody3D) -> void:
	var mid := (SPLIT + HALF) * 0.5
	var slope := atan2(3.0, HALF - mid)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(mid + s * (HALF - mid) * 0.54, 5.0, DEPTH * 0.5)
		var shape := BoxShape3D.new()
		shape.size = Vector3((HALF - mid + 0.5) / cos(slope), 0.18, DEPTH + 1.1)
		_collider(body, at, shape).rotation.z = -s * slope
	var wing := BoxShape3D.new()
	wing.size = Vector3(5.1, 0.12, DEPTH + 0.6)
	_collider(body, Vector3((-HALF - 0.34 + SPLIT) * 0.5, 4.02, DEPTH * 0.5), wing).rotation.z = atan2(4.75 - 3.36, SPLIT + HALF)
	for z: float in [0.1, DEPTH - 0.1]:                       # Giebel
		var gable := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for dz: float in [-0.1, 0.1]:
			pts.append_array([Vector3(SPLIT, 3.5, dz), Vector3(HALF, 3.5, dz), Vector3(mid, 6.4, dz)])
		gable.points = pts
		_collider(body, Vector3(0, 0, z), gable)
	_solid(body, Vector3(6.2, 5.2, 6.6), Vector3(0.7, 2.8, 0.7))                               # Schornstein


func _span(body: StaticBody3D, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	_solid(body, Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5, Vector3(x1 - x0, y1 - y0, z1 - z0))


func _box(body: StaticBody3D, box: AABB) -> void:
	_solid(body, box.get_center(), box.size)


func _solid(body: StaticBody3D, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collider(body, at, shape).rotation.y = yaw


func _round(body: StaticBody3D, at: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_collider(body, at, shape)


## Scheibe an der Wand −X.
func _round_wall(body: StaticBody3D, at: Vector3, radius: float, thick: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = thick
	_collider(body, at, shape).rotation.z = PI * 0.5


func _collider(body: StaticBody3D, at: Vector3, shape: Shape3D) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	body.add_child(col)
	return col
