extends GutTest
## Rückseiten, Mauern und Hof: Aufgemaltes und Schilder liegen in eigenen Ebenen, sonst flimmern sie.
## Was zur Wand oder zum Boden zeigt, sieht niemand und zählt nicht.

const LIFT := 0.0003                 ## m: näher beieinander flimmert es auf ein paar Meter
const SPECK := 0.0003                ## m²: kleinere Zwickel fallen nicht auf


func _check(file: String, skip: StringName = &"") -> void:
	for id: StringName in ModelShelf.names(file):
		if id == skip:
			continue
		var model := ModelShelf.take(file, id)
		var hits := FaceOverlap.find(model, LIFT)
		for pair: String in hits:
			var n: Vector3 = hits[pair].n
			if n.z > 0.5 or n.y < -0.5:
				continue
			assert_lt(float(hits[pair].area), SPECK, "%s/%s: %s bei %s" % [file, id, pair, hits[pair].at])
		model.free()
	pass_test(file)


func test_rueckseiten_flimmern_nicht() -> void:
	_check("backs.glb")


func test_mauern_flimmern_nicht() -> void:
	_check("walls.glb")


func test_hof_flimmert_nicht() -> void:
	_check("yard.glb")


## Innen liegen Wandflächen auf der Außenhülle, dort sieht man sie nicht.
func test_casino_von_aussen_flimmert_nicht() -> void:
	_check("casino.glb", &"Inside")


func test_laeden_flimmern_nicht() -> void:
	_check("shops_decor.glb")


func test_gegenstaende_flimmern_nicht() -> void:
	_check("items.glb")
