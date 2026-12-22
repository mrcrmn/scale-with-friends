class_name FacadePlan
extends RefCounted
## Fassade eines Wohnhauses nach seiner Geschichte, ohne Nodes: welche Wandteile wo sitzen (Scenery
## baut sie), welche Stücke aus stories.glb dazukommen (TownLife zeichnet sie), was darauf steht, wo es
## raucht und wo die Bewohner stehen. Alles im System des Hauses: x nach rechts, y nach oben,
## z zur Straße, Ursprung unten in der Mitte. Vorderwand bei z = Tiefe / 2.

const FILE := "stories.glb"
const M := TownPlan.MODULE
const FLOOR := 3.0
const RIDGE := 2.86              ## Firsthöhe über der Traufe
const YARD := 2.55               ## so weit vor der Wand beginnt der Zaun oder die Hecke
const ALLEY := 0.82              ## so tief darf in einer engen Gasse etwas vor der Wand stehen
const PORCH := 2.8               ## halbe Breite der Veranda mit Luft
## Grundfläche der Stücke, die auf dem Boden stehen: Breite × Tiefe (vor der Wand)
const FOOTING := {
	&"porch": Vector2(5.5, 2.4), &"cartons": Vector2(2.7, 0.8), &"snowman": Vector2(1.3, 1.2), &"boat_bow": Vector2(2.4, 2.0),
	&"surfboards": Vector2(1.7, 0.6), &"smoker": Vector2(1.0, 2.3), &"amps": Vector2(1.9, 0.8), &"inventor_rig": Vector2(2.4, 0.9),
	&"server_grave": Vector2(1.6, 0.9), &"topiary_swan": Vector2(1.2, 0.7), &"topiary_balls": Vector2(0.8, 0.8), &"papers": Vector2(1.5, 0.75),
	&"scaffold": Vector2(3.0, 1.25), &"estate_sign": Vector2(1.3, 0.3), &"cat_ladder": Vector2(2.3, 0.45),
}
const CATS: Array[Color] = [Color("d98a3f"), Color("4a4650"), Color("e4ded2"), Color("9a8f88"), Color("7a5a44")]
const COMPLAINTS: Array[String] = ["FANS OFF\nAFTER 10", "THE HUM\nIS IN MY SOUP", "50 Hz IS NOT\nA LULLABY", "MY PLANTS\nHEAR IT TOO", "HONK IF YOU\nCAN'T SLEEP"]
const BANNERS: Array[String] = ["UNPLUG THE\nGARAGE", "WE WANT\nSILENCE", "SAVE OUR\nSLEEP", "NOT IN MY\nBACKYARD RACK"]

var home: Household
var size: Vector2
var floors := 1
var n := 3                       ## Module vorn
var door := 0                    ## Modul der Haustür
var door_x := 0.0
var tight := false               ## enge Gasse: kein Platz vor dem Haus
var gaps := Vector2(9, 9)        ## freier Platz links und rechts neben dem Haus
var walls := {}                  ## Vector3i(Seite, Geschoss, Modul) → Wandteil
var fresh := {}                  ## Vector3i → Kante des neuen Anstrichs (0–1)
var gable := &"gable_end"
var dormers: Array[float] = []
var chimney := false
var pieces: Array[Dictionary] = []       ## {"model", "xf", "color", "stage"}
var texts: Array[Dictionary] = []        ## {"text", "size", "color", "xf", "stage", "box"}
var smoke: Array[Dictionary] = []        ## {"at", "always"}
var ground: Array[Rect2] = []            ## belegter Boden: x und Abstand vor der Wand
var solids: Array[AABB] = []
var spots := {}                  ## Platz → {"at": Vector3, "yaw", "way": Array[Vector3]}
var _front := 4.5
var _rng := RandomNumberGenerator.new()
var _near := 0                   ## Modul neben der Tür auf der breiteren Seite
var _far := 0                    ## Modul auf der anderen Seite


