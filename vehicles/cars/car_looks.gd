class_name CarLooks
extends RefCounted
## Fahrzeugtypen und Lacke ohne Szene: welche es gibt und wie ein Auto mit einem Seed aussieht.
## Gleicher Typ und gleicher Seed ergeben überall dasselbe Auto; übers Netz gehen nur diese beiden.

const CAR_DIR := "res://data/cars/"
const PAINT_DIR := "res://data/paints/"
const SEEDS := 65536                 ## der Seed reist als u16
const HAT_CHANCE := 0.3
const TRIES := 24
const RIM_WHITE := Color("eeebe6")
const ODD_CHANCE := 0.07             ## eine Tür oder Haube vom Schrottplatz
const DENT_CHANCE := 0.16
const STICKER_CHANCE := 0.3
## Grundierung, Rostschutz und Teile anderer Autos
const ODD_COLORS: Array[Color] = [Color("8c8f94"), Color("7a3f33"), Color("3b3a4a"), Color("d9a23f"), Color("e6e1d6")]
## Aufkleber am Heck: gehören zum Auto wie ein Firmenname und werden nicht übersetzt
const STICKERS: Array[String] = ["I BRAKE FOR BLOBS", "MY OTHER CAR IS A GPU", "BLOB ON BOARD", "404: BUMPER NOT FOUND",
	"HONK IF YOU'RE CACHED", "ASK ME ABOUT MY UPTIME", "POWERED BY 3 HAMSTERS", "NO TOOLS LEFT OVERNIGHT", "RUNS ON VIBES",
	"HOW'S MY LATENCY?", "STUDENT DRIVER. SINCE 1998", "CLOUD FREE DIET", "OVERCLOCKED", "WASH ME. NO, DON'T", "PROUD PARENT OF 8 CORES"]

static var _cars: Array[CarData] = []
static var _paints := {}             ## id → PaintData
static var _looks := {}              ## Vector2i(Typ, Seed) → CarLook


## Alle Typen; der Index ist ihre Nummer im Netzpaket.
static func cars() -> Array[CarData]:
	if _cars.is_empty():
		for f in ResourceLoader.list_directory(CAR_DIR):
			if f.ends_with(".tres"):
				var c := load(CAR_DIR + f) as CarData
				if c:
					_cars.append(c)
		_cars.sort_custom(func(a: CarData, b: CarData) -> bool: return a.order < b.order)
	return _cars


static func car(index: int) -> CarData:
	return cars()[index]


static func paint(id: StringName) -> PaintData:
	if _paints.is_empty():
		for f in ResourceLoader.list_directory(PAINT_DIR):
			if f.ends_with(".tres"):
				var p := load(PAINT_DIR + f) as PaintData
				if p:
					_paints[p.id] = p
	return _paints.get(id)


## Aussehen zu Typ und Seed.
static func look(index: int, look_seed: int) -> CarLook:
	var k := Vector2i(index, look_seed)
	if not _looks.has(k):
		if _looks.size() > 512:
			_looks.clear()
		_looks[k] = _roll(car(index), index, look_seed)
	return _looks[k]


static func _roll(c: CarData, index: int, look_seed: int) -> CarLook:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(index * 7919 + 17, look_seed))
	var options: Array[PaintData] = []
	var weights := PackedFloat32Array()
	for id in c.paints:
		options.append(paint(id))
		weights.append(options.back().weight)
	var p := options[weighted(rng, weights)]
	var l := CarLook.new()
	l.paint = p.id
	l.pattern = p.pattern
	l.main = _one(rng, p.mains, Color.WHITE)
	l.second = _one(rng, p.seconds, l.main)
	l.accent = _one(rng, p.accents, Palette.VAN_TRIM)
	l.gloss = p.gloss[rng.randi() % p.gloss.size()]
	var rims := p.rims if not p.rims.is_empty() else c.rims
	l.rim = rims[rng.randi() % rims.size()]
	l.rim_color = _one(rng, p.rim_colors, RIM_WHITE)
	l.extras = _extras(rng, c, p)
	l.side_text = p.side_text
	l.front_text = p.front_text if p.greetings.is_empty() else p.greetings[rng.randi() % p.greetings.size()]
	l.rear_text = p.farewells[rng.randi() % p.farewells.size()] if not p.farewells.is_empty() else ""
	l.roof_text = p.roof_text
	l.text_color = p.text_color
	_age(rng, c, p, l)
	l.driver_color = rng.randi() % Palette.BLOBS.size()
	if rng.randf() < HAT_CHANCE:
		var hats := Wardrobe.all()
		l.driver_hat = hats[rng.randi() % hats.size()].id
	return l


