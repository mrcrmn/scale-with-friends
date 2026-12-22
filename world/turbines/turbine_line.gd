class_name TurbineLine
extends RackCord
## Stromkabel einer Turbine oder Tankschlauch: hängt an einer Federtrommel, die so viel Leine gibt, wie
## die Hand zieht, und sie wieder aufrollt, sobald man loslässt. Lose herumliegen kann sie nicht, deshalb
## gibt es nur drei Zustände: aufgerollt (LOOSE), in der Hand (HELD), eingesteckt (PLUGGED).
##
## Das Seil rechnet, wer das Ende hält; eingesteckt rechnet er weiter, bis es liegt, dann friert es ein.
## Wer was darf, entscheidet TurbineSync.

const LENGTH := 30.0                   ## m auf der Trommel
const PIECES := 90
const FEEL := 5.0                      ## N Zug, ab dem die Trommel nachgibt
const PAY := 9.0                       ## m/s, so schnell gibt sie Leine
const REEL := 1.4                      ## m/s, so schnell holt sie Lose ein, während man hält
const HOME_PACE := 13.0                ## m/s beim Aufrollen nach dem Loslassen
const LIE_DOWN := 4.0                  ## s, spätestens dann liegt ein eingestecktes Kabel still

var sync: Node
var key: StringName
var item_id: StringName
var exit_at: Callable                  ## () -> Vector3: Austritt an der Trommel
var holster: Callable                  ## () -> Transform3D: Hier hängt das Ende, wenn alles aufgerollt ist
var seat: Callable                     ## () -> Transform3D: Dose oder Stutzen
var floor_y: Callable                  ## () -> float: Boden unter der Trommel
var cord_at := Vector3(0.0, 0.036, 0.10)       ## Wo das Kabel aus dem Stecker kommt
var paid := 0.0                        ## m draußen
var worker := 0                        ## wer das eingesteckte Kabel noch zu Ende rechnet
var spot: TurbineSpot                  ## zum Greifen am Ende

var _home := -1.0                      ## s seit dem Loslassen, −1 = rollt nicht auf
var _path := PackedVector3Array()
var _lying := 0.0


func _init(s: Node, id: StringName, model: StringName, color: Color, thick: float) -> void:
	super(0, null, null)
	sync = s
	key = id
	item_id = model
	name = "Line_%s" % id
	_plug.queue_free()
	_plug = ModelShelf.take(TrailerModel.FILE, model)
	add_child(_plug)
	cable.paint(color, thick)
	cable.contacts.mask = CableContacts.WORLD      # Reifen und Kisten dürfen darüber
	cable.visible = false
	state.come_loose()


func item() -> ItemInstance:
	return LineItem.find(item_id)


func exit() -> Vector3:
	return exit_at.call()


func socket_pose() -> Transform3D:
	return seat.call()


func cord_point() -> Vector3:
	return socket_pose() * cord_at


func plug_position() -> Vector3:
	match state.mode:
		CordState.PLUGGED:
			return socket_pose().origin
		CordState.HELD:
			return cable.tip()
	return (holster.call() as Transform3D).origin


func release() -> void:
	sync.request_drop(self)


func is_home() -> bool:
	return state.mode == CordState.LOOSE and _home < 0.0


## Anteil der Leine, der draußen ist (für die Trommel)
func out_share() -> float:
	return clampf(paid / LENGTH, 0.0, 1.0)


# --- Zustände, auf jedem Rechner -------------------------------------------------------------------

## Aus der Halterung in die Hand (mine: dieser Rechner hält sie)
func take(from_home: bool, hand: Vector3, mine_now: bool) -> void:
	_home = -1.0
	if from_home:
		var a := exit()
		var way := maxf(a.distance_to(hand), 0.3)
		_lay(PackedVector3Array([a, a.lerp(hand, 0.5) + Vector3.DOWN * minf(0.12, way * 0.2), hand]), way * 1.08 + 0.1)
	cable.visible = true
	cable.simulated = mine_now
	cable.hold(hand)
	worker = 0


## Eingesteckt, by hat es getan.
func seat_in(by: int, mine_now: bool) -> void:
	worker = by
	_lying = 0.0
	cable.visible = true
	cable.simulated = mine_now
	cable.pin(cord_point())
	cable.detach()