func _init(lot: Dictionary, household: Household, narrow := false, free := Vector2(9, 9)) -> void:
	home = household
	size = lot.size
	floors = lot.floors
	tight = narrow
	gaps = free
	n = int(size.x / M)
	door = n / 2
	door_x = module_x(door)
	_front = size.y * 0.5
	_rng.seed = hash([home.seed_value, 7])
	_near = door - 1
	_far = door + 1
	if n == 3 and _rng.randf() < 0.5:
		_near = door + 1
		_far = door - 1
	_walls()
	_roof()
	_entrance()
	_tell()
	_complain()
	_smoke()


func module_x(i: int) -> float:
	return -size.x * 0.5 + M * (i + 0.5)


## Lage vor der Vorderwand: x, Höhe, Abstand von der Wand, Drehung.
func front(x: float, y: float, out := 0.0, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, _front + out))


## Lage an einer Seitenwand (1 rechts, 3 links): along läuft von außen gesehen nach rechts.
func beside(side: int, along: float, y: float, out := 0.0) -> Transform3D:
	var b := Basis(Vector3.UP, side * PI * 0.5)
	return Transform3D(b, b * Vector3(along, y, size.x * 0.5 + out))


## Boden, auf dem kein Gartenstück stehen darf (x, Abstand vor der Wand): Fassadenteile und die Plätze,
## an denen Bewohner nach ihrer Geschichte stehen.
func footing() -> Array[Rect2]:
	var out := ground.duplicate()
	for act: Array in home.data.acts:
		if spots.has(act[4]):
			var at: Vector3 = spots[act[4]].at
			out.append(Rect2(at.x - 0.45, at.z - 0.45, 0.9, 0.9))
	return out


func has(model: StringName) -> bool:
	return pieces.any(func(p: Dictionary) -> bool: return p.model == model)


# --- Wände und Dach ---------------------------------------------------------------------------

func _walls() -> void:
	var styles: Array[StringName] = [&"wall_shutter", &"wall_window", &"wall_double"]
	var look: StringName = styles[_rng.randi() % 3]
	var upper: StringName = look if _rng.randf() < 0.6 else styles[_rng.randi() % 3]
	for f in floors:
		for i in n:
			walls[Vector3i(0, f, i)] = &"wall_door" if f == 0 and i == door else look if f == 0 else upper
			walls[Vector3i(2, f, i)] = &"wall_shutter" if i % 2 == 1 else &"wall_small" if f > 0 else &"wall"
		var nd := int(size.y / M)
		for side: int in [1, 3]:
			var with := _rng.randi() % nd
			for i in nd:
				walls[Vector3i(side, f, i)] = &"wall_window" if i == with else &"wall_small" if i == (with + 2) % nd and _rng.randf() < 0.6 else &"wall"
	gable = &"gable_square" if _rng.randf() < 0.45 else &"gable_end"


func _roof() -> void:
	chimney = home.has_fire() and _rng.randf() < 0.75
	if home.story in [&"startup", &"miner", &"signals", &"inventor", &"renovator"]:
		return
	if _rng.randf() < 0.5:
		dormers.append(module_x(_near))
		if n == 4 and _rng.randf() < 0.5:
			dormers.append(module_x(_far))
	match _rng.randi() % 5:
		0: _add(&"tv_antenna", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(-size.x * 0.22, _top() + RIDGE, 0)))
		1: _add(&"weather_vane", Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.7, 0.7)), Vector3(-size.x * 0.28, _top() + RIDGE, 0)))
		2: _add(&"roof_patch", _on_roof(module_x(_far)))
	if floors > 1 and _rng.randf() < 0.45:
		walls[Vector3i(0, 1, door)] = &"wall_tall"
		_add(&"balcony", front(door_x, FLOOR))


func _top() -> float:
	return floors * FLOOR


func _on_roof(x: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, _top(), 0))


# --- Eingang ----------------------------------------------------------------------------------

