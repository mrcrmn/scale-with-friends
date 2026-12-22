class_name GaragePlan
extends RefCounted
## Was in der Garage steht und ab wann: Ein Teil der Deko kommt mit dem Spielstand dazu, damit man der
## Garage ansieht, wie weit die Firma ist. Nur Daten und Regeln, gebaut wird in GarageDecor.
##
## Koordinaten wie in world/garage.gd (Rückwand z = -4, Tor z = +4). Vorne ist bei den Modellen +Z.

const ALWAYS := &""
const TRAINED := &"trained"             ## erstes Training gestartet; die übrigen heißen wie in GameSim.milestone_flags()
const STAGES: Array[StringName] = [ALWAYS, TRAINED, &"released", &"team", &"seed", &"second_site", &"series_a"]

const LEFT := PI * 0.5                  ## Vorderseite schaut von der linken Wand in den Raum
const RIGHT := -PI * 0.5
const FRONT := PI                       ## Torwand, von innen
const WALL := 3.497                     ## Wände knapp vor dem Putz, gegen Flimmern

const MINT := Color("7dd3b0")
const PINK := Color("f2a3a0")
const VIOLET := Color("9a86c8")
const SUN := Color("f0c35a")
const SKY := Color("7fb8d8")

## model: Name in garage_decor.glb. at, yaw, tilt: Lage. box: Kollision auf dem Ursprung (leer = keine).
## from/until: Meilenstein, ab dem es dazukommt bzw. verschwindet. tint: Farbe der tint-Flächen.
## live: eigener Knoten (bewegt sich oder leuchtet). flat: wirft keinen Schatten (hängt an Wand oder Decke).
const PIECES: Array[Dictionary] = [
	# Sofaecke links vorn
	{"model": &"rug_round", "at": Vector3(-1.98, 0.004, 2.25), "yaw": 0.3, "flat": true},
	{"model": &"sofa", "at": Vector3(-2.97, 0, 2.06), "yaw": LEFT, "box": Vector3(1.74, 0.52, 0.88)},
	{"model": &"lamp", "at": Vector3(-3.24, 0, 0.88), "yaw": 0.9, "box": Vector3(0.12, 1.45, 0.12), "live": true},
	{"model": &"coffee_table", "at": Vector3(-1.98, 0.018, 2.15), "yaw": 0.35, "box": Vector3(0.52, 0.34, 0.52)},
	{"model": &"controller", "at": Vector3(-1.90, 0.358, 2.03), "yaw": 1.9, "tint": PINK},
	{"model": &"controller", "at": Vector3(-2.06, 0.358, 2.31), "yaw": 1.1, "tint": MINT},
	{"model": &"can", "at": Vector3(-2.13, 0.358, 2.06), "yaw": 0.7, "tint": MINT},
	{"model": &"can_crushed", "at": Vector3(-1.86, 0.358, 2.27), "yaw": 2.2, "tint": VIOLET},
	{"model": &"clock", "at": Vector3(-WALL, 2.02, 0.48), "yaw": LEFT, "live": true, "flat": true},
	# Fernseher gegenüber
	{"model": &"tv", "at": Vector3(3.2, 0, 1.66), "yaw": RIGHT, "box": Vector3(0.68, 0.90, 0.46)},
	{"model": &"plant_sad", "at": Vector3(3.2, 0, 0.98), "yaw": -1.2, "box": Vector3(0.26, 0.5, 0.26), "until": &"team"},
	{"model": &"mower", "at": Vector3(3.03, 0, -2.59), "yaw": PI, "box": Vector3(0.62, 0.82, 1.0)},
	# Küche in der Ecke neben dem Tor
	{"model": &"fridge", "at": Vector3(2.88, 0, 3.655), "yaw": FRONT, "box": Vector3(0.56, 0.88, 0.56)},
	{"model": &"coffee_maker", "at": Vector3(3.02, 0.88, 3.70), "yaw": FRONT - 0.15},
	{"model": &"mug", "at": Vector3(2.84, 0.88, 3.56), "yaw": 2.4, "tint": SUN},
	# Rückwand: Umzugskartons und das Katzenbett
	{"model": &"carton_closed", "at": Vector3(-0.42, 0, -3.72), "yaw": 0.05, "box": Vector3(0.50, 0.72, 0.38), "until": &"series_a"},
	{"model": &"carton_open", "at": Vector3(-0.36, 0.362, -3.60), "yaw": -0.06, "until": &"series_a"},
	{"model": &"poster_cloud", "at": Vector3(-0.52, 1.64, -3.997), "roll": -0.025, "flat": true, "until": &"series_a"},
	{"model": &"cat_box", "at": Vector3(0.62, 0.006, -3.66), "yaw": -0.10, "box": Vector3(0.60, 0.24, 0.46)},
	{"model": &"cat", "at": Vector3(0.62, 0.098, -3.66), "yaw": -0.05, "live": true, "flat": true},
	{"model": &"ceiling_sports", "at": Vector3(0.05, 2.78, -0.8), "flat": true},
	# Nach dem ersten Training: Spuren langer Nächte
	{"model": &"pizza_tower", "at": Vector3(-2.46, 0, 3.64), "yaw": 0.15, "box": Vector3(0.42, 0.38, 0.42), "from": TRAINED},
	{"model": &"can", "at": Vector3(3.24, 0.908, 1.80), "yaw": 0.2, "tint": MINT, "from": TRAINED},
	{"model": &"can", "at": Vector3(3.24, 0.908, 1.86), "yaw": 1.4, "tint": PINK, "from": TRAINED},
	{"model": &"can", "at": Vector3(3.24, 1.036, 1.83), "yaw": 0.8, "tint": VIOLET, "from": TRAINED},
	{"model": &"can", "at": Vector3(-2.02, 0.358, 1.92), "yaw": 2.0, "tint": PINK, "from": TRAINED},
	{"model": &"mug", "at": Vector3(-1.79, 0.358, 2.12), "yaw": 0.4, "tint": SKY, "from": TRAINED},
	{"model": &"can_crushed", "at": Vector3(-1.55, 0.024, 2.62), "yaw": 0.9, "tint": MINT, "from": TRAINED},
	{"model": &"can_crushed", "at": Vector3(-2.52, 0.012, 3.24), "yaw": 2.6, "tint": PINK, "from": TRAINED},
	# Nach der ersten Veröffentlichung: gerahmte Andenken neben dem Spiegel
	{"model": &"frame_news", "at": Vector3(WALL, 1.60, -2.22), "yaw": RIGHT, "flat": true, "from": &"released"},
	{"model": &"frame_euro", "at": Vector3(WALL, 1.52, -2.66), "yaw": RIGHT, "roll": 0.03, "flat": true, "from": &"released"},
	# Erste Person im Team: ein Platz zum Sitzen, Fotos, und jemand gießt
	{"model": &"beanbag", "at": Vector3(-2.12, 0.012, 2.96), "yaw": 2.6, "box": Vector3(0.56, 0.42, 0.56), "tint": MINT, "from": &"team"},
	{"model": &"polaroids", "at": Vector3(WALL, 1.92, 3.36), "yaw": RIGHT, "flat": true, "from": &"team"},
	{"model": &"plant_happy", "at": Vector3(3.17, 0, 0.98), "yaw": -1.2, "box": Vector3(0.26, 0.5, 0.26), "from": &"team"},
	# Seed-Runde: Neonschrift, Sekt, Riesenscheck
	{"model": &"neon", "at": Vector3(-1.56, 2.20, -3.997), "live": true, "flat": true, "from": &"seed"},
	{"model": &"champagne", "at": Vector3(2.72, 0.88, 3.72), "yaw": FRONT + 0.3, "from": &"seed"},
	{"model": &"cheque", "at": Vector3(WALL, 2.22, -2.58), "yaw": RIGHT, "roll": -0.02, "flat": true, "from": &"seed"},
	# Zweiter Standort: Foto der Halle
	{"model": &"frame_hall", "at": Vector3(WALL, 1.42, 3.36), "yaw": RIGHT, "flat": true, "from": &"second_site"},
	# Series A: Die Umzugskartons weichen einem Spielautomaten
	{"model": &"arcade", "at": Vector3(-0.52, 0, -3.60), "box": Vector3(0.58, 1.66, 0.68), "live": true, "from": &"series_a"},
]

