class_name PoolWater
extends MeshInstance3D
## Wasserfläche eines Planschbeckens (Modell „paddling_pool“): liegt knapp über dem Wasser, das im
## Netz des Gartens steckt, und spiegelt in der Nähe wirklich (MirrorSurface).

const LEVEL := 0.3045        ## Wasser im Modell bei 0,302 (tools/blender/homes_play.py)
const RADIUS := 0.715
const REACH := 13.0
const FAR := 26.0            ## weiter weg genügt das Wasser im Netz des Gartens

static var _disc: ArrayMesh

var surface: MirrorSurface


## xf: Lage des Beckens in Koordinaten des Elternknotens.
func _init(xf: Transform3D) -> void:
	name = "Beckenwasser"
	transform = xf * Transform3D(Basis(), Vector3(0, LEVEL, 0))
	mesh = _shape()
	var water := ShaderMaterial.new()
	water.shader = preload("res://world/reflect/pool_water.gdshader")
	water.set_shader_parameter(&"radius", RADIUS)
	material_override = water
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	visibility_range_end = FAR
	surface = MirrorSurface.new(Vector2.ONE * RADIUS * 2.0 * xf.basis.x.length(), water, REACH)
	surface.basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	add_child(surface)


static func _shape() -> ArrayMesh:
	if _disc == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 40
		for i in N:
			for a: float in [-1.0, i, i + 1.0]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3.ZERO if a < 0.0 else Vector3(cos(a * TAU / N), 0, sin(a * TAU / N)) * RADIUS)
		_disc = st.commit()
	return _disc
