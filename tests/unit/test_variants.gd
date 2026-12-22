extends GutTest
## Varianten: Jeder Gegenstand sieht anders aus als sein Nachbar, bei Host und Gast gleich, passt zu
## seiner Umgebung und nimmt nicht mehr Platz ein als sein Vorbild.

const PROPS := "variants_props.glb"
## Dreiecke je Modell aus variants.glb nach dem, wie oft es in der Welt steht
const BUDGET := {"grass": 90, "flower": 100, "mushroom": 100, "reed": 200, "stump": 450, "tree": 850, "bush": 420, "rock": 650,
	"cactus": 950, "hedge": 420, "fence": 700, "path": 300, "manhole": 300, "delineator": 200, "guardrail": 450}
const BUDGET_REST := 1100

var layout: ValleyLayout
var town: TownPlan
var nature: NaturePlan
var street: StreetPlan
var industry: IndustryPlan
var gardens: GardenPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	nature = NaturePlan.new(layout, town)
	street = StreetPlan.new(town)
	var spots := DecorSpots.new(town, nature, street)
	gardens = GardenPlan.new(spots)
	gardens.publish()
	industry = IndustryPlan.new(spots)


func _family(forms: Array, near := 10.0) -> VariantFamily:
	var fam := VariantFamily.new()
	fam.id = &"_probe"
	fam.near = near
	for f: Array in forms:
		var form := VariantForm.new()
		form.piece = f[0]
		form.weight = f[1]
		fam.forms.append(form)
	Variants.ids()
	Variants._families[fam.id] = fam
	return fam


func after_each() -> void:
	Variants._families.erase(&"_probe")


# --- Auswahl ------------------------------------------------------------------------------------

func test_nachbarn_sind_verschieden() -> void:
	_family([[&"a", 1.0], [&"b", 1.0], [&"c", 1.0], [&"d", 1.0]])
	var variants := Variants.new(3)
	var last := &""
	for i in 200:
		var got: StringName = variants.pick(&"_probe", Vector2(i * 4.0, 7.0)).form.piece
		assert_ne(got, last, "Stück %d sieht aus wie sein Nachbar" % i)
		last = got


func test_gleicher_platz_gleiche_wahl() -> void:
	_family([[&"a", 1.0], [&"b", 2.0], [&"c", 1.0]])
	var one := Variants.new(9)
	var two := Variants.new(9)
	var other := Variants.new(10)
	var differs := 0
	for i in 60:
		var p := Vector2(i * 30.0, i * -11.0)
		var got: StringName = one.pick(&"_probe", p).form.piece
		assert_eq(two.pick(&"_probe", p).form.piece, got)
		differs += int(other.pick(&"_probe", p).form.piece != got)
	assert_gt(differs, 10, "ein anderer Seed mischt neu")


func test_haeufigkeit_folgt_den_gewichten() -> void:
	_family([[&"oft", 4.0], [&"selten", 1.0]])
	var variants := Variants.new(1)
	var often := 0
	for i in 1000:
		often += int(variants.pick(&"_probe", Vector2(i * 50.0, 0)).form.piece == &"oft")
	assert_between(often, 740, 860)


func test_umgebung_entscheidet_mit() -> void:
	var fam := _family([[&"ueberall", 1.0], [&"nur_im_wald", 1.0]])
	fam.forms[1].places = {&"wald": 1.0}
	fam.forms[1].elsewhere = 0.0
	var variants := Variants.new(1)
	var in_wood := 0
	for i in 100:
		assert_eq(variants.pick(&"_probe", Vector2(i * 50.0, 0), &"hafen").form.piece, &"ueberall")
		in_wood += int(variants.pick(&"_probe", Vector2(i * 50.0, 500), &"wald").form.piece == &"nur_im_wald")
	assert_between(in_wood, 30, 70)
	# Neue Karten bringen neue Viertel mit; sie erben von einem verwandten
	fam.colors = {&"": PackedColorArray([Color.RED]), &"wohngebiet": PackedColorArray([Color.BLUE])}
	assert_eq(Variants.colors_of(fam, &"altstadt")[0], Color.BLUE)
	assert_eq(Variants.colors_of(fam, &"hafen")[0], Color.RED)


