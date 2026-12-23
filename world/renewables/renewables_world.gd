class_name RenewablesWorld
extends Node3D
## Sonne, Wind und Batterien in der Welt und über das Netz. Den Zustand liest jeder aus Game.sim (Gäste aus dem
## Spiegel des Hosts); hier gehen nur Wünsche an den Host (Tisch gewischt, Bremse gelöst, Wischer nehmen)
## und kurze Effekte an alle. Liegt als „Renewables“ unter der Welt, damit der Pfad überall gleich ist.

const WIPE_REACH := 6.5          ## m bis zur Tischmitte; weiter weg lehnt der Host ab
const BRAKE_REACH := 5.0
const SHED_REACH := 6.0
const MAP_EVERY := 2.0           ## s: so oft zeigt die Karte neue Zahlen

var world: Node
var plan: RenewablesPlan
var farm: SolarFarm
var wind: WindPark
var batteries: BatteryYard
var dc_batteries: BatteryYard    ## Reihe vor dem Rechenzentrum
var line: SolarLine
var hand: MopHand
var _map_t := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Renewables"
	plan = RenewablesPlan.new(w.town)
	farm = SolarFarm.new(plan)
	batteries = BatteryYard.new(plan)
	dc_batteries = BatteryYard.new(plan, Renewables.BATTERY_DC)
	_keep_grass_out(w.decor_spots)
	wind = WindPark.new(self, plan, w.day_night.clock)
	hand = MopHand.new(self)
	line = SolarLine.new(plan.line, _in_the_way)


func _ready() -> void:
	for n: Node in [farm, batteries, dc_batteries, line, wind, MopRack.new(self, plan.shed()), hand]:
		add_child(n)


## Kies und Platten: Hier wächst kein Gras hindurch
func _keep_grass_out(spots: DecorSpots) -> void:
	if spots == null:
		return
	var areas: Array[Rect2] = [DcBatteryPlan.strip()]
	if plan.line:
		areas.append(plan.line.yard_rect())
	for r in areas:
		spots.cover(r.get_center(), r.size * 0.5)


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _near(peer: int, at: Vector3, reach: float) -> bool:
	var b: Blob = world.blobs.get(peer)
	return b != null and b.global_position.distance_to(at) <= reach


## Steht hier gerade jemand oder der Van? Dann bekommt ein neuer Mast seine Kollision erst später.
func _in_the_way(at: Vector3, reach: float) -> bool:
	var there: Array = (world.blobs as Dictionary).values() + [world.van]
	return there.any(func(n: Variant) -> bool: return is_instance_valid(n) and (n as Node3D).global_position.distance_to(at) < reach)


func _process(delta: float) -> void:
	_map_t -= delta
	if _map_t <= 0.0 and Game.sim:
		_map_t = MAP_EVERY
		(world.places as Places).look.merge(RenewablesView.places(Game.sim.sources), true)


## Alle Ansichten sofort nachziehen (Startargumente, Prüfläufe)
func refresh() -> void:
	_map_t = 0.0
	farm.refresh(true)
	batteries.refresh()
	dc_batteries.refresh()
	line.refresh()
	wind.refresh()


# --- Paneele putzen ---------------------------------------------------------------------------------

func wipe(row: int, table: int) -> void:
	farm.show_wipe(row, table)
	if decides():
		_wipe(Net.my_id(), row, table)
	else:
		_req_wipe.rpc_id(1, row, table)


@rpc("any_peer", "call_remote", "reliable")
func _req_wipe(row: int, table: int) -> void:
	if Net.is_host():
		_wipe(multiplayer.get_remote_sender_id(), row, table)


func _wipe(peer: int, row: int, table: int) -> void:
	if Game.sim == null or row < 0 or row >= RenewablesPlan.ROW_ORDER.size() or table < 0 or table >= RenewablesPlan.tables() \
			or not _near(peer, plan.table(row, table), WIPE_REACH):
		return
	var s := SolarFarm.source()
	var was := s.mean_dust(row) if s and row < s.rows else 0.0
	var r := Renewables.wipe(Game.sim, row, table)
	if not r.ok:
		return
	var done: bool = r.row_done and was >= 0.05
	_show_wipe(peer, row, table, done)
	if Net.is_online():
		_show_wipe.rpc(peer, row, table, done)


@rpc("authority", "call_remote", "reliable")
func _show_wipe(_peer: int, row: int, table: int, done: bool) -> void:
	farm.show_wipe(row, table)
	if done:
		farm.show_row_done(row)


# --- Wischer aus dem Unterstand ---------------------------------------------------------------------

func request_mop() -> void:
	hand.expect_mop()
	if decides():
		_give_mop(Net.my_id())
	else:
		_req_mop.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_mop() -> void:
	if Net.is_host():
		_give_mop(multiplayer.get_remote_sender_id())


func _give_mop(peer: int) -> void:
	if SolarFarm.source() == null or not _near(peer, plan.shed().origin, SHED_REACH):
		return
	world.sync.give_item(peer, world.make_item(MopHand.ITEM))
	world.sync.fx_all(&"sound", plan.shed().origin + Vector3.UP * 1.5, ["pop", -6.0, 0.9])


# --- Rotorbremse --------------------------------------------------------------------------------------

func release_brake(i: int) -> void:
	if decides():
		_release(Net.my_id(), i)
	else:
		_req_brake.rpc_id(1, i)


@rpc("any_peer", "call_remote", "reliable")
func _req_brake(i: int) -> void:
	if Net.is_host():
		_release(multiplayer.get_remote_sender_id(), i)


func _release(peer: int, i: int) -> void:
	if Game.sim == null or i < 0 or i >= plan.turbines.size() or not _near(peer, plan.brake(i, world.valley).origin, BRAKE_REACH):
		return
	if not Renewables.release_brake(Game.sim, i).ok:
		return
	var at := plan.brake(i, world.valley).origin + Vector3.UP
	world.sync.fx_all(&"sound", at, ["thud", 2.0, 0.7])
	world.sync.fx_all(&"sound", at + Vector3.UP * 2.0, ["power_up", 0.0, 0.7])
	Game.send_state()
