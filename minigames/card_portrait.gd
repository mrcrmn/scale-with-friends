class_name CardPortrait
extends SubViewport
## Bild der echten Grafikkarte für das Minigame „GPU einsetzen“: Das Modell wird einmal von vorn
## aufgenommen, Slotblech links, Goldkontakte unten.

## Bildpunkte je Meter im Minigame und wie viel feiner aufgenommen wird
const SCALE := 1000.0
const SHARP := 2.0
const VIEW := Vector2(0.30, 0.15)

## Unterkante der Goldkontakte unter der Bildmitte in m
var _edge := 0.0


func _init(data: ItemData) -> void:
	size = Vector2i(VIEW * SCALE * SHARP)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_edge = data.size.z * 0.5
	add_child(ItemVisual.build(data))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = VIEW.y
	cam.near = 0.01
	cam.far = 2.0
	# Blick auf die Lüfter (+Y), die Kontakte (+Z) zeigen im Bild nach unten
	cam.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-90.0)), Vector3.UP)
	add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, -30.0, 0.0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3.0
	add_child(sun)


## Karte zeichnen; contacts ist der Punkt, an dem ihre Kontakte enden.
func paint(on: CanvasItem, contacts: Vector2, tint := Color.WHITE) -> void:
	var area := VIEW * SCALE
	on.draw_texture_rect(get_texture(), Rect2(contacts - Vector2(area.x * 0.5, area.y * 0.5 + _edge * SCALE), area), false, tint)
