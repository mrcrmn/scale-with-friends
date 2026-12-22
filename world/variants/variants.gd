class_name Variants
extends RefCounted
## Sucht für einen Gegenstand Ausführung, Farbe und Größe aus, damit in der Welt nichts gestempelt
## wirkt. Ohne Nodes und ohne Zufall von außen: Die Wahl folgt nur aus Platz, Seed, Umgebung und den
## Nachbarn, die schon stehen. Host und Gast sehen also dasselbe, und Planer, die einen Gegenstand neu
## einkleiden, verschieben ihre eigene Zufallsreihe nicht.
##
## Eine neue Variante braucht nur ein Modell (tools/blender/build_variants.py) und einen Eintrag in
## data/variants/<familie>.tres.
##
##     var variants := Variants.new(SEED)
##     variants.dress(eintrag, &"bench", Variants.place_at(layout, p))    # setzt piece, color, scale

const DIR := "res://data/variants/"
## Umgebungen, die eine andere vertreten, wenn eine Familie für sie nichts Eigenes hat
const KIN := {&"altstadt": &"wohngebiet", &"hang_1": &"wohngebiet", &"hang_2": &"wohngebiet", &"ufer": &"land", &"wald": &"land"}
const CLOSE := 0.5               ## in diesem Teil der Reichweite ist dieselbe Form tabu, danach wird sie wieder häufiger

static var _families := {}       ## id → VariantFamily, einmal geladen, danach nur gelesen (auch im Thread)

var _seed := 0
var _placed := {}                ## Familie → {Zelle → Array[[x, z, Form, Farbe]]}
var _weights := {}               ## Familie → {[Umgebung, Gebiet] → PackedFloat32Array}


func _init(seed_value := 0) -> void:
	_seed = seed_value


static func family(id: StringName) -> VariantFamily:
	if _families.is_empty():
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				var fam := load(DIR + f) as VariantFamily
				_families[fam.id] = fam
	return _families.get(id)


static func ids() -> Array:
	family(&"")
	return _families.keys()


## Umgebung an einem Punkt: Name der bebauten Fläche, sonst Wüste, Gebirge oder offenes Land.
static func place_at(layout: ValleyLayout, p: Vector2) -> StringName:
	var zone := layout.flat_at(p.x, p.y)
	if zone != &"":
		return zone
	if layout.desert_weight(p.x, p.y) > 0.5:
		return &"wueste"
	return &"gebirge" if NaturePlan.edge_of(p) < ValleyLayout.BORDER * 0.85 else &"land"


## Kleidet einen Eintrag ein (siehe Instances): setzt „piece“, „color“ und „form“, passt „scale“ an und
## merkt sich in „kind“, was es ist.
## Ohne Farbreihe in den Daten bleibt die Farbe des Eintrags.
func dress(it: Dictionary, id: StringName, place := &"") -> Dictionary:
	var origin: Vector3 = it.xf.origin if it.has("xf") else it.pos
	var got := pick(id, Vector2(origin.x, origin.z), place)
	if got.is_empty():
		return it
	it.kind = it.get("kind", id)
	it.form = got.form
	it.piece = got.form.piece
	it.color = _shaded(got.get("color", it.color), got.shade)
	if it.has("scale"):
		it.scale = float(it.scale) * float(got.size)
	return it


## Dasselbe für Deko-Modelle (IndustryPlan, GardenPlan): „model“ bleibt das Vorbild, denn Maße, Kollision
## und Umkippen gehören ihm; gezeichnet wird „look“ aus „look_file“. key = Name der Farbe im Eintrag.
func disguise(it: Dictionary, key: String, place := &"", loaded := false) -> void:
	var got := pick(it.model, Vector2(it.xf.origin.x, it.xf.origin.z), place, loaded)
	if got.is_empty():
		return
	it.form = got.form
	it.look = got.form.piece
	if got.form.file != "":
		it.look_file = got.form.file
	it[key] = _shaded(got.get("color", it[key]), got.shade)


