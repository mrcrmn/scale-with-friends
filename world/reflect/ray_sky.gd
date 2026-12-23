class_name RaySky
extends PlanarView
## Der Himmel hinter dem Raytracing-Bild: eine zweite Kamera, die sonst nichts zeichnet. Aus demselben
## Blick wie die Strahlen gesehen stimmen Wolken, Sonne und Sterne genau. Ein einmal abgelesenes
## Rundumbild war schon nach Sekunden falsch, denn die Wolken ziehen.

const MARGIN := 1.06             ## etwas mehr als die Fläche: Das Bild ist eines alt, das Auge derweil weiter
const RANGE := 0.05              ## die Kamera sieht nur den Himmel (m)

var _now: Array[Vector4] = []
var _drawn: Array[Vector4] = []
var _asked := -2


func _init() -> void:
	super()
	name = "Strahlenhimmel"
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	camera.cull_mask = MirrorSun.LAYER          # nur die Zwillinge der Sonne: Der Himmel rechnet mit ihnen


func light_by(real: Array[DirectionalLight3D]) -> void:
	super(real)
	for s in suns:
		s.shadows = false


## Himmel für diese Fläche im nächsten Bild malen. Gibt die Zeilen zurück, mit denen eine Richtung im
## schon fertigen Bild landet (siehe rows); leer, solange es noch keins gibt.
func look(plane: Transform3D, extent: Vector2, eye: Vector3, pixels: Vector2i, sky: Environment) -> Array[Vector4]:
	var fresh := size != pixels or _asked != Engine.get_process_frames() - 1
	size = pixels
	_asked = Engine.get_process_frames()
	_follow(sky)
	env.ssao_enabled = false
	for s in suns:
		s.follow()
	var wide := extent * MARGIN
	var f := MirrorView.frustum(plane, wide, eye, 0.002)
	camera.global_transform = MirrorView.camera(plane, eye)
	camera.set_frustum(f[0], f[1], f[2], f[2] + RANGE)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_drawn = [] as Array[Vector4] if fresh else _now
	_now = rows(plane, wide, eye)
	return _drawn


## Drei Zeilen u, v, w: Die Richtung d liegt im Bild bei (u·d, v·d) / w·d, von oben links.
static func rows(plane: Transform3D, extent: Vector2, eye: Vector3) -> Array[Vector4]:
	var image := MirrorView.image(plane, eye)
	var right := -plane.basis.x.normalized()
	var up := plane.basis.y.normalized()
	var out := plane.basis.z.normalized()
	var way := plane.origin - image
	var deep := way.dot(out)
	var u := (right * deep - out * (way.dot(right) - extent.x * 0.5)) / extent.x
	var v := (-up * deep + out * (way.dot(up) + extent.y * 0.5)) / extent.y
	return [Vector4(u.x, u.y, u.z, 0), Vector4(v.x, v.y, v.z, 0), Vector4(out.x, out.y, out.z, 0)]
