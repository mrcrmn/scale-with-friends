extends Node
## Baut die Welt einmal auf, zeichnet dabei alles Vorberechnete auf und legt es ab oder vergleicht es.
## Gestartet von tools/build_world.gd.

const NEAR := 0.002              ## so weit dürfen Zahlen abweichen: macOS und Windows runden in der letzten Stelle anders


func _ready() -> void:
	Args.offline = true
	WorldBake.record()
	add_child(load("res://core/main.tscn").instantiate())       # baut die Welt in diesem Aufruf fertig
	var parts := WorldBake.stop_recording()
	if parts.is_empty():
		push_error("Die Welt ist nicht entstanden")
		get_tree().quit(1)
		return
	var old: Dictionary = (load(WorldBake.FILE) as BakedWorld).parts if ResourceLoader.exists(WorldBake.FILE) else {}
	var stale := _differing(old, parts)
	if "--check" in OS.get_cmdline_user_args():
		_check(stale)
	else:
		_save(parts, stale)


func _check(stale: Array[String]) -> void:
	if stale.is_empty():
		print("WELT Vorberechnetes ist aktuell")
		if WorldBake.read_stamp() != WorldBake.stamp():
			print("WELT nur der Stempel ist alt, aus den Quellen startet die Welt deshalb langsamer: %s" % WorldBake.TOOL)
	else:
		print("WELT veraltet: %s. Neu erzeugen und einchecken: %s" % [", ".join(stale), WorldBake.TOOL])
	get_tree().quit(0 if stale.is_empty() else 1)


func _save(parts: Dictionary, stale: Array[String]) -> void:
	if not stale.is_empty():             # sonst bleibt die Datei, wie sie ist
		var data := BakedWorld.new()
		data.parts = parts
		var err := ResourceSaver.save(data, WorldBake.FILE)
		if err != OK:
			push_error("%s: %s" % [WorldBake.FILE, error_string(err)])
			get_tree().quit(1)
			return
	var f := FileAccess.open(WorldBake.STAMP, FileAccess.WRITE)
	f.store_line(WorldBake.stamp())
	f.close()
	var bytes := 0
	for key: String in parts:
		bytes += (parts[key][1] as PackedByteArray).size()
	print("WELT %d Teile, %d KB, neu: %s" % [parts.size(), bytes / 1024, ", ".join(stale) if stale else "nichts"])
	get_tree().quit()


## Namen aller Teile, die fehlen, zu viel sind oder einen anderen Inhalt haben.
static func _differing(old: Dictionary, now: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in now:
		if not old.has(key) or old[key] != now[key] and not alike(WorldBake.unpack(old[key]), WorldBake.unpack(now[key])):
			out.append(key)
	for key: String in old:
		if not now.has(key):
			out.append(key)
	return out


## Derselbe Inhalt bis auf Rundung?
static func alike(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_FLOAT:
			return a == b or absf(a - b) <= NEAR
		TYPE_VECTOR2, TYPE_VECTOR3:
			return a == b or a.distance_to(b) <= NEAR
		TYPE_COLOR:
			return _near([a.r, a.g, a.b, a.a], [b.r, b.g, b.b, b.a])
		TYPE_RECT2:
			return alike(a.position, b.position) and alike(a.size, b.size)
		TYPE_BASIS:
			return alike(a.x, b.x) and alike(a.y, b.y) and alike(a.z, b.z)
		TYPE_TRANSFORM3D:
			return alike(a.basis, b.basis) and alike(a.origin, b.origin)
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			return a == b or _near(Array(a.to_byte_array().to_float32_array()), Array(b.to_byte_array().to_float32_array()))
		TYPE_ARRAY:
			return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return alike(a[i], b[i]))
		TYPE_DICTIONARY:
			return a.keys() == b.keys() and a.keys().all(func(k: Variant) -> bool: return alike(a[k], b[k]))
	return a == b


static func _near(a: Array, b: Array) -> bool:
	return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return a[i] == b[i] or absf(a[i] - b[i]) <= NEAR)
