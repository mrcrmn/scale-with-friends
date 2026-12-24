class_name ScreenFit
extends RefCounted
## Passt ein Display so ins Fenster ein, dass jeder seiner Bildpunkte genau auf einen echten
## Pixel fällt. Nur dann bleiben Schrift und Kanten scharf: Jede andere Größe und jeder halbe
## Pixel Versatz lässt den Texturfilter Nachbarpunkte mischen.


## Größte Auflösung im Seitenverhältnis von base, die in fill (Anteil) des Fensters passt.
## Wächst nur in ganzen Schritten des gekürzten Verhältnisses (16:10 → 8 × 5 Pixel), damit das
## Bild nicht verzerrt.
static func pixels(frame: Vector2i, base: Vector2i, fill: float) -> Vector2i:
	var step := base / _gcd(base.x, base.y)
	var room := Vector2(frame) * fill
	return step * maxi(int(minf(room.x / step.x, room.y / step.y)), 1)


## Versatz in Pixeln, der ein mittig gezeigtes Bild zurück aufs Pixelraster schiebt: Passt eine
## gerade Bildbreite in ein ungerades Fenster, läge jeder Bildpunkt sonst zwischen zwei Pixeln.
static func nudge(frame: Vector2i, size: Vector2i) -> Vector2:
	return Vector2(absi(frame.x - size.x) % 2, absi(frame.y - size.y) % 2) * 0.5


## Abstand der Kamera, in dem ein Display der Höhe height (Meter) size.y Pixel hoch erscheint.
static func distance(frame: Vector2i, size: Vector2i, height: float, fov_deg: float) -> float:
	return height * frame.y / size.y * 0.5 / tan(deg_to_rad(fov_deg) * 0.5)


## Kamera sieht fast nur noch den Bildschirm: Ohne Tonemapping und Belichtung der Welt erscheinen
## die Farben so, wie sie gestaltet sind. Zurück geht es mit unlook().
static func look(cam: Camera3D) -> void:
	var world := cam.get_world_3d()
	var env: Environment = world.environment.duplicate() if world and world.environment else Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.ssao_enabled = false
	env.adjustment_enabled = false
	cam.environment = env
	cam.attributes = CameraAttributesPractical.new()
	RenderQuality.on_screen(cam.get_viewport() if cam.is_inside_tree() else null, true)


static func unlook(cam: Camera3D) -> void:
	cam.environment = null
	cam.attributes = null
	RenderQuality.on_screen(cam.get_viewport() if cam.is_inside_tree() else null, false)


static func _gcd(a: int, b: int) -> int:
	return a if b == 0 else _gcd(b, a % b)
