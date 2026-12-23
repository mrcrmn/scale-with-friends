class_name MirrorSun
extends DirectionalLight3D
## Zwilling von Sonne oder Mond, nur für die Spiegelkamera (PlanarView). Die Engine legt die Schatten
## der Sonne um die gerade Blickachse einer Kamera. Das Sichtfeld der Spiegelkamera ist aber schief (beim
## Planschbecken liegt es ganz neben der Achse), deshalb fielen im Spiegelbild Schatten, die es nicht
## gibt. Ein einziger großer Schattenbereich deckt die Umgebung ab und kostet weniger als vier.

const LAYER := 8                 ## Ebene 4: Zwillinge, zeigt nur die Spiegelkamera
const LAYER_REAL := 16           ## Ebene 5: Sonne und Mond selbst, zeigt die Spiegelkamera nicht
const SIGHT := 60.0              ## so weit gibt es Schatten (m)
const COPY: Array[StringName] = [&"light_color", &"light_energy", &"light_angular_distance", &"light_specular", &"sky_mode",
	&"shadow_enabled", &"shadow_opacity", &"shadow_bias", &"shadow_normal_bias", &"shadow_blur"]

var real: DirectionalLight3D
var shadows := true              ## false: für den Himmel (RaySky) und die Pfützen (PuddleView)


func _init(of: DirectionalLight3D) -> void:
	real = of
	name = "Spiegel" + String(of.name)
	layers = LAYER
	visible = false
	directional_shadow_mode = SHADOW_ORTHOGONAL
	directional_shadow_max_distance = SIGHT
	directional_shadow_fade_start = 0.9
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _enter_tree() -> void:
	real.layers = LAYER_REAL


func _exit_tree() -> void:
	if is_instance_valid(real):
		real.layers = 1


## Jedes Bild, solange der Spiegel läuft. Reihenfolge und Werte müssen denen der echten Lichter
## gleichen: Der Himmel wird sonst für jede Kamera neu gerechnet.
func follow() -> void:
	visible = real.is_visible_in_tree()
	if real.layers != LAYER_REAL:
		real.layers = LAYER_REAL          # ein anderer Zwilling hat sie beim Aufräumen zurückgegeben
	if not visible:
		return
	if global_basis != real.global_basis:
		global_basis = real.global_basis
	for key in COPY:
		var v: Variant = real.get(key) if shadows or key != &"shadow_enabled" else false
		if get(key) != v:
			set(key, v)
