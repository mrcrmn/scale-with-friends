class_name BlobModel
extends Node3D
## Ein Blob aus Einzelteilen (assets/models/blob.glb, tools/blender/build_blob.py): Körper, Augen
## mit Lidern und Pupillen, Brauen, Münder, Arme, Füße, Antenne oder Hut. Kennt nur Aussehen und
## Mimik; Bewegung kommt von BlobVisual (Spieler), Courier und Neighbors.

const FILE := "blob.glb"
## Lidwinkel: ganz offen und geschlossen (rad um die Augenachse)
const LID_UP := Vector2(1.36, -0.34)
const LID_LOW := Vector2(-1.43, -0.38)
const EYE_SCALE := Vector3(1.0, 1.14, 1.0)
## Pupille: Kugelkappe um die Augenmitte, Radius (m) und halber Öffnungswinkel wie in build_blob.py
const PUPIL_R := 0.1022
const PUPIL_ANGLE := 0.53
const LOOK_MAX := Vector2(0.5, 0.36)      ## Pupillen: seitlich und hoch (rad)
const MOUTHS: Array[StringName] = [&"MouthSmile", &"MouthOpen", &"MouthOh", &"MouthGrit", &"MouthWavy"]
const FOOT_REST := Vector3(0.2, 0.06, -0.05)
## Kleinteile im Gesicht werfen keinen Schatten
const NO_SHADOW := &"no_shadow"
## Ebenen für den eigenen Blob vor einem Spiegel (project.godot, layer_names): Der Körper ist nur dort zu
## sehen, die Arme der Ich-Ansicht nur vor der eigenen Kamera
const LAYER_SELF := 2
const LAYER_HANDS := 4
const VIEW := 7                  ## Ebenen, die bestimmen, wer den Blob sieht; höhere sagen, in welchem Licht er Schatten wirft (House42)
const OTHERS := &"other_layers"  ## Meta: die höheren Ebenen, solange er nur im Spiegel zu sehen ist

static var _mats := {}
static var _skin: Shader

var color := Color.WHITE
var hat: StringName
var pivot := Node3D.new()              ## Drehpunkt unten: Quetschen und Neigen (ohne Füße)
var arms: Array[BlobArm] = []
var feet: Array[Node3D] = []
var arm_rest: Array[Vector3] = []
var antenna: Node3D                    ## null, wenn der Blob einen Hut trägt
var top := 1.46                        ## Höhe des höchsten Punkts (für das Namensschild)
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _look := Vector2.ZERO                  ## Blick: seitlich, hoch (rad)
var _pupil_size := 1.0
var _lids_up: Array[Node3D] = []
var _lids_low: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _brow_rest: Array[Vector3] = []
var _mouths := {}


func _init(c: Color, hat_id := &"") -> void:
	color = c
	hat = hat_id
	name = "Model"
	add_child(pivot)
	var src := ModelLib.scene(FILE)
	if src == null:
		return
	var skins := materials(c)
	var body := _take(src, &"Body", pivot, skins)
	_part(body, Vector4(0, 0, 0, 1))
	for tag: String in ["L", "R"]:
		var eye := _take(src, "Eye" + tag, pivot, skins, true)
		eye.scale = EYE_SCALE
		_eyes.append(eye)
		_pupils.append(eye.find_child("Pupil" + tag, true, false))
		_lids_up.append(eye.find_child("LidUp" + tag, true, false))
		_lids_low.append(eye.find_child("LidLow" + tag, true, false))
		for lid: Node3D in [_lids_up.back(), _lids_low.back()]:
			_part(lid, Vector4(eye.position.x, eye.position.y, eye.position.z, 0))
		var brow := _take(src, "Brow" + tag, pivot, skins, true)
		_brows.append(brow)
		_brow_rest.append(brow.position)
		var arm := _arm(src, tag, skins)
		arm.grown = true
		pivot.add_child(arm)
		_part(arm.mesh, Vector4(arm.position.x, arm.position.y, arm.position.z, 0))
		arms.append(arm)
		arm_rest.append(arm.position)
		feet.append(_take(src, "Foot" + tag, self, skins))
	for m in MOUTHS:
		_mouths[m] = _take(src, m, pivot, skins, true)
		_mouths[m].visible = m == MOUTHS[0]
	antenna = _take(src, &"Antenna", pivot, skins)
	src.free()
	var h := Wardrobe.wearable(hat_id)
	if h:
		wear(h)
	set_face(BlobMood.new(1))


## Hut aufsetzen, auch einen, den es im Kleiderschrank nicht gibt (Paketbote). Ersetzt die Antenne.
func wear(h: HatData) -> void:
	if antenna:
		antenna.free()
		antenna = null
	var worn := HatBuilder.build(h)
	pivot.add_child(worn)
	top = maxf(top, HatBuilder.top_of(worn))


## Mimik anwenden; Blinzeln schließt beide Lider zusätzlich.
func set_face(f: BlobMood) -> void:
	var blink := f.blink_amount()
	_pupil_size = f.pupil
	for i in _eyes.size():
		var sgn := -1.0 if i == 0 else 1.0
		_lids_up[i].rotation.x = lerpf(LID_UP.x, LID_UP.y, maxf(f.up, blink))
		_lids_low[i].rotation.x = lerpf(LID_LOW.x, LID_LOW.y, maxf(f.low, blink))
		_pupils[i].transform = pupil_pose(f.pupil, _look)
		_brows[i].position = _brow_rest[i] + Vector3(0, f.brow - blink * 0.006, 0)
		_brows[i].rotation.z = -sgn * f.tilt
	for m: StringName in _mouths:
		var node: Node3D = _mouths[m]
		node.visible = m == f.mouth
		if node.visible:
			node.scale = Vector3(f.pop, f.pop, 1.0)