## Zubehör auswürfeln; je Platz (Dach, Ladefläche …) trägt ein Auto höchstens ein Teil.
static func _extras(rng: RandomNumberGenerator, c: CarData, p: PaintData) -> int:
	var bits := 0
	var taken := {0.0: false}
	var names := c.extras.keys()
	for i in names.size():
		if names[i] in p.wears:
			bits |= 1 << i
			taken[c.extras[names[i]].y] = true
	for i in names.size():
		var odds := c.extras[names[i]]
		var hit := rng.randf() < odds.x
		if hit and (odds.y == 0.0 or not taken.has(odds.y)):
			bits |= 1 << i
			taken[odds.y] = true
	return bits


## Gebrauchsspuren: Schmutz haben fast alle, Beulen und fremde Türen nur wenige.
static func _age(rng: RandomNumberGenerator, c: CarData, p: PaintData, l: CarLook) -> void:
	var worn := 1.0 - p.care
	l.scatter = rng.randf()
	l.dirt = clampf(c.dirt * rng.randf_range(0.15, 1.9), 0.0, 1.0) * worn
	var dented := rng.randf() < DENT_CHANCE
	l.dent = rng.randf_range(0.5, 1.0) if dented and worn > 0.0 else 0.0
	var odd := rng.randf() < ODD_CHANCE
	var zone := rng.randi_range(1, CarPaint.PANELS.size())
	var from := rng.randi() % ODD_COLORS.size()
	if odd and worn > 0.0:
		l.odd_panel = zone
		l.odd_color = ODD_COLORS[from]
	var glued := rng.randf() < STICKER_CHANCE
	var text := STICKERS[rng.randi() % STICKERS.size()]
	l.sticker = text if glued and worn > 0.0 and c.sticker != Vector4.ZERO else ""


static func _one(rng: RandomNumberGenerator, from: PackedColorArray, fallback: Color) -> Color:
	return from[rng.randi() % from.size()] if not from.is_empty() else fallback


## Index nach Gewicht (−1, wenn alle Gewichte 0 sind).
static func weighted(rng: RandomNumberGenerator, weights: PackedFloat32Array) -> int:
	var sum := 0.0
	for w in weights:
		sum += w
	if sum <= 0.0:
		return -1
	var r := rng.randf() * sum
	for i in weights.size():
		r -= weights[i]
		if r < 0.0:
			return i
	return weights.size() - 1


## Typ für eine Straße dieser Breite zu dieser Uhrzeit. recent: zuletzt gewählte Typen, der letzte
## kommt seltener dran; driving: Typ → wie viele davon schon unterwegs sind.
static func pick_car(rng: RandomNumberGenerator, road_width: float, hour := 12.0, recent: Array = [], driving := {}) -> int:
	var weights := PackedFloat32Array()
	for i in cars().size():
		var c := car(i)
		var w := c.frequency_at(hour) if road_width >= c.min_road_width else 0.0
		if c.most > 0 and driving.get(i, 0) >= c.most:
			w = 0.0
		if not recent.is_empty() and recent.back() == i:
			w *= 0.35
		weights.append(w)
	return weighted(rng, weights)


## Seed, dessen Lack nicht aussieht wie einer der zuletzt vergebenen (recent: CarLook.key()).
static func pick_seed(rng: RandomNumberGenerator, index: int, recent: Array = []) -> int:
	var s := 0
	for _i in TRIES:
		s = rng.randi() % SEEDS
		if not look(index, s).key() in recent:
			break
	return s


## Verschiedene Lackierungen eines Typs: Farbkombinationen aller erlaubten Lacke.
static func variants(index: int) -> int:
	var n := 0
	for id in car(index).paints:
		n += paint(id).combinations()
	return n
