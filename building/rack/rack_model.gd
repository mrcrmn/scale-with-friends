class_name RackModel
extends RefCounted
## Belegung eines Racks mit 42 Höheneinheiten (HE). Einheit 1 ist unten.
## Der Host führt das Modell; Gäste bekommen den Zustand per to_dict().

signal changed

const UNITS := 42
const UNIT_HEIGHT := 0.04445   ## Meter pro HE

## uid des Geräts pro HE (Index 0 = HE 1), 0 = frei
var _units: PackedInt64Array = []
## uid -> {hw: StringName, unit: int, height: int, quality: float, gpu_slots: int, gpus: Array}
var devices := {}


func _init() -> void:
	_units.resize(UNITS)
	_units.fill(0)


func can_place(unit: int, height: int) -> bool:
	if height <= 0 or unit < 1 or unit + height - 1 > UNITS:
		return false
	for u in range(unit, unit + height):
		if _units[u - 1] != 0:
			return false
	return true


func place(uid: int, hw_id: StringName, unit: int, height: int, quality: float, gpu_slots := 0) -> bool:
	if uid == 0 or devices.has(uid) or not can_place(unit, height):
		return false
	for u in range(unit, unit + height):
		_units[u - 1] = uid
	devices[uid] = {"hw": hw_id, "unit": unit, "height": height, "quality": quality, "gpu_slots": gpu_slots, "gpus": []}
	changed.emit()
	return true


func remove(uid: int) -> bool:
	if not devices.has(uid):
		return false
	for i in UNITS:
		if _units[i] == uid:
			_units[i] = 0
	devices.erase(uid)
	changed.emit()
	return true


## Freie Position für ein Gerät, möglichst nah an der bevorzugten HE (Arbeitshöhe).
func first_free(height: int, preferred := 1) -> int:
	var best := -1
	var best_dist := 999
	for unit in range(1, UNITS - height + 2):
		if can_place(unit, height):
			var dist := absi(unit - preferred)
			if dist < best_dist:
				best = unit
				best_dist = dist
	return best


func device_at(unit: int) -> int:
	if unit < 1 or unit > UNITS:
		return 0
	return _units[unit - 1]


func used_units() -> int:
	var n := 0
	for u in _units:
		if u != 0:
			n += 1
	return n


func free_gpu_slots(uid: int) -> int:
	if not devices.has(uid):
		return 0
	var d: Dictionary = devices[uid]
	return d.gpu_slots - d.gpus.size()


func install_gpu(server_uid: int, gpu_uid: int, quality: float, damaged := false, hw_id := &"gpu_verdia") -> bool:
	if free_gpu_slots(server_uid) <= 0 or gpu_uid == 0:
		return false
	for d: Dictionary in devices.values():
		for g: Dictionary in d.gpus:
			if g.uid == gpu_uid:
				return false
	devices[server_uid].gpus.append({"uid": gpu_uid, "hw": hw_id, "quality": quality, "damaged": damaged})
	changed.emit()
	return true


## Karte aus einem Server nehmen; gibt ihren Eintrag zurück, leer, wenn sie dort nicht steckt.
func remove_gpu(server_uid: int, gpu_uid: int) -> Dictionary:
	var gpus: Array = devices.get(server_uid, {}).get("gpus", [])
	for i in gpus.size():
		if int(gpus[i].uid) == gpu_uid:
			var g: Dictionary = gpus.pop_at(i)
			changed.emit()
			return g
	return {}


func has_gpu(server_uid: int, gpu_uid: int) -> bool:
	return devices.get(server_uid, {}).get("gpus", []).any(func(g: Dictionary) -> bool: return int(g.uid) == gpu_uid)


## Welche Karte in einem vollen Server beim Tausch weicht: erst ausgefallene (failed: ihre uids), sonst
## die mit der geringsten Leistung. 0, solange ein Platz frei ist.
func swap_candidate(server_uid: int, failed: Array = []) -> int:
	if not devices.has(server_uid) or free_gpu_slots(server_uid) > 0:
		return 0
	var pick := 0
	var least := INF
	for g: Dictionary in devices[server_uid].gpus:
		var hw := ItemDB.get_item(g.hw) as HardwareData
		var ce := -1.0
		if hw and not failed.has(int(g.uid)):
			ce = hw.compute_ce * ComputePool.quality_factor(float(g.quality) * 100.0, bool(g.damaged))
		if ce < least:
			least = ce
			pick = int(g.uid)
	return pick


## Ausfallrate-Multiplikator eines Servers inkl. GPUs (für die spätere Simulation).
func failure_multiplier(uid: int) -> float:
	var d: Dictionary = devices.get(uid, {})
	if d.is_empty():
		return 0.0
	var m := QualityScore.failure_multiplier(d.quality)
	for g: Dictionary in d.gpus:
		m = maxf(m, QualityScore.failure_multiplier(g.quality) * (3.0 if g.damaged else 1.0))
	return m


## Höhe der Unterkante einer HE über dem Rackboden in Metern
static func unit_y(unit: int) -> float:
	return (unit - 1) * UNIT_HEIGHT


static func unit_at_height(y: float) -> int:
	return clampi(int(floor(y / UNIT_HEIGHT)) + 1, 1, UNITS)


func to_dict() -> Dictionary:
	return {"devices": devices.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	_units.fill(0)
	devices = {}
	var src: Dictionary = d.get("devices", {})
	for uid in src:
		var dev: Dictionary = src[uid]
		devices[int(uid)] = dev.duplicate(true)
		for u in range(int(dev.unit), int(dev.unit) + int(dev.height)):
			_units[u - 1] = int(uid)
	changed.emit()
