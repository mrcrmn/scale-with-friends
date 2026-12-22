class_name ServerFace
extends SubViewport
## Blende eines Servers als Bild für das Einbau-Minigame: fotografiert einmal das Modell von vorn.
## So sieht jedes Gehäuse im Minigame aus wie in der Hand und im Rack.

const PIXELS := 1700.0           ## Auflösung je Meter
const MARGIN := 0.004            ## Rand um das Gehäuse (m)

## Breite und Höhe der abgebildeten Fläche in Metern
var extent := Vector2(0.48, 0.088)


func _init(hw: HardwareData) -> void:
	name = "Serverblende"
	extent = Vector2(hw.size.x, hw.size.y) + Vector2.ONE * MARGIN * 2.0
	size = Vector2i((extent * PIXELS).ceil())
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(ItemVisual.build(hw))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = extent.y
	cam.near = 0.05
	cam.far = 1.0 + hw.size.z
	cam.position = Vector3(0, 0, -hw.size.z * 0.5 - 0.5)
	cam.rotation.y = PI
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e4e8f2")
	env.ambient_light_energy = 0.75
	cam.environment = env
	add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.75, PI + 0.5, 0)
	light.light_color = Color("fff3df")
	light.light_energy = 0.75
	add_child(light)


## Zeichenfläche um den Ursprung; scale = Pixel je Meter im Minigame.
func rect(scale: float) -> Rect2:
	return Rect2(-extent * scale * 0.5, extent * scale)
