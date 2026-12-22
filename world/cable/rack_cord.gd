class_name RackCord
extends Node3D
## Das Stromkabel eines Racks: Seil, Stecker, Zustand und die Stelle zum Zugreifen.
## Wer was darf, entscheidet RackCords; hier steht, wo alles liegt.

## Am Rack (lokal): Austritt unten rechts, daneben liegt der aufgerollte Rest
const EXIT := Vector3(0.335, 0.07, 0.30)
const COIL := Vector3(0.575, 0.0, 0.02)
## Je Rack eine Farbe, damit man in der Halle sieht, welches Kabel zu welchem gehört
const COLORS: Array[Color] = [Color("ff9433"), Color("4a8fe0"), Color("3fb587"), Color("e0679a"), Color("f2c53d")]
const HOLDER_POINTS := 11          ## so viele Stücke vor der eigenen Hand stolpert man nicht
const BODY_ROOM := 0.05            ## m Luft, bis das Kabel als aus dem Träger heraus gilt

var index := 0
var rack: Rack
var cords: RackCords
var cable: Cable
var state := CordState.new()
var target: PlugTarget
var grip := CableRules.Grip.new()
## Zug, den der Träger gerade spürt (N), und der Weg von seiner Hand zum Kabelende
var strain := 0.0
var to_end := Vector3.ZERO

## Wer den Stecker hält oder eben losließ und noch im Kabel steht
var passes: Blob

var _plug: Node3D
var _yank := 0.0


func _init(i: int, r: Rack, c: RackCords) -> void:
	index = i
	rack = r
	cords = c
	name = "Cord%d" % i
	cable = Cable.new(COLORS[i % COLORS.size()])
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plug = ModelShelf.take(PlugItem.FILE, PlugItem.ID)
	target = PlugTarget.new(self)
	add_child(cable)
	add_child(_plug)
	add_child(target)
	cable.contacts.mask |= CableContacts.BLOBS


## Womit der Träger es in der Hand zeigt
func item() -> ItemInstance:
	return PlugItem.item()


func points() -> int:
	return cable.rope.pos.size()


func exit() -> Vector3:
	return rack.global_transform * EXIT


## Aufgerollt neben dem Rack, Stecker obenauf.
func lay_coil() -> void:
	cable.lay(CableRules.coil(exit(), rack.global_transform * COIL, rack.global_position.y, CableRules.LENGTH,
			rack.global_basis.z), CableRules.LENGTH, true)
	show_plug()


## In der Dose, mit dem übrigen Kabel in Runden am Boden.
func lay_plugged() -> void:
	var at := cord_point()
	cable.lay(CableRules.run(exit(), rack.global_transform * COIL, rack.global_position.y, CableRules.LENGTH, at,
			socket_pose().basis.z), CableRules.LENGTH, true)
	show_plug()


func strip() -> PowerStripVisual:
	return cords.strip_of(rack, state.circuit)


func socket_pose() -> Transform3D:
	var s := strip()
	return s.plug_at(state.socket, rack.global_position) if s else Transform3D(Basis(), exit())


## Hier verlässt das Kabel den eingesteckten Stecker.
func cord_point() -> Vector3:
	return socket_pose() * PowerStripVisual.PLUG_CORD


func pack() -> PackedByteArray:
	return CableRules.pack(cable.rope.pos, exit())


func unpack(data: PackedByteArray) -> PackedVector3Array:
	return CableRules.unpack(data, exit(), points())


## Der eigene Blob lässt los (F, Umfallen, Einsteigen, Kiste aufheben).
func release() -> void:
	cords.request_drop(self)


## Straffes Kabel hält den Träger zurück.
func brake(v: Vector3) -> Vector3:
	return CableRules.brake(v, to_end, strain)


## Läuft das Kabel gerade durch diesen Blob?
func runs_through(b: Blob) -> bool:
	return CableRules.near_body(cable.rope.pos, b.global_position, Blob.RADIUS + BODY_ROOM, Blob.HEIGHT)


## Nach jedem Zustandswechsel, auf jedem Rechner.
func reset_pull() -> void:
	grip.worry = 0.0
	strain = 0.0
	to_end = Vector3.ZERO
	_yank = 0.0


## Host: Reißt der Zug den Stecker aus der Dose?
func yanked(delta: float) -> bool:
	if cable.resting or cable.arrival() < 1.0 or cable.rope.end_pull() < CableRules.SOCKET_HOLD:
		_yank = maxf(0.0, _yank - delta)
		return false
	_yank += delta
	return _yank > CableRules.SOCKET_TIME


## Stecker zeichnen: in der Dose, in der Hand (dann zeigt ihn der Blob) oder am Kabelende.
func show_plug(hand: Node3D = null) -> void:
	_plug.visible = hand == null
	if hand:
		var at := hand.get_global_transform_interpolated() if hand.is_physics_interpolated_and_enabled() else hand.global_transform
		cable.attach(at * PowerStripVisual.PLUG_CORD)
		return
	var sits := cable.arrival() if state.mode == CordState.PLUGGED else 0.0
	if sits >= 1.0:
		_plug.global_transform = socket_pose()
	else:
		var z := cable.tip_dir()
		var x := Vector3.UP.cross(z)
		x = x.normalized() if x.length() > 0.05 else rack.global_basis.x
		var pose := Basis(x, z.cross(x), z)
		if sits > 0.0:
			pose = Basis(pose.get_rotation_quaternion().slerp(socket_pose().basis.get_rotation_quaternion(), sits))
		_plug.global_transform = Transform3D(pose, cable.tip() - pose * PowerStripVisual.PLUG_CORD + Vector3.UP * 0.004)
	target.global_transform = _plug.global_transform


func plug_position() -> Vector3:
	return cord_point() if state.mode == CordState.PLUGGED else cable.tip()
