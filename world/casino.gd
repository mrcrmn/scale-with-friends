class_name Casino
extends Node3D
## Kleines Casino mit Bar, „The Lucky Token“: drei Spielautomaten, Barkeeper, Fassade voller Glühbirnen.
## Nur Raum, Kollision und Aussehen; Einsatz und Gewinn bucht das Spiel und ruft dann machines[i].spin().
## Ursprung am Boden in der Mitte der Vorderkante des Gebäudes, Eingang nach −Z. Modell und Plätze der
## Schriften: tools/blender/casino_house.py.

const MODELS := SlotMachineVisual.FILE
## Belegte Parzelle samt Vorplatz (Breite, Tiefe); sie reicht von z = FRONT bis FRONT + SIZE.y.
const SIZE := Vector2(12.0, 10.0)
const FRONT := -1.5
const FLOOR_Y := 0.02                       ## Boden innen und Vorplatz
const DOOR := Vector2(2.4, 2.62)            ## lichte Türöffnung
const HALF := 5.8                           ## halbe Breite außen
const DEPTH := 8.4
const WALL := 0.2
const INNER_H := 3.5
## Automaten von links nach rechts, vom Eintretenden aus: Name und Farbe
const MACHINES := [["GPU Fever", Color("3f9f62")], ["Unicorn Rush", Color("8450c8")], ["Burn Rate", Color("e2552f")]]
const MACHINE_X: Array[float] = [1.9, 0.0, -1.9]
const MACHINE_Z := 7.76
const MACHINE_SIZE := Vector3(0.74, 1.66, 0.70)
const PLAY_DISTANCE := 0.95                 ## Platz des Spielers: so weit vor der Mitte des Automaten

const NEAR := 20.0                          ## bis hier ist der Barkeeper zu sehen (m)
const READ := 14.0                          ## bis hier Schriften innen
const SIGHT := 90.0                         ## bis hier sind Einrichtung und Lampen durch die Fenster zu sehen
const COIN_AT := Vector3(0, 6.80, 0.21)
const POLL := 0.25
const KEEPER_X := -4.56                     ## Gang hinter dem Tresen
const KEEPER_Y := 0.36                      ## Podest: sonst sähe man nur seine Augen
const KEEPER_Z := Vector2(3.1, 5.4)
const KEEPER_STAY := 9.0
const KEEPER_SECONDS := 50.0                ## echte Sekunden je Spielstunde (20 min je Tag)
const KEEPER_COLOR := Color("8fb4e8")

var machines: Array[SlotMachineVisual] = []
var _inside: Node3D                         ## Einrichtung, aus der Ferne unsichtbar
var _glow: MeshInstance3D                   ## leuchtende Fenster und Tür, wenn die Einrichtung ausgeblendet ist
var _coin: MeshInstance3D
var _keeper: Node3D
var _keeper_visual: BlobVisual
var _keeper_time := 0.0
var _poll := 0.0
var _near := true
var _seen := true