## Losgelassen: Die Feder holt die Leine auf ihrem Weg zurück.
func reel_home() -> void:
	cable.let_loose()
	cable.detach()
	cable.simulated = false
	worker = 0
	_path = cable.rope.pos.duplicate()
	_home = 0.0 if cable.visible and _path.size() > 1 else -1.0
	if _home < 0.0:
		stow()


func stow() -> void:
	_home = -1.0
	paid = 0.0
	cable.visible = false
	show_plug()


## Steckt schon (Spielstand, spätes Beitreten)
func lie_on(way: PackedVector3Array) -> void:
	_home = -1.0
	worker = 0
	_lay(way, CableRope.length_of(way))
	cable.visible = true
	cable.simulated = false
	cable.rope.pinned = true
	show_plug()


func _lay(way: PackedVector3Array, length: float) -> void:
	paid = length
	cable.lay(CableRope.spread(way, PIECES + 1), length, false, PIECES)


func points() -> int:
	return PIECES + 1


# --- Je Schritt --------------------------------------------------------------------------------------

## Der Träger: Hand nachführen, Trommel gibt oder holt Leine. Gibt true zurück, wenn der Stecker entgleitet.
func pull(b: Blob, hand: Vector3, delta: float) -> bool:
	var rope := cable.rope
	rope.anchor = exit()
	cable.aim(hand)
	to_end = rope.end() - hand
	strain = rope.end_pull()
	var straight := rope.anchor.distance_to(hand)
	var short := straight * 1.03 + 0.12 - paid
	if (strain > FEEL or short > 0.0) and paid < LENGTH:
		paid = minf(LENGTH, paid + maxf(PAY * clampf(strain / 40.0, 0.25, 1.0) * delta, minf(short, PAY * 2.0 * delta)))
	elif strain < 2.0 and paid > straight * 1.12 + 0.7:
		paid -= REEL * delta
	rope.seg = paid / PIECES
	if paid < LENGTH - 0.01:
		# Solange noch Leine da ist, bremst nichts
		strain = 0.0
		grip.worry = 0.0
		return false
	return grip.pull(to_end.length(), strain, Vector2(b.velocity.x, b.velocity.z).length(), delta)


## Aufrollen und zur Ruhe kommen. Gibt true zurück, wenn ein selbst gerechnetes Kabel jetzt liegt.
func settle(delta: float) -> bool:
	if _home >= 0.0:
		_home += delta
		var whole := CableRope.length_of(_path)
		var left := whole - HOME_PACE * _home * smoothstep(0.0, 0.25, _home)
		if left <= 0.35:
			stow()
			Sfx.play("clack", plug_position(), -8.0, 1.1)
			return false
		paid = left
		cable.follow(CableRope.spread(cut(_path, left), PIECES + 1), true)
		return false
	if state.mode != CordState.PLUGGED or not cable.simulated:
		return false
	_lying += delta
	if cable.arrival() < 1.0 or not (cable.resting or _lying > LIE_DOWN):
		return false
	freeze()
	return true


## Ab hier rechnet niemand mehr daran.
func freeze() -> void:
	cable.follow(cable.rope.pos.duplicate(), true)
	cable.simulated = false
	worker = 0


## Das vordere Stück eines Linienzugs, so lang wie length
static func cut(way: PackedVector3Array, length: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var done := 0.0
	for i in way.size():
		if i > 0:
			var step := way[i - 1].distance_to(way[i])
			if done + step >= length:
				out.append(way[i - 1].lerp(way[i], (length - done) / maxf(step, 1e-6)))
				return out
			done += step
		out.append(way[i])
	return out


func show_plug(hand: Node3D = null) -> void:
	_plug.visible = hand == null
	if hand:
		var at := hand.get_global_transform_interpolated() if hand.is_physics_interpolated_and_enabled() else hand.global_transform
		cable.attach(at * cord_at)
		return
	if is_home():
		_plug.global_transform = holster.call()
	elif state.mode == CordState.PLUGGED and cable.arrival() >= 1.0:
		_plug.global_transform = socket_pose()
	else:
		var z := cable.tip_dir()
		var x := Vector3.UP.cross(z)
		x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		var pose := Basis(x, z.cross(x), z)
		if state.mode == CordState.PLUGGED:
			pose = Basis(pose.get_rotation_quaternion().slerp(socket_pose().basis.get_rotation_quaternion(), cable.arrival()))
		_plug.global_transform = Transform3D(pose, cable.tip() - pose * cord_at)
	if spot:
		spot.global_transform = _plug.global_transform