## Beschriftungen: auf welchem Modell, Text, Lage in dessen Koordinaten, Schriftgröße (m), Farbe.
const TEXTS: Array[Dictionary] = [
	{"model": &"fridge", "text": "FROSTBYTE", "at": Vector3(-0.12, 0.80, 0.2690), "size": 0.024, "color": "4a4a5c"},
	{"model": &"fridge", "text": "Buy milk\nBuy GPUs\n(GPUs first)", "at": Vector3(-0.13, 0.490, 0.2670), "roll": 0.05, "size": 0.024, "color": "4a4a5c"},
	{"model": &"fridge", "text": "RENT\nfinal\nnotice\n(again)", "at": Vector3(0.045, 0.400, 0.2670), "roll": -0.06, "size": 0.026, "color": "c14f4a"},
	{"model": &"fridge", "text": "Fridge or\ntraining.\nNot both.", "at": Vector3(-0.145, 0.264, 0.2670), "roll": -0.03, "size": 0.021, "color": "4a6fd6"},
	{"model": &"mower", "text": "Landlord's\nmower.\nHands off!", "at": Vector3(0.192, 0.434, 0.0135), "yaw": 1.471, "pitch": -0.194, "roll": 0.06, "size": 0.034, "color": "4a4a5c"},
	{"model": &"carton_closed", "text": "MOM'S CHINA\n(it's cables)", "at": Vector3(-0.055, 0.165, 0.1925), "roll": 0.03, "size": 0.05, "color": "4a4a5c"},
	{"model": &"carton_open", "text": "UNPACK FIRST!", "at": Vector3(0.0, 0.045, 0.1915), "roll": -0.02, "size": 0.048, "color": "c14f4a"},
	{"model": &"cat_box", "text": "RACKLORD 4U", "at": Vector3(0.0, 0.052, 0.2315), "size": 0.038, "color": "4a4a5c"},
	{"model": &"poster_cloud", "text": "VISIT THE CLOUD\n(it's a garage)", "at": Vector3(0.0, -0.236, 0.0035), "size": 0.034, "color": "4a4a5c"},
	{"model": &"plant_sad", "text": "Day 94:\nstill alive", "at": Vector3(-0.055, 0.326, 0.0915), "roll": 0.05, "pitch": -0.08, "size": 0.021, "color": "4a4a5c"},
	{"model": &"plant_happy", "text": "Employee of\nthe month", "at": Vector3(-0.055, 0.326, 0.0915), "roll": 0.05, "pitch": -0.08, "size": 0.020, "color": "4a4a5c"},
	{"model": &"frame_euro", "text": "Our first euro", "at": Vector3(0.0, -0.086, 0.0140), "size": 0.017, "color": "4a4a5c"},
	{"model": &"frame_news", "text": "THE DAILY GIGAWATT", "at": Vector3(0.0, 0.198, 0.0125), "size": 0.030, "color": "4a4a5c"},
	{"model": &"frame_news", "text": "GARAGE TEACHES\nCOMPUTER TO TALK", "at": Vector3(0.0, 0.123, 0.0125), "size": 0.034, "color": "4a4a5c"},
	{"model": &"cheque", "text": "VERY SERIOUS VENTURES", "at": Vector3(0.0, 0.196, 0.0275), "size": 0.045, "color": "fbf8f0"},
	{"model": &"cheque", "text": "{company}", "at": Vector3(-0.13, 0.068, 0.0275), "size": 0.060, "color": "4a6fd6"},
	{"model": &"cheque", "text": "one garage, slightly used", "at": Vector3(-0.13, -0.036, 0.0275), "size": 0.045, "color": "4a6fd6"},
	{"model": &"cheque", "text": "{seed}", "at": Vector3(0.395, 0.050, 0.0290), "size": 0.050, "color": "4a4a5c"},
	{"model": &"arcade", "text": "TENSOR INVADERS", "at": Vector3(0.0, 1.549, 0.2205), "pitch": 0.084, "size": 0.052, "color": "33344a"},
]


## Welche Meilensteine erreicht sind. Liest nur ab; der Stand kommt bei Gästen vom Host.
static func flags(sim: GameSim) -> Dictionary:
	if sim == null:
		return {}
	var f := sim.milestone_flags()
	f[TRAINED] = sim.training != null or bool(f.get(&"released", false))
	return f


static func is_shown(piece: Dictionary, reached: Dictionary) -> bool:
	return is_stage_shown(piece.get("from", ALWAYS), piece.get("until", ALWAYS), reached)


## until = ALWAYS heißt: bleibt für immer.
static func is_stage_shown(from: StringName, until: StringName, reached: Dictionary) -> bool:
	if from != ALWAYS and not reached.get(from, false):
		return false
	return until == ALWAYS or not reached.get(until, false)


static func pose(piece: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(piece.get("pitch", 0.0), piece.get("yaw", 0.0), piece.get("roll", 0.0))), piece.at)


## Belegte Fläche der Kollision auf dem Boden (x, z); leer, wenn das Stück niemandem im Weg steht.
static func footprint(piece: Dictionary) -> Rect2:
	var size: Vector3 = piece.get("box", Vector3.ZERO)
	if size == Vector3.ZERO:
		return Rect2()
	var box := pose(piece) * AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
