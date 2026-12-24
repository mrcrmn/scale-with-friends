class_name RodHold
extends RefCounted
## Haltung mit der Angel: ausholen, auswerfen, warten, im Drill dagegenhalten und kurbeln. Rechnet, wohin die
## Rute zeigt, und daraus beide Hände; Ich- und Außenansicht teilen sich den Ablauf. Dazu biegt sich hier das
## Modell (Glieder „Seg1…5“, Kurbel „Crank“ aus build_fishing.py). Wer angelt, setzt die Felder (RodHand), bei
## Mitspielern tut es FishingSync aus dem Netz.

## Rechte Hand vor der Kamera und am Körper
const VIEW_AT := Vector3(0.20, -0.275, -0.50)
const BODY_AT := Vector3(0.29, 0.66, -0.38)
const REST_UP := 0.62            ## rad: so steil steht die Rute beim Gehen und Warten
const BACK_UP := 2.05            ## … beim Ausholen
const CAST_UP := 0.12            ## … am Ende des Wurfs
const FIGHT_UP := 0.98           ## … im Drill
const INWARD := 0.13             ## zur Bildmitte gedreht
const LEAN := 0.62
const FLICK_S := 0.55
const FLICK_HIT := 0.13          ## s, nach denen die Schnur losfliegt
const BEND_SHARE: Array[float] = [0.08, 0.14, 0.22, 0.27, 0.29]
const BEND_MOST := 1.75          ## rad bei voller Spannung
const TIP := Vector3(0, 0.120, 0)            ## Spitze, vom letzten Glied aus
const CRANK_AT := Vector3(0.015, -0.398, 0.023)
const KNOB_AT := Vector3(0.0425, -0.438, 0.023)
## Modell → Rute zeigt nach vorn, Rolle hängt nach unten, Kurbel links
const FORWARD := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

var wind := 0.0                  ## 0 bis 1: ausgeholt
var fight := 0.0                 ## 0 bis 1: ein Fisch hängt daran
var lean := 0.0                  ## −1 links bis 1 rechts
var load := 0.0                  ## Zug an der Spitze, 0 bis 1
var pull := 0.0                  ## Zug zur Seite, −1 bis 1
var reel := 0.0                  ## Umdrehungen je Sekunde
var crank := 0.0

var _flick := INF
var _wind := 0.0
var _fight := 0.0
var _lean := 0.0
var _whip := Jiggle.new(210.0, 7.0)          ## Spitze schwingt nach: x zur Seite, y auf und ab
var _nod := Jiggle.new(120.0, 11.0)          ## Ruck in der Hand

static var _left: GripSolver.Result


static func holds(it: ItemInstance) -> bool:
	return it != null and it.data is ToolData and (it.data as ToolData).tool_kind == &"rod"


## Auswerfen: Die Rute schnellt nach vorn.
func flick() -> void:
	_flick = 0.0
	wind = 0.0


## Ruck an der Rute (Biss, Anschlag, Ausreißer)
func jolt(strength: float) -> void:
	_nod.kick(Vector3(0, -2.4 * strength, 0))
	_whip.kick(Vector3(0, 9.0 * strength, 0))


func reset() -> void:
	wind = 0.0
	fight = 0.0
	lean = 0.0
	load = 0.0
	pull = 0.0
	reel = 0.0


func step(dt: float) -> void:
	var before := _flick
	_flick += dt
	if before < FLICK_HIT and _flick >= FLICK_HIT:
		_whip.kick(Vector3(0, 13.0, 0))
	_wind = lerpf(_wind, wind, 1.0 - exp(-16.0 * dt))
	_fight = lerpf(_fight, fight, 1.0 - exp(-7.0 * dt))
	_lean = lerpf(_lean, lean, 1.0 - exp(-9.0 * dt))
	crank = fposmod(crank + reel * TAU * dt, TAU)
	_whip.step(dt)
	_nod.step(dt)


