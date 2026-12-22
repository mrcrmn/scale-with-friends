class_name RayGround
extends RefCounted
## Der Boden für das Raytracing: Terrain3D formt sein Netz erst im Shader, ein Strahl fände dort nichts.
## Deshalb liegt um den Spiegel ein eigenes Stück Gelände mit Höhe und Farbe der Karte. Zu sehen ist es
## nur für Strahlen (eigene Ebene, die keine Kamera zeigt).

const STEP := 1.5
const CELLS := 56
const LAYER := 1 << 24          ## hinter den 20 Ebenen, die Kameras zeigen


static func patch(world: Node, center: Vector3) -> MeshInstance3D:
	var half := CELLS * STEP * 0.5
	var origin := Vector3(snappedf(center.x, STEP) - half, 0.0, snappedf(center.z, STEP) - half)
	var probe := GroundProbe.new(world.valley, world.terrain)
	var spots := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for z in CELLS + 1:
		for x in CELLS + 1:
			var at := origin + Vector3(x * STEP, 0, z * STEP)
			at.y = probe.height(at.x, at.z)
			spots.append(at)
			normals.append(probe.normal(at.x, at.z))
			var c: Color = world.terrain.data.get_color(at) if world.terrain else Palette.leaf(Palette.GRASS)
			colors.append(Color(c.r, c.g, c.b))
	var order := PackedInt32Array()
	for z in CELLS:
		for x in CELLS:
			var a := z * (CELLS + 1) + x
			order.append_array([a, a + 1, a + CELLS + 1, a + 1, a + CELLS + 2, a + CELLS + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "Strahlenboden"
	mi.mesh = mesh
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
