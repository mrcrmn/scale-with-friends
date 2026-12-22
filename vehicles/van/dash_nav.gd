class_name DashNav
extends Node3D
## Navi auf dem Armaturenbrett: ein kleiner Bildschirm auf einem Fuß, der Karte und Weg zum
## nächsten Ziel live zeigt (NavView). Jeder Rechner zeichnet sein eigenes Bild, und nur solange
## jemand davor sitzt: Ist die Kamera weiter weg, bleibt das letzte Bild stehen.
## Mit Tab kommt die Kamera ganz heran (NavZoom), dann zeigt es mehr Karte und mehr Schrift.

const SCREEN := Vector2(0.288, 0.18)               ## m, Seitenverhältnis wie NavView.SIZE
const SPOT := Vector3(0.035, 1.215, -1.085)        ## Mitte des Bildschirms (Van-Koordinaten)
const TILT := Vector3(-0.2, -0.05, 0.0)            ## nach oben und leicht zum Fahrer
const LIVE := 2.2                                  ## m: so nah muss die Kamera sein
const SEEN := 9.0                                  ## m: weiter weg zeichnet ihn niemand
const REFRESH := 1.0 / 30.0
const MAX_PX := 1280                               ## höchstens so viele Bildpunkte quer

var world: Node                                    ## ohne Welt bleibt der Bildschirm schwarz
var view: NavView
var zoom: NavZoom                                  ## vom eigenen Fahrgast, sonst null
var viewport: SubViewport
var _mat := StandardMaterial3D.new()
var _wait := 0.0


func _init() -> void:
	name = "DashNav"
	var back := Shapes.box(Vector3(SCREEN.x + 0.022, SCREEN.y + 0.022, 0.02), Palette.INK, 0.009)
	back.position.z = -0.0115
	add_child(back)
	var neck := Shapes.cylinder(0.014, 0.09, Palette.INK)
	neck.position = Vector3(0, -SCREEN.y * 0.5 - 0.012, -0.03)
	add_child(neck)
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SCREEN
	glass.mesh = quad
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = UiKit.NIGHT
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	glass.material_override = _mat
	add_child(glass)
	for mi in ModelLib.meshes(self):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = SEEN


## Mit der Welt verbinden: Erst dann gibt es Karte und Weg.
func start(game_world: Node) -> void:
	world = game_world
	viewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(NavView.SIZE)
	viewport.size_2d_override = Vector2i(NavView.SIZE)
	viewport.size_2d_override_stretch = true
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view = NavView.new()
	view.world = world
	view.route = NavRoute.new(world.valley.roads)
	viewport.add_child(view)
	add_child(viewport)


## Je Physikschritt vom Van gerufen: xf ist seine Lage, speed sein Tempo in m/s.
func update(dt: float, xf: Transform3D, speed: float) -> void:
	if viewport == null:
		return
	_wait -= dt
	if _wait > 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree() or cam.global_position.distance_to(global_position) > LIVE:
		_wait = 0.25
		return
	var spent := REFRESH - _wait
	_wait = REFRESH
	var near := zoom != null and zoom.active()
	if near:
		_sharpen()
	else:
		_fit(cam)
	view.near = near and zoom.open
	view.wide = zoom.span() if near else 0.0
	viewport.size_2d_override = Vector2i(view.frame())
	view.night = 1.0 if world.day_night and world.day_night.is_night() else 0.0
	view.step(spent, xf, speed)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _mat.albedo_texture == null:
		_mat.albedo_texture = viewport.get_texture()
		_mat.albedo_color = Color.WHITE


## Auflösung an die Größe im Fenster anpassen, damit Schrift und Kanten scharf bleiben. Kleine
## Änderungen (Blickfeld wächst mit dem Tempo) lässt es laufen, sonst flackert das Bild.
func _fit(cam: Camera3D) -> void:
	var want := pixels(cam.global_position.distance_to(global_position), cam.fov, get_window().size.y)
	if absf(float(want.x) / viewport.size.x - 1.0) > 0.15:
		viewport.size = want


## Ganz nah: genau so viele Bildpunkte, wie der Bildschirm im Fenster bedeckt (wie am Laptop).
func _sharpen() -> void:
	var want := ScreenFit.pixels(get_window().size, Vector2i(NavView.SIZE), NavZoom.FILL)
	if viewport.size != want:
		viewport.size = want


## Kameralage, aus der er das Fenster füllt. Geglättet, damit im fahrenden Van nichts zittert.
func docked() -> Transform3D:
	var frame := get_window().size
	var size := ScreenFit.pixels(frame, Vector2i(NavView.SIZE), NavZoom.FILL)
	var xf := get_global_transform_interpolated()
	var look := xf.basis.orthonormalized()         # die Kamera schaut wie der Bildschirm nach −Z
	var shift := ScreenFit.nudge(frame, size) * SCREEN.y / size.y
	return Transform3D(look, xf.origin + look.z * ScreenFit.distance(frame, size, SCREEN.y, NavZoom.FOV)
		+ look.x * shift.x + look.y * shift.y)


## Bildpunkte, die der Bildschirm aus dist Metern im Fenster der Höhe window_h bedeckt.
static func pixels(dist: float, fov_deg: float, window_h: int) -> Vector2i:
	var across := SCREEN.x * window_h / (2.0 * maxf(dist, 0.1) * tan(deg_to_rad(fov_deg) * 0.5))
	var steps := clampi(ceili(across / 32.0), 8, MAX_PX / 32)
	return Vector2i(32, 20) * steps
