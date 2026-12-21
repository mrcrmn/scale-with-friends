extends GutTest
## Modelle der Grafikkarten und ihrer Kartons (assets/models/gpus.glb).

const CARDS: Array[StringName] = [&"gpu_blitzbyte", &"gpu_hodler", &"gpu_verdia_lite", &"gpu_verdia_tri", &"gpu_monolith", &"gpu_leviathan"]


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


func _check(id: StringName, budget: int) -> void:
	assert_eq(ItemVisual.file_of(id), "gpus.glb", "Datei für %s" % id)
	var model: Node3D = autofree(ModelShelf.take("gpus.glb", id))
	assert_not_null(model, "Modell %s" % id)
	var n := 0
	for mi in ModelLib.meshes(model):
		n += int(mi.mesh.get_faces().size() / 3.0)
	assert_between(n, 100, budget, "Dreiecke %s" % id)