func _entrance() -> void:
	var at := front(door_x - 1.03, 1.22, 0.0)
	_add(&"nameplate", at, home.door)
	_write(str(home.number), 62, Color("f3ecdc"), at.translated_local(Vector3(0, 0.42, 0.042)))
	_write(tr(home.title()), 24, Palette.INK, at.translated_local(Vector3(0, 0.22, 0.032)), 0, Vector2(0.38, 0.09))
	var card := front(door_x, 1.02, 0.0)
	_add(&"door_card", card, Color("efe3c4"))
	_write(tr(home.data.card), 24, Palette.INK, card.translated_local(Vector3(0, 0, 0.024)), 0, Vector2(0.41, 0.21))
	_spot(&"door", Vector3(door_x + 0.95, 0, 1.35), 0.0)


func _porch() -> bool:
	if tight or size.x < 9.0:
		return false
	walls[Vector3i(0, 0, door)] = &"wall_door_porch"
	_add(&"porch", front(door_x, 0), home.roof)
	_stand_only(&"porch", door_x, 0.0)
	for x: float in [-2.6, -0.95, 0.95, 2.6]:
		_solid(door_x + x, 2.1, Vector3(0.14, 2.3, 0.14))
	for s: float in [-1.0, 1.0]:
		_solid(door_x + s * 1.78, 2.1, Vector3(1.65, 0.95, 0.1))
		_solid(door_x + s * 2.6, 1.1, Vector3(0.1, 0.95, 2.0))
	_bench(&"porch", -1.75)
	_bench(&"porch2", 1.75)
	return true


func _bench(spot: StringName, x: float) -> void:
	_add(&"porch_bench", front(door_x + x, 0.09, 0.06), home.door)
	_solid(door_x + x, 0.32, Vector3(1.3, 0.5, 0.5))
	_spot(spot, Vector3(door_x + x * 1.0, 0.09, 0.42), 0.0, [Vector3(door_x, 0.09, 0.9), Vector3(door_x + x, 0.09, 0.95)])


# --- Geschichten ------------------------------------------------------------------------------