## Blickrichtung der Pupillen: yaw nach links positiv, pitch nach oben positiv (rad).
func look(yaw: float, pitch: float) -> void:
	_look = Vector2(clampf(yaw, -LOOK_MAX.x, LOOK_MAX.x), clampf(pitch, -LOOK_MAX.y, LOOK_MAX.y))
	for p in _pupils:
		p.transform = pupil_pose(_pupil_size, _look)


## Lage einer Pupille für Größe und Blick. Nur schmaler gemacht sänke der Rand der Kappe in den
## Augapfel; sie wird deshalb auch flacher und rückt nach vorn, bis sie wieder auf der Kugel liegt.
static func pupil_pose(size: float, gaze: Vector2) -> Transform3D:
	var edge := asin(minf(sin(PUPIL_ANGLE) * size, 1.0))
	var flat := (1.0 - cos(edge)) / (1.0 - cos(PUPIL_ANGLE))
	var turn := Basis.from_euler(Vector3(gaze.y, gaze.x, 0.0))
	return Transform3D(turn * Basis.from_scale(Vector3(size, size, flat)), turn * Vector3(0, 0, -PUPIL_R * (1.0 - flat)))


## Füße in Ruhelage (i: 0 links, 1 rechts).
static func foot_rest(i: int) -> Vector3:
	return Vector3(-FOOT_REST.x if i == 0 else FOOT_REST.x, FOOT_REST.y, FOOT_REST.z)


## Schatten: normal, oder unsichtbar mit Schatten (eigener Blob in der Ich-Ansicht).
func set_shadow_only(only: bool) -> void:
	for mi in ModelLib.meshes(self):
		mi.layers = 1 | (mi.layers & ~VIEW) | int(mi.get_meta(OTHERS, 0))
		if only:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		elif mi.has_meta(NO_SHADOW):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for l in _labels():
		l.layers = 1
		l.visible = not only


## Ich-Ansicht vor einem Spiegel: ganz da mit normalem Schatten, aber auf der Ebene, die die eigene Kamera
## auslässt (Reflections). set_shadow_only hebt es wieder auf.
func show_in_mirror() -> void:
	for mi in ModelLib.meshes(self):
		if mi.layers != LAYER_SELF:
			mi.set_meta(OTHERS, mi.layers & ~VIEW)
			mi.layers = LAYER_SELF
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mi.has_meta(NO_SHADOW) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for l in _labels():
		l.layers = LAYER_SELF
		l.visible = true


## Schrift am Hut: wirft nie Schatten, ist in der Ich-Ansicht also ganz weg.
func _labels() -> Array[Label3D]:
	var out: Array[Label3D] = []
	out.assign(pivot.find_children("*", "Label3D", true, false))
	return out


## Einzelner Arm für die Ich-Ansicht: side -1 links, 1 rechts.
static func arm(c: Color, side: float) -> BlobArm:
	var src := ModelLib.scene(FILE)
	var a := _arm(src, "L" if side < 0.0 else "R", materials(c))
	a.position = Vector3.ZERO
	_part(a.mesh, Vector4(0, 0.75, 0, 0))
	a.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	src.free()
	return a


## Arm samt Skelett aus der geladenen Szene lösen.
static func _arm(src: Node3D, tag: String, skins: Dictionary) -> BlobArm:
	var rig := src.find_child("Rig" + tag, true, false) as Node3D
	var bones := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mi in ModelLib.meshes(bones):
		ModelLib.paint(mi, skins)
		mi.owner = null
	bones.owner = null
	bones.get_parent().remove_child(bones)
	var a := BlobArm.new(bones, tag == "R")
	a.name = "Arm" + tag
	a.position = rig.position
	return a


## Alle Materialien eines Blobs in dieser Farbe, Schlüssel wie in Blender.
static func materials(c: Color) -> Dictionary:
	if _mats.has(c):
		return _mats[c]
	if _skin == null:
		_skin = load("res://actors/blob/blob_skin.gdshader")
	var skin := ShaderMaterial.new()
	skin.shader = _skin
	skin.set_shader_parameter("base", _tone(c))
	skin.set_shader_parameter("tummy", _tone(c.lightened(0.42)))
	skin.set_shader_parameter("blush", _tone(Color("ff6f8b").lerp(c, 0.35)))
	_mats[c] = {
		"skin": skin,
		"foot": Palette.mat(c.darkened(0.2)),
		"brow": Palette.mat(c.darkened(0.48)),
		"sole": Palette.mat(c.lightened(0.6)),
		"band": Palette.mat(c.lightened(0.62)),
		"bulb": Palette.mat(c.lightened(0.5), 1.2),
	}
	return _mats[c]


## Haut bleibt etwas frischer als die Umgebung, damit man Mitspieler sofort sieht.
static func _tone(c: Color) -> Color:
	return Palette.natural(c).lerp(c, 0.4)


## Teil aus der geladenen Szene lösen, einfärben und umhängen.
static func _take(src: Node3D, part_name: StringName, to: Node3D, skins: Dictionary, small := false) -> Node3D:
	var n := src.find_child(part_name, true, false) as Node3D
	for mi in ModelLib.meshes(n):
		ModelLib.paint(mi, skins)
		if small:
			mi.set_meta(NO_SHADOW, true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.owner = null
	for c: Node in n.find_children("*", "", true, false):
		c.owner = null
	n.get_parent().remove_child(n)
	if to:
		to.add_child(n)
	return n


static func _part(n: Node3D, v: Vector4) -> void:
	(n as MeshInstance3D).set_instance_shader_parameter(&"part", v)
