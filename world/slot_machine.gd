class_name SlotMachine
extends StaticBody3D
## Bedienung eines Automaten im Casino: E dreht, X wechselt den Einsatz (jeder Spieler hat seinen
## eigenen). Gewürfelt und gebucht wird auf dem Host (SlotFloor), alle sehen dieselben Walzen.

const BOX := Vector3(0.95, 1.8, 0.95)      ## Fläche, auf die man schauen muss
const REEL_PITCH := [0.9, 1.0, 1.14]
const BIG := 10                            ## ab so vielen Einsätzen ist es ein großer Gewinn

var index := 0
var visual                                 ## SlotMachineVisual
var bet_i := 0
var _payout := 0
var _bet := 0


func _init(machine: int, look: Node3D) -> void:
	index = machine
	visual = look
	name = "SlotMachine%d" % machine
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BOX
	col.shape = shape
	col.position.y = BOX.y * 0.5
	add_child(col)


func _ready() -> void:
	visual.reel_stopped.connect(_on_reel_stopped)
	visual.finished.connect(_on_finished)
	var sim: GameSim = Game.sim
	if sim and sim.slots.stops.has(index):
		visual.set_stops(sim.slots.stops[index])
	_show_bet()


func bet() -> int:
	return SlotLogic.BETS[bet_i]


func interaction_prompt(_blob: Node) -> String:
	if visual.is_spinning():
		return ""      # freie Sicht auf die Walzen
	return tr("E: Spin for %s · X: Change bet") % Fmt.money(bet())


## X: nächster Einsatz.
func inspect(_blob: Node) -> void:
	if visual.is_spinning():
		return
	bet_i = (bet_i + 1) % SlotLogic.BETS.size()
	Sfx.play("ui_toggle", global_position, -4.0, 0.9 + bet_i * 0.1)
	_show_bet()


func interact(blob: Node) -> void:
	if visual.is_spinning():
		return
	var r := Game.command(AppCommands.play_slots(index, bet()))
	if not r.get("ok", false):
		Sfx.play("ui_deny", global_position)
		var w: Node = blob.get_tree().get_first_node_in_group("world")
		if w and w.get("hud"):
			w.hud.toast(tr(String(r.get("reason", ""))), Palette.ZONE)


## Der Host hat gewürfelt: Walzen anwerfen (auf jedem Rechner).
func spin(e: Dictionary) -> void:
	_payout = int(e.payout)
	_bet = int(e.bet)
	visual.set_text(tr("Good luck!"))
	visual.spin(e.stops, _payout)
	Sfx.play("slot_lever", global_position, -2.0)


func _on_reel_stopped(i: int) -> void:
	Sfx.play("slot_stop", global_position, -2.0, REEL_PITCH[clampi(i, 0, 2)])


func _on_finished(_win: int) -> void:
	if _payout <= 0:
		visual.set_text(tr("So close!"), Palette.SHOP_SIGN)
		Sfx.play("slot_lose", global_position, -9.0)
	else:
		visual.set_text(Fmt.money_signed(float(_bet * _payout)), Palette.LED_GREEN)
		Sfx.play("slot_win", global_position, -2.0, 1.0 if _payout < BIG else 1.12)
		if _payout >= BIG:
			Sfx.play("slot_coins", global_position, 1.0)
	await get_tree().create_timer(2.2).timeout
	if not visual.is_spinning():
		_show_bet()


func _show_bet() -> void:
	visual.set_text(tr("Bet %s") % Fmt.money(bet()))
