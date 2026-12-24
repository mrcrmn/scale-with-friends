class_name VanCam
extends RefCounted
## Die beiden Kameras im Van, aus Sicht eines Blobs auf seinem Platz. Cockpit: Der Kopf sitzt
## beweglich auf dem Hals, gibt Bremsen, Kurven und Schlägen etwas nach, gleicht Wanken teils aus
## und schaut ein wenig in die Kurve. Außen: läuft weich hinterher und zeigt beim Driften die Flanke.
## Alle Ausschläge sind klein und begrenzt und lassen sich mit motion() ganz abschalten.
## Stellschrauben stehen in VanTuning (cam_*, chase_*).

const FX_SETTINGS := "res://effects/fx_settings.gd"
const DISTANCE := 7.2
const TOW_BACK := 5.6                 ## m mehr Abstand mit Anhänger
const HEIGHT := 1.1                ## Blickpunkt über den Füßen auf dem Sitz (m)
const PITCH := -0.3                ## Außenkamera schaut etwas von oben
const HEAD_LIMIT := Vector3(0.07, 0.05, 0.09)
const RUMBLE_MOVE := 0.0028        ## m bei vollem Rütteln
const RUMBLE_TILT := 0.0026        ## rad
const RECENTER := 2.2              ## s ohne Maus, dann schaut die Außenkamera wieder nach vorn
const JUMP := 9.0                  ## m: weiter springt nur ein versetzter Van

static var _calm := -1

var _head := Jiggle.new(120.0, 14.0)
var _look := 0.0
var _yaw := INF
var _slope := 0.0
var _high := 0.0                   # geglättete Höhe des Blickpunkts
var _dist := DISTANCE
var _pull := 0.0
var _tow := 0.0
var _last := Vector3.INF
var _phase := 0.0
var _van: Van


## Stärke aller Kamerabewegungen, 0 bis 1: der Regler „Camera shake“ aus den Einstellungen für
## Effekte (FxSettings), --calm schaltet sie ab.
static func motion() -> float:
	if _calm < 0:
		_calm = 1 if OS.get_cmdline_user_args().has("--calm") else 0
	if _calm == 1:
		return 0.0
	return load(FX_SETTINGS).amount(&"shake") if ResourceLoader.exists(FX_SETTINGS) else 1.0


func attach(van: Van) -> void:
	detach()
	_van = van
	van.feel.bumped.connect(_on_bump)
	van.feel.landed.connect(_on_land)
	van.shifted.connect(_on_shift)
	_yaw = INF
	_last = Vector3.INF


## Die Außenkamera beginnt gleich an ihrem Platz, statt von ihrer letzten Lage herüberzuschwenken.
func snap() -> void:
	_yaw = INF


func detach() -> void:
	if _van and is_instance_valid(_van):
		_van.feel.bumped.disconnect(_on_bump)
		_van.feel.landed.disconnect(_on_land)
		_van.shifted.disconnect(_on_shift)
	_van = null


func _on_bump(strength: float) -> void:
	_head.kick(Vector3(0, -0.35 * strength, 0))


func _on_land(strength: float) -> void:
	_head.kick(Vector3(0, -0.85 * strength, -0.2 * strength))


## Schaltruck: Der Kopf nickt kurz nach vorn, wenn der Zug abreißt.
func _on_shift(up: bool, strength: float) -> void:
	_head.kick(Vector3(0, 0, (-0.16 if up else -0.08) * strength))


## Kopfbewegung im Sitz (m, lokal im Van).
func _step_head(dt: float) -> Vector3:
	var k := _van.tune.cam_sway / 9.81 * _head.stiffness
	var a := _van.feel.acc
	_head.step(dt, Vector3(-a.x * 0.8, -clampf(a.y, -12.0, 12.0) * 0.35, -a.z) * k)
	_head.value = _head.value.clamp(-HEAD_LIMIT, HEAD_LIMIT)
	return _head.value


## Kamera im Sitz. sx: Sitzpunkt (geglättet), eye: Augen darüber, yaw/pitch: Blick des Spielers.
func cockpit(dt: float, sx: Transform3D, eye: float, yaw: float, pitch: float) -> Transform3D:
	var tune := _van.tune
	var m := motion()
	_phase += dt * lerpf(46.0, 78.0, clampf(absf(_van.feel.speed) / 25.0, 0.0, 1.0))
	var head := _step_head(dt) * m
	var basis := sx.basis.orthonormalized()
	var up := basis.y
	if up.y > 0.6:                 # auf der Seite liegend: nichts ausgleichen
		var want := up.lerp(Vector3.UP, tune.cam_level * m).normalized()
		basis = Basis(Quaternion(up, want)) * basis
	# In die Kurve schauen, aber nur, wer ohnehin nach vorn schaut
	var ahead := (1.0 - smoothstep(0.35, 0.9, absf(yaw))) * smoothstep(2.0, 8.0, _van.feel.speed)
	var into := clampf(_van.feel.turn * 0.75 + _van.steer_input * 0.35, -1.0, 1.0)
	_look = lerpf(_look, into * ahead, 1.0 - exp(-3.2 * dt))
	var r := _van.feel.rumble * tune.cam_rumble * m
	var shake := Vector3(_wave(0.0), _wave(7.7), _wave(15.1)) * r
	var turn := Basis(Vector3.UP, yaw - _look * tune.cam_look * m)
	var nod := Basis(Vector3.RIGHT, pitch + head.z * 0.35 + head.y * 0.5 + shake.x * RUMBLE_TILT)
	var tilt := Basis(Vector3.BACK, head.x * -0.25 + shake.z * RUMBLE_TILT)
	return Transform3D(basis * turn * nod * tilt, sx.origin + sx.basis * (Vector3(0, eye, 0.08) + head + shake * RUMBLE_MOVE))


