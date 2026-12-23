extends GutTest
## Modelle der zweiten Runde (lost_finds.glb): nichts flimmert, alle beweglichen Teile und Plätze sind da.

const LIFT := 0.0012            ## m: ab hier flimmert es auch aus einigen Metern nicht mehr
const MODELS := {
	&"winde": ["Kurbel"], &"fass": ["FassLed", "FassDeckel"], &"boje": [], &"schnur": [], &"spardose": [],
	&"tresor": ["TresorGeld", "TresorTuer", "TresorTuer/TresorRad", "TresorTuer/TresorGriff", "TresorTuer/TresorLampe1", "TresorTuer/TresorLampe2", "TresorTuer/TresorLampe3"],
	&"stumpf": ["Ast1", "Ast2", "Ast3", "Ast4"], &"beeper": ["Led"], &"cold_wallet": [],
	&"fracht": [], &"vanbewuchs": [],
	&"paket1": ["Paket1L", "Paket1R", "Paket1Band"], &"paket2": ["Paket2L", "Paket2R", "Paket2Band"],
	&"paket3": ["Paket3L", "Paket3R", "Paket3Band"], &"paket4": ["Paket4L", "Paket4R", "Paket4Band"],
}


func test_teile_sind_da_und_nichts_flimmert() -> void:
	for id: StringName in MODELS:
		var model := ModelShelf.take(FindSpot.MORE, id)
		assert_not_null(model, String(id))
		if model == null:
			continue
		add_child_autofree(model)
		for part: String in MODELS[id]:
			assert_not_null(model.get_node_or_null(part), "%s: %s" % [id, part])
		var hits := FaceOverlap.find(model, LIFT)
		for pair: String in hits:
			if float(hits[pair].area) > 0.00004:
				fail_test("%s: %s (%.5f m² bei %s, Richtung %s)" % [id, pair, hits[pair].area, hits[pair].at, hits[pair].n])


func test_schrift_und_plaetze() -> void:
	for want: Array in [[&"winde", "rope"], [&"fass", "slot"], [&"fass", "ring"], [&"tresor", "slot"], [&"stumpf", "slot"], [&"stumpf", "jar"], [&"paket1", "slot"]]:
		var model := ModelShelf.take(FindSpot.MORE, want[0])
		add_child_autofree(model)
		assert_ne(FindSpot._point(model, want[1]), Vector3.ZERO, "%s: %s" % want)
	for want: Array in [[&"winde", "head"], [&"winde", "line"], [&"fass", "plate"], [&"schnur", "tag"], [&"spardose", "label"], [&"paket3", "label"]]:
		var model := ModelShelf.take(FindSpot.MORE, want[0])
		add_child_autofree(model)
		assert_not_null(FindSpot.print_on(model, want[1], "Test", Color.BLACK), "%s: %s" % want)
