extends GutTest
## Umspannwerk: Der Zaun ist ringsum geschlossen, die Einfahrt bleibt frei, alle Modelle sind da.

const MODELS: Array[StringName] = [&"sub_fence", &"sub_post", &"sub_gate", &"sub_warning", &"sub_board", &"sub_lines", &"sub_nest", &"sub_lunch"]

var _town: TownPlan


func before_all() -> void:
	_town = TownPlan.new(ValleyLayout.new())


func _lot() -> Dictionary:
	for lot in _town.lots:
		if lot.kind == &"substation":
			return lot
	return {}


func test_modelle_sind_da() -> void:
	for model in MODELS:
		assert_true(ModelShelf.has("substation.glb", model), "Modell %s fehlt" % model)


func test_zaun_ist_geschlossen_bis_auf_die_einfahrt() -> void:
	var size := Vector2(_lot().size)
	var list := SubstationDecor.fields(size)
	var around := (size.x + size.y) * 2.0
	assert_almost_eq(list.size() * SubstationDecor.FIELD, around - SubstationDecor.GATE * 2.0, 0.01)
	# Jedes Feld setzt am Ende des vorigen an: jeder Zaunpunkt außer den Torkanten kommt zweimal vor
	var ends := {}
	for xf in list:
		for x: float in [-1.5, 1.5]:
			var p := (xf * Vector3(x, 0, 0)).snapped(Vector3.ONE * 0.01)
			ends[Vector2(p.x, p.z)] = int(ends.get(Vector2(p.x, p.z), 0)) + 1
	var open := ends.keys().filter(func(p: Vector2) -> bool: return ends[p] == 1)
	assert_eq(open.size(), 2, "nur die zwei Torkanten sind offen")
	for p: Vector2 in open:
		assert_almost_eq(absf(p.x), SubstationDecor.GATE, 0.02)
		assert_almost_eq(p.y, size.y * 0.5, 0.02)


func test_stacheldraht_zeigt_nach_aussen() -> void:
	for xf in SubstationDecor.fields(_lot().size):
		assert_gt((xf * Vector3(0, 0, -1)).length(), xf.origin.length())


func test_saeulen_passen_auf_das_grundstueck() -> void:
	var size := Vector2(_lot().size)
	for i in SubstationDecor.COLUMNS:
		assert_lt(absf(SubstationDecor.column(size, i).x) + 3.0, size.x * 0.5)


## Kollision steht dort, wo das Gerüst im Modell auf dem Boden steht, und nirgends sonst.
func test_kollision_an_allen_fuessen_des_geruests() -> void:
	var touched := {}
	for v in _low_points(&"sub_lines", 0.15):
		var near := SubstationDecor.GANTRY_FEET.filter(func(f: Vector3) -> bool: return Vector2(f.x - v.x, f.z - v.z).length() < 0.45)
		assert_eq(near.size(), 1, "Fuß bei %s ohne Kollision" % v)
		if not near.is_empty():
			touched[near[0]] = true
	assert_eq(touched.size(), SubstationDecor.GANTRY_FEET.size())


## Alle Ecken eines Modells unterhalb dieser Höhe.
func _low_points(id: StringName, height: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var model := ModelShelf.take("substation.glb", id)
	for mi: MeshInstance3D in ModelLib.meshes(model):
		for v in mi.mesh.get_faces():
			var p: Vector3 = mi.transform * v
			if p.y < height:
				out.append(p)
	model.free()
	return out
