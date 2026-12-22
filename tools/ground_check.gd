extends SceneTree
## Ragt irgendwo das Gelände durch Fahrbahn, Gehweg oder Wege? Startet die Welt und tastet die
## gebauten Netze ab. Aufruf: $GODOT --headless --path . -s tools/ground_check.gd -- --host --no-steam
## Exit-Code 1, wenn mehr als ALLOWED m² einer Sorte durchstoßen sind.

const GROUPS := ["Fahrbahn", "Gehweg", "Boden"]
const POINTS: Array[Vector3] = [Vector3(0.34, 0.33, 0.33), Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]
const DEEP := 0.004
const TUNNEL := 1.0              ## mehr Erde darüber ist ein Tunnel
const ALLOWED := 10.0
const WAIT := 4.0

var _t := 0.0


func _init() -> void:
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))


func _process(delta: float) -> bool:
	_t += delta
	if _t < WAIT:
		return false
	var world := root.find_child("World", true, false)
	var probe: RefCounted = load("res://world/ground/ground_probe.gd").new(world.get("valley"), world.get("terrain"))
	var bad := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var group := String(mi.name).get_slice("_", 0)
		if group in GROUPS:
			bad[group] = float(bad.get(group, 0.0)) + _measure(mi, probe)
	var ok := bad.size() == GROUPS.size()
	for group: String in bad:
		print("GROUND %s: %.1f m² unter dem Gelände" % [group, bad[group]])
		ok = ok and float(bad[group]) <= ALLOWED
	print("GROUND ", "OK" if ok else "FEHLER")
	quit(0 if ok else 1)
	return true


func _measure(mi: MeshInstance3D, probe: RefCounted) -> float:
	var arrays := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var edge: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]      # Abstand zum Rand, außen negativ
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bad := 0.0
	var worst := 0.0
	var at := Vector3.ZERO
	for t in range(0, ix.size(), 3):
		var a := v[ix[t]]
		var b := v[ix[t + 1]]
		var c := v[ix[t + 2]]
		var share := (b - a).cross(c - a).length() * 0.5 / POINTS.size()
		for w in POINTS:
			var e := edge[ix[t]] * w.x + edge[ix[t + 1]] * w.y + edge[ix[t + 2]] * w.z
			if minf(e.x, e.y) < 0.0:
				continue
			var p := mi.global_transform * (a * w.x + b * w.y + c * w.z)
			var over: float = probe.call("height", p.x, p.z) - p.y
			if over > DEEP and over < TUNNEL:
				bad += share
				if over > worst:
					worst = over
					at = p
	if bad > 0.5:
		print("GROUND   %s: %.1f m², bis %.2f m bei (%.0f, %.0f)" % [mi.name, bad, worst, at.x, at.z])
	return bad