func test_unter_einem_stapel_steht_nichts_offenes() -> void:
	var fam := _family([[&"zu", 1.0], [&"offen", 20.0]], 3.0)
	fam.forms[1].open_top = true
	var variants := Variants.new(1)
	for i in 30:
		assert_eq(variants.pick(&"_probe", Vector2(i, 0), &"", true).form.piece, &"zu")


func test_je_gebiet_nur_wenige_formen() -> void:
	var fam := _family([[&"a", 1.0], [&"b", 1.0], [&"c", 1.0], [&"d", 1.0], [&"e", 1.0], [&"f", 1.0]])
	fam.region = 100.0
	fam.variety = 3
	var variants := Variants.new(4)
	var everywhere := {}
	for region in 12:
		var seen := {}
		for i in 80:
			seen[variants.pick(&"_probe", Vector2(region * 100.0 + 1.0 + i, 40.0)).form.piece] = true
		assert_eq(seen.size(), 3)
		everywhere.merge(seen)
	assert_eq(everywhere.size(), 6, "über die Karte verteilt kommt jede Form vor")


# --- Daten und Modelle ----------------------------------------------------------------------------

func test_jede_variante_hat_ihr_modell() -> void:
	assert_gt(Variants.ids().size(), 40)
	var used := {}
	for id: StringName in Variants.ids():
		var fam := Variants.family(id)
		assert_eq(fam.resource_path.get_file(), "%s.tres" % id, "Datei heißt wie die Familie")
		var open := 0.0
		for f in fam.forms:
			used[f.piece] = true
			if f.file != "":
				assert_true(ModelShelf.has(f.file, f.piece), "%s fehlt in %s" % [f.piece, f.file])
			elif not (IndustryPlan.SIZES.has(id) or GardenPlan.SIZE.has(id) or id in [&"bollard", &"gull", &"flower_box"]):
				assert_not_null(Kit.mesh(f.piece), "%s fehlt im Bausatz" % f.piece)
			for extra: StringName in [f.far, f.tail]:
				if extra != &"":
					used[extra] = true
					assert_not_null(Kit.mesh(extra), "%s fehlt im Bausatz" % extra)
			open += f.weight * f.elsewhere
		assert_gt(open, 0.0, "%s bietet überall etwas an" % id)
	# Und kein Modell liegt ungenutzt herum
	for file: String in ["variants.glb", PROPS]:
		for piece: StringName in ModelShelf.names(file):
			assert_true(used.has(piece), "%s aus %s kommt in keiner Familie vor" % [piece, file])


func test_dreiecke_im_budget() -> void:
	for piece: StringName in ModelShelf.names("variants.glb"):
		var mesh := Kit.mesh(piece)
		var most := BUDGET_REST
		for start: String in BUDGET:
			if String(piece).begins_with(start):
				most = BUDGET[start]
		assert_lt(mesh.get_faces().size() / 3, most, "%s" % piece)
		assert_eq(mesh.get_surface_count(), 1, "%s braucht nur einen Draw Call" % piece)
		assert_between(mesh.get_aabb().position.y, -0.8, 0.12, "%s steht am Boden" % piece)
	for piece: StringName in ModelShelf.names(PROPS):
		var node := ModelShelf.take(PROPS, piece)
		assert_lt(node.mesh.get_faces().size() / 3, 2800, "%s" % piece)
		node.free()


func test_varianten_bleiben_auf_der_grundflaeche() -> void:
	for id: StringName in Variants.ids():
		var room := Rect2()
		if IndustryPlan.SIZES.has(id):
			var size: Vector3 = IndustryPlan.SIZES[id]
			room = Rect2(-size.x * 0.5, -size.z * 0.5, size.x, size.z)
		elif GardenPlan.SIZE.has(id):
			room = GardenPlan.SIZE[id]
		else:
			continue
		for f in Variants.family(id).forms:
			if f.file == "":
				continue
			var node := ModelShelf.take(f.file, f.piece)
			var box := node.mesh.get_aabb()
			node.free()
			assert_true(room.grow(0.16).encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)),
				"%s braucht mehr Platz als %s: %s" % [f.piece, id, box])
			assert_between(box.position.y, -0.25, 0.03, "%s steht am Boden" % f.piece)


# --- Welt -------------------------------------------------------------------------------------------

