class_name CasinoPlay
extends Node3D
## Verbindet die Automaten des Casinos mit der Simulation: Bedienung davor, Drehungen vom Host
## an den richtigen Automaten, große Gewinne als Meldung für alle.

var machines: Array[SlotMachine] = []


## looks: SlotMachineVisual von links nach rechts; places: ihre Lage im Casino.
func setup(looks: Array, places: Array) -> void:
	name = "CasinoPlay"
	for i in mini(looks.size(), SlotFloor.MACHINES):
		var m := SlotMachine.new(i, looks[i])
		m.transform = places[i]
		add_child(m)
		machines.append(m)


func _ready() -> void:
	Game.sim_event.connect(_on_sim_event)


func _on_sim_event(e: Dictionary) -> void:
	match e.get("type", &""):
		&"slot_spin":
			var i := int(e.machine)
			if i < machines.size():
				machines[i].spin(e)
		&"slot_win":
			if int(e.payout) >= SlotMachine.BIG:
				var w: Node = get_tree().get_first_node_in_group("world")
				if w and w.get("hud"):
					var text := tr("JACKPOT! %s at The Lucky Token") if int(e.payout) >= 100 else tr("Big win! %s at The Lucky Token")
					w.hud.toast(text % Fmt.money_signed(float(e.amount)), Palette.TAPE)
