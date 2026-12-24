extends GutTest
## Modelle der Läden: Schilder, Preiskarten und Aufgemaltes liegen in eigenen Ebenen, sonst flimmern sie.
## Was zum Boden zeigt, sieht niemand und zählt nicht.

const LIFT := 0.0003                 ## m: näher beieinander flimmert es auf ein paar Meter
const SPECK := 0.0016                ## m²: So viel summiert sich an den Kanten benachbarter Karos, das flimmert nicht


func _check(file: String) -> void:
	for id: StringName in ModelShelf.names(file):
		var model := ModelShelf.take(file, id)
		var hits := FaceOverlap.find(model, LIFT)
		for pair: String in hits:
			if hits[pair].n.y > -0.5:
				assert_lt(float(hits[pair].area), SPECK, "%s/%s: %s bei %s, dort %.4f m²" % [file, id, pair, hits[pair].at, hits[pair].most])
		model.free()
	pass_test(file)


func test_bausatz() -> void:
	_check("store_kit.glb")


func test_blitzbyte() -> void:
	_check("store_blitzbyte.glb")
	_check("shop.glb")


func test_racklord() -> void:
	_check("store_racklord.glb")


func test_bliss() -> void:
	_check("store_bliss.glb")


func test_frostbyte() -> void:
	_check("store_frostbyte.glb")
