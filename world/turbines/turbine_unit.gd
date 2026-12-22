class_name TurbineUnit
extends Node3D
## Eine Gasturbine in der Welt: Anhänger, Aussehen, Starkstromkabel und die Stellen zum Anfassen.
## Zustände kommen von TurbineSync; hier steht, was man wo sieht und drücken kann.

const LOOK_WAY := 14.0                 ## m: bis hierher sagt die Deichsel, wie weit der Van noch muss

var sync: Node
var id: StringName
var number := 1                        ## steht auf der Haube
var trailer := Trailer.new()
var model: TrailerModel
var line: TurbineLine


func _init(s: Node, source_id: StringName) -> void:
	sync = s
	id = source_id
	number = maxi(1, int(String(id).get_slice("_", 1)))
	name = "Unit_%s" % id
	trailer.name = "Trailer"
	trailer.surface_provider = s.world.van.surface_provider
	model = TrailerModel.new(trailer, number)
	trailer.add_child(model)
	add_child(trailer)
	line = TurbineLine.new(s, id, LineItem.PLUG, Color("2f2d38"), 0.021)
	line.exit_at = model.cable_exit
	line.holster = model.holster
	line.seat = func() -> Transform3D: return TurbinePlan.socket(maxi(line.state.socket, 0))
	line.floor_y = func() -> float: return trailer.global_position.y
	add_child(line)
	trailer.add_child(TurbineSpot.new(Vector3(0.9, 0.75, 1.35), Vector3(0.12, 0.62, -2.42), _hitch_text, _hitch))
	trailer.add_child(TurbineSpot.new(Vector3(0.16, 0.85, 0.95), Vector3(-1.02, 1.42, -1.0), _panel_text, _panel))
	trailer.add_child(TurbineSpot.new(Vector3(0.24, 0.42, 0.42), Vector3(-1.04, 1.42, 1.30), _filler_text, _filler))
	line.spot = TurbineSpot.new(Vector3(0.24, 0.26, 0.40), Vector3.ZERO, _plug_text, _plug)
	line.spot.top_level = true
	add_child(line.spot)


func source() -> TurbineSource:
	return TurbineFleet.by_id(Game.sim.sources, id) if Game.sim else null


static func busy(blob: Blob) -> bool:
	return blob.carried != null or blob.plug != null


# --- Deichsel ------------------------------------------------------------------------------------------

func _hitch_text(blob: Blob) -> String:
	if blob.vehicle:
		return ""
	if busy(blob):
		return tr("Hands full")
	var van: Van = sync.world.van
	if trailer.is_towed():
		return tr("E: Unhitch turbine %d") % number if absf(van.speed) < 0.8 else ""
	var why := hitch_problem(van)
	if why != "":
		return why
	return tr("E: Hitch turbine %d to the van") % number


## Leer, wenn der Van sie jetzt ziehen kann, sonst der Grund (übersetzt).
func hitch_problem(van: Van) -> String:
	if line.state.mode != CordState.LOOSE:
		return tr("Unplug the cable first")
	if sync.towed_unit() != null:
		return tr("The van already has a trailer")
	if trailer.can_hitch(van):
		return ""
	var way := trailer.gap(van)
	if way < Trailer.REACH:
		return tr("Line the van up a little straighter") if absf(van.speed) < 0.8 else tr("Stop the van first")
	if way < LOOK_WAY:
		return tr("Back the van up to the hitch: %.1f m to go") % maxf(way - Trailer.REACH * 0.8, 0.1)
	return tr("Turbine %d. Back the van up to this hitch to tow it") % number


func _hitch(blob: Blob) -> void:
	if busy(blob) or blob.vehicle:
		return
	if not trailer.is_towed() and hitch_problem(sync.world.van) != "":
		Sfx.play("ui_deny", null, -6.0)
		return
	sync.request_tow(self, not trailer.is_towed())


# --- Schalttafel ---------------------------------------------------------------------------------------

func _panel_text(blob: Blob) -> String:
	var t := source()
	if t == null or blob.vehicle:
		return ""
	if t.socket < 0:
		return tr("Fuel %d%%. Not plugged in") % roundi(t.fuel * 100.0)
	if t.fuel <= 0.0:
		return tr("Tank empty. The nozzle hangs at the fuel station")
	if t.enabled:
		return tr("E: Shut down turbine %d. Fuel for %s") % [number, hours(t.hours_left())]
	return tr("E: Start turbine %d. Fuel %d%%") % [number, roundi(t.fuel * 100.0)]


static func hours(h: float) -> String:
	return Fmt.t("%d h") % maxi(1, roundi(h))


func _panel(_blob: Blob) -> void:
	var t := source()
	if t == null or t.socket < 0 or t.fuel <= 0.0:
		Sfx.play("ui_deny", null, -6.0)
		return
	Sfx.play("click", to_global(Vector3.ZERO) if model == null else model.to_global(Vector3(-1.0, 1.3, -1.1)), -2.0, 0.8)
	Game.command(AppCommands.turbine(TurbineFleet.OFF if t.enabled else TurbineFleet.ON, id))


# --- Kabel ---------------------------------------------------------------------------------------------

func _plug_text(blob: Blob) -> String:
	if blob.vehicle:
		return ""
	if busy(blob):
		return tr("Hands full")
	if line.state.mode == CordState.PLUGGED:
		return tr("E: Unplug turbine %d") % number
	if trailer.is_towed():
		return tr("Unhitch it first, then plug it in")
	if not TurbinePlan.in_reach(trailer.global_position):
		return tr("Tow it to the data center to plug it in")
	return tr("E: Take the cable of turbine %d") % number


func _plug(blob: Blob) -> void:
	if busy(blob) or blob.vehicle:
		return
	if line.state.mode != CordState.PLUGGED and (trailer.is_towed() or not TurbinePlan.in_reach(trailer.global_position)):
		Sfx.play("ui_deny", null, -6.0)
		return
	sync.request_grab(line)


# --- Tankstutzen ---------------------------------------------------------------------------------------

func _filler_text(blob: Blob) -> String:
	var t := source()
	if t == null or blob.vehicle:
		return ""
	var full := roundi(t.fuel * 100.0)
	if sync.fuelling() == self:
		return tr("E: Stop fueling. %d%%") % full
	if blob.plug == sync.station.line:
		if t.fuel > 0.99:
			return tr("The tank is full")
		return tr("E: Fill it up for %s") % Fmt.money((1.0 - t.fuel) * TurbineFleet.tank_price())
	return tr("Fuel %d%%. The nozzle hangs at the fuel station") % full


func _filler(blob: Blob) -> void:
	if sync.fuelling() == self:
		sync.request_stop_fuel()
	elif blob.plug == sync.station.line:
		sync.request_fuel(self)
	else:
		Sfx.play("ui_deny", null, -6.0)
