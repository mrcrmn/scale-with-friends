class_name MirrorSurface
extends Node3D
## Eine ebene Fläche, die wirklich spiegelt (Garagenspiegel, Wasser im Planschbecken). Sie sagt nur,
## wo sie ist und welches Material das Spiegelbild zeigt; gemalt wird es von Reflections. Bekommt
## sie keins (zu weit weg, abgeschaltet), zeigt ihr Material das ruhige Glas von früher.
##
## Ausrichtung wie in MirrorView: x nach rechts, y nach oben, z zum Betrachter. Neue Spiegel brauchen
## nur diesen Knoten vor ihrem Glas und ein Material mit den Parametern view_tex und view_strength.

const GROUP := &"mirror_surfaces"

var size := Vector2.ONE          ## Breite und Höhe (m)
var reach := 9.0                 ## bis zu dieser Entfernung spiegelt sie
var material: ShaderMaterial     ## bekommt view_tex und view_strength
var also: Array[ShaderMaterial] = []      ## weitere Materialien auf derselben Fläche
var room: MirrorRoom             ## Raum davor, begrenzt die Sicht der zweiten Kamera; null im Freien
var shown := false
var edge := 0                    ## lange Kante des letzten Bilds (ReflectChoice.pixels)
var _behind_wall := false
var _check_at := 0               ## ms, wann zuletzt nach Wänden gesehen wurde


func _init(extent: Vector2, mat: ShaderMaterial, distance := 9.0) -> void:
	size = extent
	material = mat
	reach = distance
	name = "Spiegelflaeche"


## Fertiges Glas, das vor einen Spiegel im Modell gesetzt wird (Vorderseite +Z).
static func pane(extent: Vector2, distance := 5.0) -> MirrorSurface:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://world/reflect/mirror_glass.gdshader")
	glass.set_shader_parameter(&"glass", Vector4(0.0, 0.0, -extent.x, extent.y))
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = extent
	quad.mesh = mesh
	quad.material_override = glass
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := MirrorSurface.new(extent, glass, distance)
	s.add_child(quad)
	return s


func _ready() -> void:
	add_to_group(GROUP)


## Ebene ohne Maßstab, damit Abstände Meter bleiben.
func plane() -> Transform3D:
	return global_transform.orthonormalized()


func show_view(tex: Texture2D, strength: float) -> void:
	shown = strength > 0.0
	for m: ShaderMaterial in [material] + also:
		m.set_shader_parameter(&"view_tex", tex)
		m.set_shader_parameter(&"view_strength", strength)


func hide_view() -> void:
	if shown:
		show_view(null, 0.0)


## Ist die Fläche für diese Kamera im Bild? Prüft Ecken und Mitte, nah dran gilt sie immer als sichtbar.
func in_view(cam: Camera3D) -> bool:
	var at := plane()
	if MirrorView.distance(at, size, cam.global_position) < 0.6:
		return true
	for y in 3:
		for x in 3:
			if cam.is_position_in_frustum(at * Vector3((x - 1) * 0.5 * size.x, (y - 1) * 0.5 * size.y, 0.0)):
				return true
	return false


## Steht eine Wand dazwischen? Fünf Strahlen durch die Kollision, höchstens viermal in der Sekunde.
## Was erst kurz vor der Fläche getroffen wird (Rahmen, Beckenrand, Rack daneben), zählt nicht.
func behind_wall(eye: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	if now - _check_at < 250:
		return _behind_wall
	_check_at = now
	_behind_wall = true
	var at := plane()
	var space := get_world_3d().direct_space_state
	for p: Vector2 in [Vector2.ZERO, Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
		var to := at * Vector3(p.x * size.x, p.y * size.y, 0.05)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, 1))
		if hit.is_empty() or (hit.position as Vector3).distance_to(to) < 1.2:
			_behind_wall = false
			break
	return _behind_wall