## Außenkamera. sx: Sitzpunkt (geglättet), seat_x: seitlicher Abstand des Sitzes von der Mitte.
func outside(dt: float, sx: Transform3D, seat_x: float, yaw: float, pitch: float) -> Transform3D:
	var tune := _van.tune
	var m := motion()
	_phase += dt * lerpf(46.0, 78.0, clampf(absf(_van.feel.speed) / 25.0, 0.0, 1.0))
	_step_head(dt)
	var forward := -sx.basis.z
	var car_yaw := atan2(-forward.x, -forward.z)
	var focus := sx.origin - sx.basis.x * seat_x + Vector3.UP * HEIGHT
	if _yaw == INF or focus.distance_to(_last) > JUMP:
		_yaw = car_yaw
		_high = focus.y
		_slope = asin(clampf(forward.y, -1.0, 1.0))
		_dist = DISTANCE
	_last = focus
	# Ohne Kamerabewegung klebt sie am Van wie früher, sonst läuft sie nach
	var goal := car_yaw - clampf(_van.feel.slide, -0.9, 0.9) * tune.chase_slide * m
	_yaw = lerp_angle(_yaw, goal, 1.0 - exp(-lerpf(40.0, tune.chase_lag, m) * dt))
	_slope = lerpf(_slope, asin(clampf(forward.y, -1.0, 1.0)), 1.0 - exp(-2.5 * dt))
	_high = clampf(lerpf(_high, focus.y, 1.0 - exp(-lerpf(40.0, 9.0, m) * dt)), focus.y - 0.6, focus.y + 0.6)
	focus.y = _high
	# Beim Beschleunigen fällt sie etwas zurück, beim Bremsen schließt sie auf
	_pull = lerpf(_pull, clampf(-_van.feel.acc.z * 0.09, -0.7, 0.55) * m, 1.0 - exp(-3.0 * dt))
	var orbit := Basis(Vector3.UP, _yaw + yaw) * Basis(Vector3.RIGHT, clampf(pitch + PITCH + _slope * 0.6 * cos(yaw), -1.1, 0.45))
	var back := orbit.z
	# Mit Anhänger weiter weg, damit er ganz im Bild ist und man rückwärts um die Ecke sieht
	_tow = lerpf(_tow, 1.0 if _van.towing else 0.0, 1.0 - exp(-2.0 * dt))
	focus.y += _tow * 0.9
	var reach := DISTANCE + _pull + _tow * TOW_BACK
	var q := PhysicsRayQueryParameters3D.create(focus, focus + back * reach, 1)
	var own: Array[RID] = [_van.get_rid()]
	if _van.towing:
		own.append(_van.towing.get_rid())
	q.exclude = own
	var hit := _van.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		reach = maxf(focus.distance_to(hit.position) - 0.3, 1.0)
	# Vor einer Wand sofort heran, danach gemächlich wieder zurück
	_dist = reach if reach < _dist else lerpf(_dist, reach, 1.0 - exp(-4.0 * dt))
	var r := _van.feel.rumble * tune.cam_rumble * m * 0.5
	orbit *= Basis(Vector3.BACK, _van.feel.turn * -0.018 * m + _wave(3.3) * RUMBLE_TILT * r)
	return Transform3D(orbit, focus + back * _dist + Vector3.UP * _wave(11.0) * RUMBLE_MOVE * r)


## Zusätzliches Blickfeld (Grad) nach Tempo.
func wide() -> float:
	var pace := clampf(absf(_van.feel.speed) / 33.0, 0.0, 1.15)
	return pow(pace, 1.4) * _van.tune.cam_fov * lerpf(0.35, 1.0, motion())


## Weiches Zittern zwischen −1 und 1, bei höherem Tempo schneller.
func _wave(shift: float) -> float:
	var x := _phase + shift
	return (sin(x) + sin(x * 1.61 + 1.3) * 0.6 + sin(x * 0.43 + 2.1) * 0.5) / 2.1