## Anteil der Stücke, neben denen (Abstand dist) ein gleiches in gleicher Farbe steht.
func _clones(items: Array, look: Callable, dist: float) -> float:
	var cells := {}
	for i in items.size():
		var o: Vector3 = Instances.place(items[i]).origin
		var key := Vector2i(floori(o.x / dist), floori(o.z / dist))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	var twins := 0
	for key: Vector2i in cells:
		for i: int in cells[key]:
			var o: Vector3 = Instances.place(items[i]).origin
			var found := false
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for k: int in cells.get(key + Vector2i(dx, dz), []):
						if k != i and look.call(items[k]) == look.call(items[i]) and o.distance_to(Instances.place(items[k]).origin) < dist:
							found = true
			twins += int(found)
	return float(twins) / maxi(items.size(), 1)


func test_im_wald_gleicht_kein_baum_dem_naechsten() -> void:
	# Farbton und Sättigung; die Helligkeit schwankt ohnehin von Stück zu Stück
	var look := func(it: Dictionary) -> Array: return [it.piece, snappedf(it.color.h, 0.01), snappedf(it.color.s, 0.02)]
	for kind: StringName in [&"tree_round", &"tree_pine", &"bush", &"rock", &"reed", &"cactus"]:
		var share := _clones(nature.of_kind(kind), look, 2.5 if kind == &"reed" else 10.0)
		gut.p("%s: %.1f %% mit Zwilling" % [kind, share * 100.0])
		assert_lt(share, 0.04, "%s" % kind)


func test_gaerten_und_hallen_ohne_zwillinge() -> void:
	var look := func(it: Dictionary) -> Array: return [it.get("look", it.model), it.get("tint", it.get("color"))]
	for model: StringName in [&"drum", &"cable_drum", &"pallet_stack", &"wood_crate"]:
		var list := industry.items.filter(func(it: Dictionary) -> bool: return it.model == model)
		assert_lt(_clones(list, look, 2.0), 0.35, "%s" % model)
	var pieces := []
	for g in gardens.gardens:
		pieces.append_array(g.pieces.filter(func(p: Dictionary) -> bool: return p.model in [&"gnome", &"flamingo", &"stone_lantern", &"flower_bed", &"veg_bed"]))
	assert_gt(pieces.size(), 30)
	assert_lt(_clones(pieces, look, 5.0), 0.1, "Gartenfiguren")


func test_zaun_hat_je_garten_einen_stil() -> void:
	var styles := {}
	for it in street.of_piece(&"fence"):
		var style := &""
		for id: StringName in [&"fence", &"fence_board", &"fence_rail", &"fence_wire"]:
			if Variants.family(id).form(it.piece):
				style = id
		assert_ne(style, &"")
		assert_eq(styles.get_or_add(it.garden, [style, it.color]), [style, it.color], "ein Garten, ein Zaun")
	var kinds := {}
	for look: Array in styles.values():
		kinds[look[0]] = true
	assert_gt(kinds.size(), 2, "im Viertel stehen verschiedene Zäune")


func test_laternen_leuchten_an_ihrem_glas() -> void:
	var lamps := street.of_piece(&"lamp")
	assert_eq(lamps.size(), street.lamps.size())
	for i in lamps.size():
		var box := Transform3D(Basis(Vector3.UP, lamps[i].yaw), lamps[i].pos) * Kit.mesh(lamps[i].piece).get_aabb()
		assert_true(box.grow(0.35).has_point(street.lamps[i]), "%s" % lamps[i].piece)


func test_stapel_stehen_auf_festem() -> void:
	for it in industry.items:
		if not it.has("form") or not it.form.open_top:
			continue
		for other in industry.items:
			if other.cluster == it.cluster:
				var d: Vector3 = other.xf.origin - it.xf.origin
				assert_false(d.y > 0.3 and Vector2(d.x, d.z).length() < 0.8, "%s steht auf %s" % [other.model, it.look])


func test_reproduzierbar() -> void:
	assert_eq(NaturePlan.new(layout, town).items, nature.items)
	var meadow := MeadowPlan.new(nature, street.ground)
	var cell := MeadowPlan.cell_of(60, 80)
	var first := meadow.items(cell)
	meadow.items(cell + Vector2i.RIGHT)
	assert_eq(meadow.items(cell), first, "egal, welches Feld vorher dran war")