func _tell() -> void:
	var a := module_x(_near)
	var b := module_x(_far)
	var s := signf(b - door_x)
	_spot(&"lawn", Vector3(door_x + s * 2.7, 0, 1.75), 0.0)
	_spot(&"lawn2", Vector3(door_x - s * 2.5, 0, 1.85), 0.3)
	match home.story:
		&"moving":
			if _stand(&"cartons", a, 0.0):
				_spot(&"cartons", Vector3(a - signf(a - door_x) * 0.2, 0, 1.5), PI)
			if _stand(&"estate_sign", b, 1.95):
				_spot(&"lawn", Vector3(b - s * 1.25, 0, 1.75), 0.0)      # neben dem Schild, nicht darin
				var sign_at := front(b, 0, 1.95)
				_write(tr("SOLD!"), 70, Color("f6f1e7"), sign_at.translated_local(Vector3(0.06, 1.27, 0.022)))
				_write(tr("probably"), 26, Color("f6f1e7"), sign_at.translated_local(Vector3(0.06, 1.0, 0.022)))
				_write(tr("STILL HERE"), 27, Color("f6f1e7"), sign_at.translated_local(Vector3(0.06, 0.78, 0.022)))
			else:
				_board(b, "SOLD! (probably)", Color("3f7fb0"))
		&"xmas":
			for f in floors:
				for i in n:
					if f == floors - 1:
						_add(&"fairy_lights", front(module_x(i), _top()))
			_porch()
			if _stand(&"snowman", door_x + s * 3.65, 1.0):
				_spot(&"snowman", Vector3(door_x + s * 3.0, 0, 2.2), s * 2.2)
		&"kids":
			var from := Vector3i(0, floors - 1, _near)
			walls[from] = &"wall_window"
			_add(&"sheet_rope", front(a, (floors - 1) * FLOOR + 0.98))
			_add(&"kite", front(b, _top() - 0.25, 0.5))
			fresh[Vector3i(0, 0, _far)] = 0.55
			home.data = home.data.merged({"fresh": Color("5a9fb0")})
		&"hedge":
			_porch()
			if not _stand(&"topiary_balls", door_x + s * 3.5, 0.7):
				for side: float in [-1.0, 1.0]:                 # in der Gasse als Paar neben der Tür
					_add(&"topiary_balls", front(door_x + side * 1.65, 0, 0.42))
					ground.append(Rect2(door_x + side * 1.65 - 0.36, 0.06, 0.72, 0.72))
					_solid(door_x + side * 1.65, 0.42, Vector3(0.5, 1.4, 0.5))
			if _stand(&"topiary_swan", door_x - s * 3.65, 0.75, PI if s > 0.0 else 0.0):
				_spot(&"topiary", Vector3(door_x - s * 3.6, 0, 1.75), PI)
			else:
				_spot(&"topiary", Vector3(door_x + s * 3.5, 0, 1.75), PI)
		&"ivy":
			for f in floors:
				for i in n:
					if f == 0 and i == door:
						continue
					if _rng.randf() < 0.88:
						if walls[Vector3i(0, f, i)] == &"wall_double":
							walls[Vector3i(0, f, i)] = &"wall_window"
						_add(&"ivy_window", front(module_x(i), f * FLOOR))
				for side: int in [1, 3]:
					for i in int(size.y / M):
						if _rng.randf() < (0.8 if f == 0 else 0.5):
							var windowed: bool = walls[Vector3i(side, f, i)] != &"wall"
							_add(&"ivy_window" if windowed else &"ivy", beside(side, -size.y * 0.5 + M * (i + 0.5), f * FLOOR))
			_spot(&"wall", Vector3(a, 0, 1.2), PI)
		&"cats":
			_cats(s)
		&"smoker":
			_porch()
			if _stand(&"smoker", door_x + s * 3.62, 1.25, -s * PI * 0.5):
				smoke.append({"at": front(door_x + s * 3.62, 2.0, 1.25 - 0.62).origin, "always": true})
				_spot(&"smoker", Vector3(door_x + s * 3.15, 0, 2.35), PI - s * 0.9)
			var up := Vector3i(0, floors - 1, _near)
			walls[up] = &"wall"
			_add(&"neon_bbq", front(a, (floors - 1) * FLOOR + 1.75))
		&"surfer":
			if _porch():                                    # sein Brett braucht Platz neben dem Geländer
				_spot(&"lawn", Vector3(door_x + s * 4.0, 0, 1.9), 0.0)
				ground.append(Rect2(door_x + s * 4.0 - 1.15, 1.5, 2.3, 0.8))
			walls[Vector3i(0, 0, _far)] = &"wall"
			_stand(&"surfboards", door_x + s * 3.65, 0.0)
			_board(b + s * 0.1, "OCEAN 412 km", Color("b8482e"))
		&"band":
			walls[Vector3i(0, 0, _near)] = &"wall"
			if _stand(&"amps", a, 0.0, 0.0, home.door):
				_spot(&"amps", Vector3(a + 0.35, 0, 1.45), 0.15)
			else:
				_spot(&"amps", Vector3(door_x + 1.0, 0, 0.9), 0.0)
		&"renovator":
			_renovate(a)
		&"inventor":
			walls[Vector3i(0, 0, _near)] = &"wall"
			if _stand(&"inventor_rig", a, 0.0):
				_spot(&"rig", Vector3(a + 0.1, 0, 1.4), PI)
			_add(&"tesla", Transform3D(Basis(), Vector3(module_x(_far) * 0.6, _top() + RIDGE + 0.12, 0)))
			_add(&"roof_patch", _on_roof(a))
		&"boat":
			if tight:
				walls[Vector3i(0, 0, _near)] = &"wall_double"
				_board(b, "LAUNCHING SOON", Color("c8553f"))
			else:
				walls[Vector3i(0, 0, _near)] = &"wall"
				_stand(&"boat_bow", a, 0.0, 0.0, Color("c8553f"))
				_write(tr("S.S. SOON"), 26, Color("f6f1e7"), front(a - 0.60, 1.52, 1.04, -0.62))
			_spot(&"boat", Vector3(a - signf(a - door_x) * 1.0, 0, 1.95), PI + signf(a - door_x) * 0.7)
		&"startup":
			walls[Vector3i(0, 0, _near)] = &"wall_office"
			walls[Vector3i(0, floors - 1, _far)] = &"wall"
			var board := front(b, (floors - 1) * FLOOR + 1.8)
			_add(&"old_sign", board, Color("e0713c"))
			_write(tr("TOASTR.AI"), 92, Color("d0602f"), board.translated_local(Vector3(0, 0.0, 0.1)).rotated_local(Vector3.BACK, -0.13))
			if _stand(&"server_grave", a, 0.6):
				_write(tr("PRODUCTION\n2023 - 2023\nit scaled"), 15, Palette.INK, front(a, 0.42, 0.6 + 0.145))
		&"miner":
			walls[Vector3i(0, 0, _near)] = &"wall_window"
			_add(&"rig_fans", front(a, 1.65))
			_spot(&"fans", Vector3(a, 0, 1.25), PI)
			for i in n:
				_add(&"roof_solar", _on_roof(module_x(i)))
			for f in floors:
				_add(&"rig_cooler", front(b, f * FLOOR + 0.58))
			for side: int in [1, 3]:
				if gaps[0 if side == 3 else 1] > 1.8:
					for k in 2:
						_add(&"rig_cooler", beside(side, -2.2 + k * 1.2, _top() - 0.75))
		&"signals":
			_add(&"antenna_farm", Transform3D(Basis(Vector3.UP, 0.12), Vector3(0, _top() + RIDGE, 0)))
			_add(&"watch_camera", front(a, _top() - 0.45, 0.05))
		&"nightshift":
			_porch()
			_add(&"weather_vane", Transform3D(Basis(Vector3.UP, 0.4), Vector3(size.x * 0.12, _top() + RIDGE, 0)))
		&"grumbler":
			walls[Vector3i(0, 0, _far)] = &"wall_small"
			_add(&"no_board", front(b - s * 0.95, 1.55))
			_write(tr("ALSO: YOU"), 24, Color("f6f1e7"), front(b - s * 0.95, 1.13, 0.045))
			_add(&"watch_camera", front(door_x + 0.75, 2.72, 0.05))
			_add(&"watch_camera", front(a, _top() - 0.42, 0.05, 0.4))
		&"holiday":
			# Zeitungen vor der Tür, über die man steigen kann; nur die Pakete daneben sind fest
			var out := 0.0 if tight else 0.62
			_add(&"papers", front(door_x + 0.35, 0, out))
			ground.append(Rect2(door_x - 0.4, out, 1.7, 0.75))
			_solid(door_x + 0.97, out + 0.40, Vector3(0.5, 0.7, 0.4))


