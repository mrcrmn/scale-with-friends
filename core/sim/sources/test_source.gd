extends PowerSource
## Einfache Quelle mit fester Leistung für Tests und zum Ausprobieren der Anzeigen.

var kw := 100.0


func capacity_kw() -> float:
	return kw


func _run(_dt_h: float, _env: Dictionary) -> void:
	output_kw = kw
	state = &"running"


func save_extra() -> Dictionary:
	return {"kw": kw}


func load_extra(d: Dictionary) -> void:
	kw = float(d.get("kw", kw))
