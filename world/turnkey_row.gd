class_name TurnkeyRow
extends Node3D
## Die Stellplätze eines Standorts für schlüsselfertige Racks: acht links und rechts der Gasse in der
## Halle, 24 im Rechenzentrum (plan). Gleicht die Plätze mit TurnkeyFloor ab und meldet dem Host, wo
## gerade etwas im Weg steht.

const X := 1.8
const Z: Array[float] = [-1.7, -0.05, 1.6, 3.25]
const EVERY := 0.25
const VAN_HALF := Vector2(1.05, 2.6)

var plan := TurnkeyPlan.new()  ## Lage und Größe der Plätze, vor dem Einhängen setzen
var world: Node3D             ## World, für Blob und Meldungen
var racks: Array[TurnkeyRack] = []
var _wait := 0.0
var _known := false           ## der erste Abgleich nach dem Mieten, Laden oder Beitreten zeigt den Stand ohne Bewegung


## Plätze der Halle vom Tor aus: zuerst hinten an den Racks, abwechselnd links und rechts.
static func place(spot: int) -> Transform3D:
	var left := spot % 2 == 0
	return Transform3D(Basis(Vector3.UP, PI * 0.5 if left else -PI * 0.5), Vector3(-X if left else X, 0, Z[spot / 2]))


func _ready() -> void:
	name = "Stellplaetze"
	for i: int in plan.spots():
		var r := TurnkeyRack.new()
		r.name = "Platz%d" % plan.number(i)
		r.spot = i
		r.plan = plan
		r.transform = plan.place(i)
		add_child(r)
		racks.append(r)
	refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if Game.sim and not Game.mirror:
		_report(Game.sim.floor_racks.blocked)
	refresh()


## Stand der Simulation auf die Plätze übertragen.
func refresh() -> void:
	var sim: GameSim = Game.sim
	visible = sim != null and sim.sites.is_rented(plan.site)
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
## Trägt nur die eigenen Plätze ein, die anderer Standorte bleiben stehen.
func _report(out: Dictionary) -> void:
	var things: Array[Transform3D] = []
	for n: Node in get_tree().get_nodes_in_group(&"blobs") + get_tree().get_nodes_in_group(&"props"):
		if n is Node3D:
			things.append(global_transform.affine_inverse() * (n as Node3D).global_transform)
	var cars: Array[Transform3D] = []
	for n: Node in get_tree().get_nodes_in_group(&"vehicles"):
		if n is Node3D:
			cars.append(global_transform.affine_inverse() * (n as Node3D).global_transform)
	for r in racks:
		if things.any(func(xf: Transform3D) -> bool: return plan.on_spot(r.spot, xf.origin)) \
				or cars.any(func(xf: Transform3D) -> bool: return plan.car_on_spot(r.spot, xf)):
			out[r.spot] = true
		else:
			out.erase(r.spot)


## Steht der eigene Blob beim Gast doch mitten auf dem Platz, rückt er vor die Front.
func _step_aside(r: TurnkeyRack) -> void:
	var blob: Blob = world.local_blob if world else null
	if not is_instance_valid(blob):
		return
	var p := to_local(blob.global_position)
	if plan.on_spot(r.spot, p):
		blob.global_position = to_global(plan.aside(r.spot, p))