## Wählt eine Ausführung und merkt sich, was hier steht: {"form", "size", "shade" (Helligkeit)} und, wenn
## es eine Farbreihe gibt, "color". Leer, wenn es die Familie nicht gibt oder sie hier nichts anbietet.
## loaded = darauf steht noch etwas, offene Kisten scheiden also aus.
func pick(id: StringName, at: Vector2, place := &"", loaded := false) -> Dictionary:
	var fam := family(id)
	if fam == null:
		return {}
	var open := _weights_of(fam, place, at)
	var weights := open.duplicate()
	var count := weights.size()
	var nearest := PackedFloat32Array()        # Abstand zum nächsten Nachbarn gleicher Form, Anteil der Reichweite
	nearest.resize(count)
	nearest.fill(1.0)
	var around := _around(id, at, fam.near)
	for n: Array in around:
		nearest[n[2]] = minf(nearest[n[2]], n[4])
	var sum := 0.0
	for i in count:
		if loaded and fam.forms[i].open_top:
			weights[i] = 0.0
			nearest[i] = -1.0
		elif nearest[i] < 1.0 and not fam.forms[i].common:
			weights[i] *= clampf((nearest[i] - CLOSE) / (1.0 - CLOSE), 0.0, 1.0)
		sum += weights[i]
	var chosen := -1
	if sum > 0.0:
		var roll := _roll(at, 1) * sum
		for i in count:
			if weights[i] > 0.0:
				chosen = i
				roll -= weights[i]
				if roll < 0.0:
					break
	else:
		# Alles steht schon dicht daneben: die Form, deren Zwilling am weitesten weg ist
		for i in count:
			if open[i] > 0.0 and (chosen < 0 or nearest[i] > nearest[chosen]):
				chosen = i
	if chosen < 0:
		return {}
	var form := fam.forms[chosen]
	var out := {"form": form, "size": lerpf(form.size.x, form.size.y, _roll(at, 2)), "shade": 1.0 + fam.tone * (_roll(at, 4) * 2.0 - 1.0)}
	var row := form.colors if not form.colors.is_empty() else colors_of(fam, place)
	var tint := -1
	if not row.is_empty():
		tint = _color(at, chosen, row, around)
		out.color = row[tint]
	_remember(id, at, fam.near, chosen, tint)
	return out


static func _shaded(c: Color, shade: float) -> Color:
	return c if shade == 1.0 else Color.from_hsv(c.h, c.s, minf(c.v * shade, 1.0), c.a)


## Farbreihe der Familie für eine Umgebung.
static func colors_of(fam: VariantFamily, place: StringName) -> PackedColorArray:
	for key: StringName in [place, KIN.get(place, &""), &""]:
		if fam.colors.has(key):
			return fam.colors[key]
	return PackedColorArray()


## Häufigkeit einer Form in einer Umgebung.
static func weight_of(form: VariantForm, place: StringName) -> float:
	if form.places.has(place):
		return form.weight * form.places[place]
	var kin: StringName = KIN.get(place, &"")
	return form.weight * float(form.places.get(kin, form.elsewhere))


func _weights_of(fam: VariantFamily, place: StringName, at: Vector2) -> PackedFloat32Array:
	if not _weights.has(fam.id):
		_weights[fam.id] = {}
	var by_place: Dictionary = _weights[fam.id]
	var region := Vector2i((at / fam.region).floor()) if fam.variety > 0 else Vector2i.ZERO
	var key := [place, region]
	if not by_place.has(key):
		var list := PackedFloat32Array()
		for f in fam.forms:
			list.append(weight_of(f, place))
		if fam.variety > 0:
			_narrow(list, region, fam.variety)
		by_place[key] = list
	return by_place[key]


## Lässt je Gebiet nur einen Teil der Formen übrig; häufige bleiben eher.
func _narrow(list: PackedFloat32Array, region: Vector2i, variety: int) -> void:
	var order := []
	for i in list.size():
		if list[i] > 0.0:
			var u := (float(hash(Vector4i(region.x, region.y, _seed, i + 10)) & 0xFFFFF) + 1.0) / 1048577.0
			order.append([-log(u) / list[i], i])
	order.sort()
	for k in range(variety, order.size()):
		list[order[k][1]] = 0.0


## Farbe: nicht die eines Nachbarn, am wenigsten die eines Nachbarn gleicher Form.
func _color(at: Vector2, form: int, row: PackedColorArray, around: Array) -> int:
	var first := int(_roll(at, 3) * row.size()) % row.size()
	var best := first
	var best_cost := INF
	for k in row.size():
		var i := (first + k) % row.size()
		var cost := 0.0
		for n: Array in around:
			if n[3] >= 0 and n[3] < row.size() and row[n[3]] == row[i]:
				cost += (1.0 - float(n[4])) * (4.0 if n[2] == form else 1.0)
		if cost < best_cost:
			best = i
			best_cost = cost
			if cost == 0.0:
				break
	return best


## Was in Reichweite steht: [x, z, Form, Farbe, Abstand als Anteil der Reichweite].
func _around(id: StringName, at: Vector2, near: float) -> Array:
	var out := []
	var cells: Dictionary = _placed.get(id, {})
	if cells.is_empty() or near <= 0.0:
		return out
	var home := Vector2i((at / near).floor())
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for n: Array in cells.get(home + Vector2i(dx, dz), []):
				var d := at.distance_to(Vector2(n[0], n[1])) / near
				if d < 1.0:
					out.append([n[0], n[1], n[2], n[3], d])
	return out


func _remember(id: StringName, at: Vector2, near: float, form: int, color: int) -> void:
	if near <= 0.0:
		return
	if not _placed.has(id):
		_placed[id] = {}
	var cells: Dictionary = _placed[id]
	var key := Vector2i((at / near).floor())
	if not cells.has(key):
		cells[key] = []
	cells[key].append([at.x, at.y, form, color])


## Fester „Würfel“ von 0 bis 1 für einen Platz (auf 5 cm gerastert); salt trennt die Fragen.
func _roll(at: Vector2, salt: int) -> float:
	return float(hash(Vector4i(roundi(at.x * 20.0), roundi(at.y * 20.0), _seed, salt)) & 0xFFFFF) / 1048576.0
