class_name TurnkeyRow
extends Node3D
## Die acht Stellplätze für schlüsselfertige Racks links und rechts der Gasse in der Halle. Gleicht
## die Plätze mit TurnkeyFloor ab und meldet dem Host, wo gerade etwas im Weg steht.

const X := 1.8
const Z: Array[float] = [-1.7, -0.05, 1.6, 3.25]
const EVERY := 0.25
## So viel Boden braucht eine Kiste (halbe Kantenlängen, auf dem Platz gedreht)
const NEED := Vector2(0.85, 0.85)
const VAN_HALF := Vector2(1.05, 2.6)

var world: Node3D             ## World, für Blob und Meldungen
var racks: Array[TurnkeyRack] = []
var _wait := 0.0
var _known := false           ## der erste Abgleich nach dem Mieten, Laden oder Beitreten zeigt den Stand ohne Bewegung


## Plätze vom Tor aus: zuerst hinten an den Racks, abwechselnd links und rechts.
static func place(spot: int) -> Transform3D:
	var left := spot % 2 == 0
	return Transform3D(Basis(Vector3.UP, PI * 0.5 if left else -PI * 0.5), Vector3(-X if left else X, 0, Z[spot / 2]))


func _ready() -> void:
	name = "Stellplaetze"
	for i: int in TurnkeyFloor.spots_at(TurnkeyFloor.HALL):
		var r := TurnkeyRack.new()
		r.name = "Platz%d" % (i + 1)
		r.spot = i
		r.transform = place(i)
		add_child(r)
		racks.append(r)
	refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if Game.sim and not Game.mirror:
		Game.sim.floor_racks.blocked = _blocked()
	refresh()


## Stand der Simulation auf die Plätze übertragen.
func refresh() -> void:
	var sim: GameSim = Game.sim
	visible = sim != null and sim.sites.is_rented(TurnkeyFloor.HALL)
	if sim == null:
		return
	for r in racks:
		var was := r.occupied()
		var server: Dictionary = sim.pool.servers.get(TurnkeyFloor.uid_of(r.spot), {})
		r.apply(sim.floor_racks.at(r.spot), sim.floor_racks.dead_trays(r.spot, sim.pool), bool(server.get("powered", false)),
			sim.floor_racks.compute(r.spot, sim.pool), _known)
		if r.occupied() and not was:
			_step_aside(r)
	_known = visible


## Plätze, auf denen der Van, ein Blob oder etwas Loses steht: Dort setzt die Spedition nichts ab.
func _blocked() -> Dictionary:
	var out := {}
	var things: Array[Transform3D] = []
	for n: Node in get_tree().get_nodes_in_group(&"blobs") + get_tree().get_nodes_in_group(&"props"):
		if n is Node3D:
			things.append(global_transform.affine_inverse() * (n as Node3D).global_transform)
	var cars: Array[Transform3D] = []
	for n: Node in get_tree().get_nodes_in_group(&"vehicles"):
		if n is Node3D:
			cars.append(global_transform.affine_inverse() * (n as Node3D).global_transform)
	for r in racks:
		var at := Vector2(r.position.x, r.position.z)
		if things.any(func(xf: Transform3D) -> bool: return on_spot(at, xf.origin)) \
				or cars.any(func(xf: Transform3D) -> bool: return car_on_spot(at, xf)):
			out[r.spot] = true
	return out


static func on_spot(at: Vector2, p: Vector3) -> bool:
	return absf(p.x - at.x) < NEED.x + 0.3 and absf(p.z - at.y) < NEED.y + 0.3 and p.y < 3.0


## Van als gedrehtes Rechteck gegen den Platz als Kreis (etwas großzügig).
static func car_on_spot(at: Vector2, car: Transform3D) -> bool:
	var local := car.affine_inverse() * Vector3(at.x, car.origin.y, at.y)
	return absf(local.x) < VAN_HALF.x + NEED.x and absf(local.z) < VAN_HALF.y + NEED.y


## Steht der eigene Blob beim Gast doch mitten auf dem Platz, rückt er in die Gasse.
func _step_aside(r: TurnkeyRack) -> void:
	var blob: Blob = world.local_blob if world else null
	if not is_instance_valid(blob):
		return
	var p := to_local(blob.global_position)
	if absf(p.x - r.position.x) < 1.1 and absf(p.z - r.position.z) < 1.1 and p.y < 2.8:
		blob.global_position = to_global(Vector3(0, p.y + 0.05, p.z))