func _up() -> float:
	var up := lerpf(REST_UP, FIGHT_UP, _fight)
	if _flick < FLICK_S:
		var hit := FLICK_HIT * 1.35
		up = lerpf(BACK_UP, CAST_UP, smoothstep(0.0, hit, _flick)) if _flick < hit else lerpf(CAST_UP, up, smoothstep(hit, FLICK_S, _flick))
	else:
		up = lerpf(up, BACK_UP, smoothstep(0.0, 1.0, _wind))
	return up + _nod.value.y * 0.10


## Lage der Rute (nur Drehung), Blickrichtung −Z
func _aim(inward: float) -> Basis:
	return Basis(Vector3.UP, inward - _lean * LEAN) * Basis(Vector3.RIGHT, _up()) * FORWARD


## Rechte Hand vor der Kamera. grip: Griff der Rute (Grips.of)
func in_view(grip: GripSolver.Result) -> Transform3D:
	var at := VIEW_AT + Vector3(_lean * 0.05, _nod.value.y * 0.012 + 0.03 * _fight, 0.05 * _fight)
	at += Vector3(0.05, 0.13, 0.16) * smoothstep(0.0, 1.0, _wind)
	if _flick < FLICK_S:
		at += Vector3(-0.03, 0.02, -0.13) * sin(clampf(_flick / FLICK_S, 0.0, 1.0) * PI)
	return Transform3D(_hand(_aim(INWARD), grip), at)


## … und am Körper (Körpermaß)
func at_body(grip: GripSolver.Result) -> Transform3D:
	var at := BODY_AT + Vector3(0.0, 0.14, 0.20) * smoothstep(0.0, 1.0, _wind) + Vector3(0, 0.02, 0.03) * _fight
	return Transform3D(_hand(_aim(INWARD * 1.6), grip), at)


static func _hand(item: Basis, grip: GripSolver.Result) -> Basis:
	return item * grip.item.basis.orthonormalized().inverse()


# --- Linke Hand an der Kurbel ---------------------------------------------------------------------

## at: Lage der Rute, in denselben Koordinaten wie das Ergebnis
func left_hand(at: Transform3D) -> Transform3D:
	var arm := KNOB_AT - CRANK_AT
	return at * Transform3D(Basis(), arm.rotated(Vector3.RIGHT, crank) - arm) * HandShape.mirrored(left_grip().item).affine_inverse()


static func left_grip() -> GripSolver.Result:
	if _left == null:
		var grip: GripData = load("res://data/grips/angelrute_links.tres")
		var model := ModelShelf.take("fishing.glb", &"angelrute")
		_left = GripSolver.solve(Grips.scan(model, grip.at, GripSolver.REACH / grip.scale, Grips.STEP / grip.scale), grip, HandShape.get_shape())
		model.free()
	return _left


# --- Modell ---------------------------------------------------------------------------------------

## Glieder biegen und Kurbel drehen
func pose(model: Node3D) -> void:
	if model == null or not is_instance_valid(model):
		return
	if not model.has_meta(&"segs"):
		var list: Array[Node3D] = []
		for k in range(1, 6):
			list.append(model.find_child("Seg%d" % k, true, false) as Node3D)
		model.set_meta(&"segs", list)
		model.set_meta(&"crank", model.find_child("Crank", true, false))
	var segs: Array = model.get_meta(&"segs")
	var down := clampf(load, 0.0, 1.0) * BEND_MOST + _whip.value.y * 0.16
	if _flick < FLICK_HIT * 1.35:
		down -= 0.7                                 # beim Wurf bleibt die Spitze zurück
	down -= _wind * 0.12
	var side := pull * load * 0.7 + _whip.value.x * 0.16
	for k in segs.size():
		if segs[k]:
			(segs[k] as Node3D).rotation = Vector3(down * BEND_SHARE[k], 0.0, side * BEND_SHARE[k])
	var knob := model.get_meta(&"crank") as Node3D
	if knob:
		knob.rotation.x = crank


## Spitze der Rute in der Welt
static func tip(model: Node3D) -> Vector3:
	if model == null or not is_instance_valid(model) or not model.is_inside_tree():
		return Vector3.INF
	var last: Node3D = model.get_meta(&"segs", [null])[-1]
	return (last if last else model).global_transform * (TIP if last else Vector3(0, 0.87, -0.04))
