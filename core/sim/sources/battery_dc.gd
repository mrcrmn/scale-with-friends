class_name BatteryDcSource
extends BatterySource
## Batterie-Container am Rechenzentrum: dieselben wie am Solarfeld, auf eigenen Stellplätzen vor dem Zaun.
## Sie hängen am selben Umspannwerk wie die Stadt. Nachts laden sie deshalb nur mit dem, was dort noch frei ist
## (ValleyLink.spare_kw), sonst nähmen sie den eigenen Racks oder einem Viertel den Strom weg.


func _init() -> void:
	super()
	id = &"battery_dc"
	title = "Data center batteries"


func slots() -> int:
	return data.dc_units


func _night_kw(env: Dictionary) -> float:
	return clampf(float(env.get("spare_kw", INF)) - float(env.need_kw), 0.0, capacity_kw())
