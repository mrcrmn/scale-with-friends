extends GutTest
## Modelle der Grafikkarten und ihrer Kartons (assets/models/gpus.glb).

const GAMING: Array[StringName] = [&"gpu_blitzbyte", &"gpu_hodler", &"gpu_verdia_lite", &"gpu_verdia_tri"]
const ENTERPRISE: Array[StringName] = [&"gpu_obelisk", &"gpu_intern", &"gpu_monolith", &"gpu_ziggurat", &"gpu_leviathan", &"gpu_golden_calf"]
const CARDS: Array[StringName] = GAMING + ENTERPRISE


func test_karten_und_kartons_laden_im_budget() -> void:
	for id in CARDS:
		_check(id, 4000)
		var crate := Deliveries.crate_for(id)
		assert_ne(crate, id, "%s hat einen eigenen Karton" % id)
		_check(crate, 1500)


## Die T40 gibt das Maß vor: Jede Karte passt in jeden Platz des Servers und in ihren Karton.
func test_karten_passen_in_server_und_karton() -> void:
	var t40 := ItemDB.get_item(&"gpu_verdia")
	for id in CARDS:
		var card := ItemDB.get_item(id)
		var crate := ItemDB.get_item(Deliveries.crate_for(id))
		for axis in 3:
			assert_lte(card.size[axis], t40.size[axis], "%s passt in den Server" % id)
			assert_lt(card.size[axis], crate.size[axis], "%s passt in den Karton" % id)


func test_jede_karte_ist_eigenstaendig() -> void:
	var colors := {}
	var texts := {}
	for id: StringName in CARDS + ([&"gpu_verdia"] as Array[StringName]):
		var card := ItemDB.get_item(id)
		colors[card.color.to_html()] = true
		texts[card.description] = true
		assert_ne(card.description, "")
	assert_eq(colors.size(), CARDS.size() + 1, "eigene Farbe")
	assert_eq(texts.size(), CARDS.size() + 1, "eigener Text")


## Rechenzentrumskarten leuchten nicht: nur die Status-LED, und die bleibt winzig.
func test_enterprise_leuchtet_nur_mit_der_status_led() -> void:
	for id in ENTERPRISE:
		var glowing := 0.0
		var model: Node3D = autofree(ModelShelf.take("gpus.glb", id))
		for mi in ModelLib.meshes(model):
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s) as BaseMaterial3D
				if m and m.emission_enabled:
					glowing += _area(mi.mesh, s)
		assert_lt(glowing, 0.00005, "%s: höchstens 0,5 cm² Licht" % id)


## Hotbar und Shop zeigen die beiden Klassen mit eigenen Icons.
func test_enterprise_hat_ein_eigenes_icon() -> void:
	for id in CARDS:
		assert_eq(ItemDB.get_item(id).icon, "gpu-enterprise" if ENTERPRISE.has(id) else "gpu", id)
	assert_not_null(UiKit.icon_tex("gpu-enterprise"))


func _area(mesh: Mesh, surface: int) -> float:
	var arrays := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var sum := 0.0
	for i in range(0, idx.size(), 3):
		sum += (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]).length() * 0.5
	return sum


func _check(id: StringName, budget: int) -> void:
	assert_eq(ItemVisual.file_of(id), "gpus.glb", "Datei für %s" % id)
	var model: Node3D = autofree(ModelShelf.take("gpus.glb", id))
	assert_not_null(model, "Modell %s" % id)
	var n := 0
	for mi in ModelLib.meshes(model):
		n += int(mi.mesh.get_faces().size() / 3.0)
	assert_between(n, 100, budget, "Dreiecke %s" % id)
