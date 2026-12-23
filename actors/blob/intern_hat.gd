class_name InternHat
extends Node
## Was am Praktikanten-Hut lebt: Das Namensschild bekommt seine Schrift, und der Pappträger mit den Bechern
## schwankt, wenn der Blob läuft, springt oder kippt. Modell: tools/blender/build_intern_hat.py.

const SHAPE := &"intern"
const BADGE := Vector2(0.262, 0.136)      ## Namensschild wie im Blender-Skript
const FACE := 0.0088                      ## so weit vor der Mitte des Schilds steht die Schrift (m)
const READ := 14.0                        ## m, bis dahin sind Buchstaben zu sehen
const TILT := 0.17                        ## rad, weiter kippt der Träger nicht
const PUSH := 1.0                         ## rad je m/s², bevor die Feder dagegenhält
const JOLT := 25.0                        ## m/s²: Mehr zählt nicht, z. B. beim Versetzen

var tray: Node3D
var _wearer: BlobVisual
var _spring := Jiggle.new(100.0, 4.0)
var _pos := Vector3.INF
var _vel := Vector3.ZERO


## Fertig gebauten Hut beschriften und zum Schwanken bringen.
static func dress(hat: Node3D) -> void:
	var badge := hat.find_child("InternBadge", true, false) as Node3D
	if badge:
		_write(badge, TranslationServer.translate("INTERN"), Palette.INK, Vector2(0, -0.016), Vector2(BADGE.x - 0.040, 0.066))
		_write(badge, TranslationServer.translate("HELLO, I'M THE"), Palette.WHITE, Vector2(-0.075, 0.045), Vector2(0.090, 0.022), 0.0070)
	var sway := InternHat.new()
	sway.name = "Sway"
	sway.tray = hat.find_child("InternTray", true, false) as Node3D
	hat.add_child(sway)


static func _write(badge: Node3D, text: String, color: Color, at: Vector2, room: Vector2, out := FACE) -> void:
	var l := Shapes.label(text, 64, color)
	l.font = UiKit.font(&"title")
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.visibility_range_end = READ
	l.position = Vector3(at.x, at.y, out)
	SlotMachineVisual.fit(l, room.x, room.y)
	badge.add_child(l)


func _ready() -> void:
	var n := get_parent()
	while n and not n is BlobVisual:
		n = n.get_parent()
	_wearer = n as BlobVisual


## Der Träger bleibt hinter der Bewegung zurück und schwingt nach.
func _process(delta: float) -> void:
	if tray == null or delta <= 0.0:
		return
	tray.visible = _wearer == null or not _wearer.seated   # im Van ist über der Kappe kein Platz mehr
	var body := tray.get_parent() as Node3D
	var pos := body.global_position
	if not _pos.is_finite():
		_pos = pos
	var vel := (pos - _pos) / delta
	var push := body.global_basis.orthonormalized().inverse() * (vel - _vel).limit_length(JOLT * delta) / delta
	_pos = pos
	_vel = vel
	var lag := _spring.step(delta, Vector3(push.z, 0.0, -push.x) * PUSH)
	lag = Vector3(lag.x, 0.0, lag.z).limit_length(TILT)
	tray.rotation = Vector3(-lag.x, 0.0, -lag.z)