func _init() -> void:
	name = "Casino"
	_part(&"Shell", self)
	_part(&"Glass", self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = _part(&"Glow", self)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	_bulbs(&"BulbsOut", self)
	_coin = _part(&"Coin", self)
	_coin.position = COIN_AT
	# Was sich dauernd bewegt, wirft keinen Schatten: Sonst zeichnet der Ringleuchter seinen je Bild neu
	_coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coin.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_inside = Node3D.new()
	_inside.name = "Innen"
	add_child(_inside)
	_part(&"Inside", _inside)
	_part(&"Lamps", _inside).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bulbs(&"BulbsIn", _inside)
	for i in MACHINES.size():
		var m := SlotMachineVisual.new(MACHINES[i][1], tr(MACHINES[i][0]))
		m.name = "Automat%d" % (i + 1)
		m.transform = machine_transform(i)
		_inside.add_child(m)
		machines.append(m)
	_build_texts()
	_build_lights()
	_build_keeper()
	_build_collision()


## Lage eines Automaten in den Koordinaten des Casinos (Vorderseite −Z).
func machine_transform(i: int) -> Transform3D:
	return Transform3D(Basis(), Vector3(MACHINE_X[i], FLOOR_Y, MACHINE_Z))


## Hier steht, wer an diesem Automaten spielt (Blick nach +Z).
func player_transform(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(MACHINE_X[i], FLOOR_Y, MACHINE_Z - PLAY_DISTANCE))


func _part(model: StringName, to: Node3D) -> MeshInstance3D:
	var mi := ModelShelf.take(MODELS, model)
	if model == &"Shell":
		PlantWind.plant(mi, "casino_leaf", FLOOR_Y + 0.44, 0.05, 0.012)          # Pflanzkübel vor der Tür
	BakedMesh.bake(mi)
	to.add_child(mi)
	return mi


func _bulbs(model: StringName, to: Node3D) -> void:
	var mi := ModelShelf.take(MODELS, model)
	to.add_child(mi)
	mi.material_override = SlotMachineVisual.bulb_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Schilder -------------------------------------------------------------------------------------

## id → Text, Schriftart (UiKit), Farbe
func _texts() -> Dictionary:
	var dark := Color("2b2231")
	var light := Color("f4e6c8")
	var gold := Color("ffcf6b")
	return {
		"canopy": [tr("99 % RTP · OPEN 24/7 LIKE YOUR ON-CALL"), &"title", Color("8c2036")],
		"band_left": [tr("SLOTS · COLD BREW"), &"title", Color("8c2036")],
		"band_right": [tr("BAR · BAD ADVICE"), &"title", Color("8c2036")],
		"board": [tr("TODAY\nAll-in-one\nplatform:\ngo all in,\nlose one\nplatform"), &"title", light],
		"mural_left": [tr("YOU MISS\n100 %\nOF THE JACKPOTS\nYOU DON'T FUND"), &"title", Color("d8c39a")],
		"mural_right": [tr("OUR MOAT?\nNO CLOCK\nON THE WALL"), &"title", Color("d8c39a")],
		"rtp": [tr("RTP 99 %. We lose money on volume."), &"title", gold],
		"menu": [_menu(), &"body", light],
		"tips": [tr("ANGEL\nROUND"), &"title", dark],
		"atm_head": [tr("INSTANT RUNWAY"), &"title", Color("8c2036")],
		"atm_screen": [tr("OUT OF CASH\nTry a bridge round"), &"mono", Color("8dffb8")],
		"wheel": [tr("WHEEL OF PIVOT"), &"title", gold],
		"wheel_0": [tr("AI"), &"title", light], "wheel_1": [tr("B2B"), &"title", dark],
		"wheel_2": [tr("AI"), &"title", light], "wheel_3": [tr("CRYPTO"), &"title", dark],
		"wheel_4": [tr("AI"), &"title", light], "wheel_5": [tr("DOG FOOD"), &"title", dark],
		"wheel_6": [tr("AI"), &"title", light], "wheel_7": [tr("LAYOFFS"), &"title", dark],
		"vip": [tr("VC ONLY\nPlease queue by Series"), &"title", gold],
		"chart": [tr("Up and to the right"), &"title", dark],
		"whale": [tr("Our first whale"), &"title", light],
		"poster_left": [tr("RUNWAY\nNOT\nGUARAN-\nTEED"), &"title", dark],
		"poster_right": [tr("FAIL\nFAST.\nFAIL\nHERE."), &"title", Color("a02a3e")],
		"exit": [tr("EXIT STRATEGY"), &"title", Color("f2ffe8")],
		"fit": [tr("The house has\nproduct-market fit"), &"title", gold],
		"staff": [tr("STAFF\n(1)"), &"title", dark],
	}


## Karte über dem Tresen: was BarTab ausschenkt, mit den echten Preisen.
static func _menu() -> String:
	var lines: Array[String] = []
	for id in BarTab.MENU:
		var d := BarTab.drink(id)
		lines.append("%s  %s" % [TranslationServer.translate(d.display_name).to_upper(), Fmt.money(d.price)])
	lines.append(TranslationServer.translate("RUNWAY ON THE ROCKS  sold out"))
	return "\n".join(lines)


func _build_texts() -> void:
	var texts := _texts()
	for part: Array in [[get_node("Shell"), 60.0], [_inside.get_node("Inside"), READ]]:
		var places: Dictionary = (part[0].get_meta("extras", {}) as Dictionary).get("texts", {})
		for id: String in places:
			var at: Array = places[id]
			var text: Array = texts[id]
			var l := Shapes.label(text[0], 64, text[2])
			l.font = UiKit.font(text[1])
			l.outline_size = 0
			l.double_sided = false
			l.shaded = id.begins_with("mural")   # gemalt, leuchtet nicht
			l.position = Vector3(at[0], at[1], at[2])
			l.rotation = Vector3(at[4], at[3], 0)
			l.visibility_range_end = part[1]
			SlotMachineVisual.fit(l, at[5], at[6])
			(part[0] as Node3D).add_child(l)


# --- Licht ----------------------------------------------------------------------------------------

func _build_lights() -> void:
	RoomLight.add(_inside, Vector3(HALF * 2.0 - WALL * 2.0, INNER_H, DEPTH - WALL * 2.0) + Vector3.ONE * 0.1, Vector3(0, INNER_H * 0.5, DEPTH * 0.5), 0.5)
	# Ohne Schatten nur so weit, dass das Licht nicht durch die Wand auf den Rasen fällt
	_lamp(_inside, Vector3(0.9, 2.9, 3.9), 2.4, 9.0, true)       # Ringleuchter
	_lamp(_inside, Vector3(-3.8, 2.4, 4.1), 1.9, 3.0, false)      # Pendelleuchten über dem Tresen
	_lamp(_inside, Vector3(0.0, 2.9, 6.4), 1.1, 3.4, false)       # Leuchtschrift über den Automaten
	_lamp(self, Vector3(0, 2.55, -0.85), 1.3, 5.5, false)         # unter dem Vordach


func _lamp(to: Node3D, at: Vector3, energy: float, reach: float, shadow: bool) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color("ffdcae")
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 0.9
	l.shadow_enabled = shadow
	# Aus der Ferne aus: Dann leuchten die Öffnungen (_glow). Der Schatten bleibt so lange wie das Licht,
	# sonst fiele es durch die Wände; solange sich drinnen nichts bewegt, wird er nicht neu gezeichnet.
	l.distance_fade_enabled = true
	l.distance_fade_begin = SIGHT - 10.0
	l.distance_fade_length = 10.0
	l.distance_fade_shadow = SIGHT
	to.add_child(l)


# --- Barkeeper ------------------------------------------------------------------------------------

## Blob mit Croupier-Schirm und Fliege hinter dem Tresen; bewegt sich wie die Spieler (BlobVisual).
func _build_keeper() -> void:
	_keeper = Node3D.new()
	_keeper.name = "Barkeeper"
	_keeper.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_keeper.position = Vector3(KEEPER_X, KEEPER_Y, 4.2)
	_keeper.rotation.y = -PI * 0.5   # Blick über den Tresen (+X)
	_inside.add_child(_keeper)
	_keeper_visual = BlobVisual.new(KEEPER_COLOR, _keeper)
	_keeper_visual.ready.connect(_dress_keeper, CONNECT_ONE_SHOT)
	_keeper.add_child(_keeper_visual)


func _dress_keeper() -> void:
	var body := _keeper_visual.model.pivot
	if _keeper_visual.model.antenna:
		_keeper_visual.model.antenna.visible = false
	body.add_child(ModelShelf.take(MODELS, &"Visor"))
	var tie := ModelShelf.take(MODELS, &"BowTie")
	tie.position = Vector3(0, 0.545, -0.43)
	body.add_child(tie)
	for mi in ModelLib.meshes(_keeper):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # steht hinter dem Tresen


## Geht ab und zu ein Stück am Tresen entlang und schaut dann wieder zu den Gästen. Der Platz folgt aus
## der Spielzeit, also steht er bei Host und Gast an derselben Stelle.
func _move_keeper(delta: float) -> void:
	var spot := _keeper.get_node_or_null(^"Ansprechen") as TalkSpot
	if spot and spot.partner().is_finite():      # im Gespräch bleibt er stehen
		_keeper.rotation.y = lerp_angle(_keeper.rotation.y, spot.facing(0.0), 1.0 - exp(-7.0 * delta))
		return
	_keeper_time += delta
	var now := _keeper_time
	if Game.sim:
		now = (Game.sim.clock.day * DayClock.HOURS + Game.sim.clock.hours) * KEEPER_SECONDS
	var way := keeper_goal(now) - _keeper.position.z
	var face := -PI * 0.5
	if absf(way) > 0.05:
		_keeper.position.z += signf(way) * minf(1.1 * delta, absf(way))
		face = PI if way > 0.0 else 0.0
	_keeper.rotation.y = lerp_angle(_keeper.rotation.y, face, 1.0 - exp(-7.0 * delta))


## Platz am Tresen (z) zu einer Zeit in Sekunden; alle KEEPER_STAY Sekunden ein neuer.
static func keeper_goal(seconds: float) -> float:
	return lerpf(KEEPER_Z.x, KEEPER_Z.y, fposmod(floorf(seconds / KEEPER_STAY) * 0.618, 1.0))


# --- Nähe -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_coin.rotation.y = fposmod(_coin.rotation.y + delta * 0.8, TAU)
	if _near:
		_move_keeper(delta)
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
	var inner := HALF - WALL
	# Boden innen und Vorplatz in einer Platte, damit niemand an der Schwelle hängen bleibt
	_solid(body, Vector3(0, FLOOR_Y - 0.25, (FRONT + DEPTH) * 0.5), Vector3(HALF * 2.0 + 0.2, 0.5, DEPTH - FRONT))
	_solid(body, Vector3(0, INNER_H + 0.2, DEPTH * 0.5), Vector3(HALF * 2.0, 0.4, DEPTH))
	_solid(body, Vector3(0, 2.0, DEPTH - WALL * 0.5), Vector3(HALF * 2.0, 4.0, WALL))
	for s: float in [-1.0, 1.0]:
		_solid(body, Vector3(s * (HALF - WALL * 0.5), 2.0, DEPTH * 0.5), Vector3(WALL, 4.0, DEPTH))
		var side := HALF - DOOR.x * 0.5
		_solid(body, Vector3(s * (DOOR.x * 0.5 + side * 0.5), 2.0, WALL * 0.5), Vector3(side, 4.0, WALL))
		_solid(body, Vector3(s * 3.5, 0.45, -0.36), Vector3(2.76, 0.9, 0.52))                  # Pflanzkästen
		_solid(body, Vector3(s * 1.42, 0.5, -0.82), Vector3(0.1, 1.0, 1.2))                    # Samtseil am Eingang
	_solid(body, Vector3(0, (DOOR.y + 4.4) * 0.5, WALL * 0.5), Vector3(DOOR.x, 4.4 - DOOR.y, WALL))
	_solid(body, Vector3(0, 4.9, 0.21), Vector3(6.0, 1.45, 0.42))                              # Giebel
	_solid(body, Vector3(0, 3.08, -0.7), Vector3(4.5, 0.44, 1.45))                             # Vordach
	_solid(body, Vector3(-3.62, 0.55, 3.97), Vector3(0.68, 1.06, 4.26))                        # Tresen
	_solid(body, Vector3(-4.77, 0.55, 2.18), Vector3(1.64, 1.06, 0.66))
	# Platz des Barkeepers bis unter die Decke, damit niemand in ihm steht und nichts dort liegen bleibt
	_solid(body, Vector3(-4.56, INNER_H * 0.5, 4.30), Vector3(1.18, INNER_H, 3.56))
	_solid(body, Vector3(-inner + 0.22, 1.25, 4.45), Vector3(0.45, 2.5, 3.46))                 # Flaschenregal
	for z: float in [2.55, 3.50, 4.45, 5.40]:
		_round(body, Vector3(-2.86, 0.36, z), 0.2, 0.72)
	_round(body, Vector3(3.25, 0.54, 3.45), 0.38, 1.08)                                        # Stehtisch
	_solid(body, Vector3(inner - 0.31, 0.97, 1.72), Vector3(0.52, 1.94, 0.7))                  # Geldautomat
	_solid(body, Vector3(4.62, 0.6, 7.3), Vector3(0.95, 1.2, 0.9), 0.55)                       # Sessel
	_round(body, Vector3(3.86, 0.26, 7.55), 0.21, 0.52)
	_solid(body, Vector3(3.30, 0.5, 7.05), Vector3(0.1, 1.0, 1.95))                            # Samtseil der VIP-Ecke
	_solid(body, Vector3(4.40, 0.5, 6.15), Vector3(2.3, 1.0, 0.1))
	_round(body, Vector3(5.05, 0.5, 0.78), 0.26, 1.0)
	_round(body, Vector3(-3.05, 0.5, 7.72), 0.24, 1.0)
	for i in MACHINE_X.size():
		_solid(body, Vector3(MACHINE_X[i], FLOOR_Y + MACHINE_SIZE.y * 0.5, MACHINE_Z), MACHINE_SIZE)


func _solid(body: StaticBody3D, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collider(body, at, shape).rotation.y = yaw


func _round(body: StaticBody3D, at: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_collider(body, at, shape)


func _collider(body: StaticBody3D, at: Vector3, shape: Shape3D) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	body.add_child(col)
	return col