## Holzschild an der Wand, wo für mehr kein Platz ist.
func _board(x: float, text: String, color: Color) -> void:
	_add(&"arrow_sign", front(x, 2.62), Color("e9dcc0"))
	_write(tr(text), 34, color, front(x, 2.62, 0.05), 0, Vector2(1.15, 0.24))


func _cats(s: float) -> void:
	var porch := _porch()
	var side := 1 if s > 0.0 else 3
	# Die Leiter braucht eine freie Wand: neben der Veranda reicht der Platz nur bei breiten Häusern
	if not porch or n == 4:
		var x := module_x(_near) if not porch else module_x(0)
		var m := _near if not porch else 0
		walls[Vector3i(0, 0, m)] = &"wall"
		if floors > 1:
			walls[Vector3i(0, 1, m)] = &"wall_window"
		_add(&"cat_ladder", front(x, 0) if floors > 1 else front(x, 0) * Transform3D(Basis.from_scale(Vector3(1, 0.72, 1)), Vector3.ZERO))
		ground.append(Rect2(x - 1.2, 0, 2.4, 0.5))
		var high := 1.0 if floors > 1 else 0.72
		_cat(front(x + 1.02, 1.03 * high, 0.22, 0.4), true)
		_cat(front(x - 1.02, 1.88 * high, 0.22, 1.2), false)
		_cat(front(x + 1.02, 2.73 * high, 0.22, -0.5), true)
	else:
		for k in 3:
			walls[Vector3i(side, 0, k)] = &"wall_window" if k == 0 else &"wall"
		_add(&"cat_ladder", beside(side, 1.5, 0))
		_cat(beside(side, 2.52, 1.03, 0.22), true)
		_cat(beside(side, 0.48, 1.88, 0.22), false)
	_cat(Transform3D(Basis(Vector3.UP, 0.5), Vector3(size.x * 0.1, _top() + RIDGE, 0)), true)
	_cat(Transform3D(Basis(Vector3.UP, -0.8), Vector3(-size.x * 0.33, _top() + RIDGE, 0)), false)
	_cat(front(door_x + 0.62, 0.1 if porch else 0.14, 0.55, -0.3), false)
	_cat(front(door_x + s * 3.5, 0.0, 1.3, 0.7), true)
	if not tight:
		ground.append(Rect2(door_x + s * 3.5 - 0.3, 1.0, 0.6, 0.6))     # auch im Rasen will die Katze ihren Platz


