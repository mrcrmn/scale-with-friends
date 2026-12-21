extends RefCounted
## Laufendes Spiel für Tests der Oberfläche.

const SimFixture := preload("res://tests/unit/sim/sim_fixture.gd")


## Server, GPU und eine gelieferte Bestellung, 100 Tage später; Meldungen sind im Telefon.
static func start_game() -> void:
	Game.start()
	var s := SimFixture.with_server(Game.sim)
	Game.command(AppCommands.order(&"fan_frostbyte", 1))
	for i in 40:
		s.step(60.0)
	Game.feed.push_events(s.take_events())
	Game._snap_dirty = true