func _cat(xf: Transform3D, sits: bool) -> void:
	_add(&"cat_sit" if sits else &"cat_loaf", xf.scaled_local(Vector3.ONE * 1.25), CATS[_rng.randi() % CATS.size()])


func _renovate(a: float) -> void:
	# Neuer Anstrich: erst ganz, dann ein halbes Feld, dann keine Lust mehr
	for f in floors:
		var order := range(n) if _near < door else range(n - 1, -1, -1)
		for k in n:
			var edge: float = [0.999, 0.6, 0.0, 0.0][k] if f == 0 else [0.62, 0.0, 0.0, 0.0][k]
			if _near > door and edge > 0.0:
				edge = 0.999 if k == 0 else 0.0
			fresh[Vector3i(0, f, order[k])] = edge
	_add(&"roof_tarp", _on_roof(module_x(_far)))
	_add(&"roof_patch", _on_roof(a))
	if tight:
		_spot(&"scaffold", Vector3(door_x + 1.0, 0, 0.8), PI)
		return
	for level in floors:
		_add(&"scaffold", front(a, level * 2.0))
	_add(&"scaffold_top", front(a, floors * 2.0))
	_stand_only(&"scaffold", a, 0.0)
	for x: float in [-1.45, 1.45]:
		_solid(a + x, 0.7, Vector3(0.12, 2.0, 1.0))
	var end := a + signf(door_x - a) * 1.15
	_spot(&"scaffold", Vector3(a - signf(door_x - a) * 0.5, 2.02, 0.75), PI, [Vector3(end, 0, 1.6), Vector3(end, 2.02, 1.3), Vector3(end, 2.02, 0.75)])


# --- Die Garage brummt ------------------------------------------------------------------------

## Was der Haushalt ab welcher Nachbarschaftsstufe an sein Haus hängt.
func _complain() -> void:
	if not home.upset:
		return
	var b := module_x(_far)
	var s := signf(b - door_x)
	var card := front(b - s * 1.02, 1.95, 0.0, 0.0) if home.story != &"grumbler" else front(door_x + 1.02, 1.5)
	_add(&"door_card", card.scaled_local(Vector3(1.35, 1.35, 1.0)), Color("f2c9b8"), 1)
	_write(tr(COMPLAINTS[_rng.randi() % COMPLAINTS.size()]), 30, Color("a03028"), card.translated_local(Vector3(0, 0, 0.026)), 1, Vector2(0.55, 0.3))
	var upstairs := floors - 1
	_add(&"mattress", front(module_x(_near), upstairs * FLOOR + 1.65) if not _covered(_near, upstairs) else front(b, upstairs * FLOOR + 1.65), Color.WHITE, 2)
	if chimney:
		_add(&"ear_muffs", Transform3D(Basis(), _chimney_at()), Color.WHITE, 3)
	if floors > 1:
		var sheet := front(b, FLOOR + 0.93)
		_add(&"protest_sheet", sheet, Color.WHITE, 3)
		_write(tr(BANNERS[_rng.randi() % BANNERS.size()]), 58, Color("a03028"), sheet.translated_local(Vector3(0, -0.56, 0.2)), 3, Vector2(1.7, 0.9))


func _covered(module: int, f: int) -> bool:
	return walls[Vector3i(0, f, module)] == &"wall" or f == 0 and home.story in [&"moving", &"miner"] or home.story == &"renovator"


# --- Rauch ------------------------------------------------------------------------------------

func _chimney_at() -> Vector3:
	return Vector3(size.x * 0.25, _top() + 1.2, -1.5)


func _smoke() -> void:
	if chimney:
		smoke.append({"at": _chimney_at() + Vector3(-0.16, 2.2, 0), "always": false})


# --- Hilfen -----------------------------------------------------------------------------------

func _add(model: StringName, xf: Transform3D, color := Color.WHITE, stage := 0) -> void:
	pieces.append({"model": model, "xf": xf, "color": color, "stage": stage})


## box: so breit und hoch darf die Schrift höchstens werden (Meter).
func _write(text: String, font: int, color: Color, xf: Transform3D, stage := 0, box := Vector2(9, 9)) -> void:
	texts.append({"text": text, "size": font, "color": color, "xf": xf, "stage": stage, "box": box})


## Stück auf den Boden stellen, wenn vor dem Haus Platz ist. out: Abstand seines Ursprungs von der Wand.
func _stand(model: StringName, x: float, out: float, turn := 0.0, color := Color.WHITE) -> bool:
	var foot: Vector2 = FOOTING[model]
	if tight and (out > 0.0 or foot.y > ALLEY):
		return false
	_add(model, front(x, 0, out, turn), color)
	_stand_only(model, x, out)
	var deep := out > 0.0
	_solid(x, out if deep else foot.y * 0.5, Vector3(foot.x * 0.8, 1.2, foot.y * 0.8))
	return true


func _stand_only(model: StringName, x: float, out: float) -> void:
	var foot: Vector2 = FOOTING[model]
	ground.append(Rect2(x - foot.x * 0.5, maxf(0.0, out - foot.y * 0.5) if out > 0.0 else 0.0, foot.x, foot.y))


func _solid(x: float, out: float, box: Vector3) -> void:
	solids.append(AABB(Vector3(x - box.x * 0.5, 0, _front + out - box.z * 0.5), box))


## Platz eines Bewohners (x, Höhe, Abstand vor der Wand) und der Weg von der Haustür dorthin. Vor
## einer Veranda geht es erst die Stufe hinunter und um das Geländer herum.
func _spot(id: StringName, at: Vector3, yaw: float, via: Array[Vector3] = []) -> void:
	var out := at
	if tight and out.z > 0.8 and via.is_empty():
		out.z = 0.75
	spots[id] = {"at": out, "yaw": yaw, "via": via}


## Weg von der Haustür zum Platz, im System des Hauses.
func way(id: StringName) -> PackedVector3Array:
	var spot: Dictionary = spots[id]
	var points: Array[Vector3] = [Vector3(door_x, 0.1, -0.55), Vector3(door_x, 0.1, 0.5)]
	if not (spot.via as Array).is_empty():
		points.append_array(spot.via)
	elif has(&"porch"):
		points.append(Vector3(door_x, 0, 2.45))
		var x: float = spot.at.x
		if absf(x - door_x) > 0.5 and spot.at.z < 2.4:
			points.append(Vector3(door_x + signf(x - door_x) * maxf(absf(x - door_x), 3.05), 0, 2.45))
	elif spot.at.z > 0.8:
		points.append(Vector3(door_x, 0, 1.5))
	points.append(spot.at)
	var out := PackedVector3Array()
	for p in points:
		out.append(Vector3(p.x, p.y, _front + p.z))
	return out
