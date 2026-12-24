extends Node
## Autoload „Game“: hält die Firmen-Simulation und treibt sie mit festem Takt an.
## Der Host rechnet verbindlich und schickt jede Sekunde den Zustand an die Gäste.
## Gäste führen einen Spiegel: Er läuft zwischen zwei Zuständen weiter, damit Zahlen
## und Uhr flüssig bleiben, seine eigenen Ereignisse zählen aber nicht. Ereignisse
## (Meldungen, Sicherung, Lieferung) kommen nur vom Host. App-Befehle der Gäste gehen
## per RPC an den Host, der sie prüft und ausführt.

signal sim_event(event: Dictionary)
signal ticked
## Neue Push-Meldungen fürs Telefon (Array von PhoneFeed-Items)
signal notified(items: Array)
## Ein App-Befehl wurde ausgeführt: {"ok", "reason"} plus der Befehl
signal command_done(result: Dictionary)

## Wegpunkt für Zielführung (Etappe 5): {"label", "place"} oder leer
signal waypoint_changed(target: Dictionary)

## Echtzeit-Sekunden pro Simulationstakt
const TICK := 0.25
## Wie oft der Host den Zustand an die Gäste schickt (Echtzeit-Sekunden)
const STATE_RATE := 1.0
## Buchungen bekommen Gäste nur, wenn sich die letzten geändert haben (sie machen den Großteil aus)
const LEDGER_TAIL := 8

var sim: GameSim = null
var running := false
## Zeitraffer (1 = normal: ein Spieltag dauert 20 Minuten)
var speed := 1.0

## Push-Meldungen und Chats fürs Telefon und die Messages-App
var feed := PhoneFeed.new()

var waypoint := {}

## Gast: sim ist nur ein Spiegel des Hosts
var mirror := false
## Spielstand, in den der Host automatisch speichert (leer: beim ersten Speichern neu benennen)
var save_name := ""
## Spielstand, den der nächste Weltstart lädt (Menü „Continue“ oder --load)
var load_name := ""

var _acc := 0.0
var _snap := {}
var _snap_dirty := true
var _state_t := 0.0
var _ledger_sig := -1


func _ready() -> void:
	Net.player_registered.connect(_on_player_registered)
	load_name = Args.load_name
	save_name = Args.save_name


## Holt den angeforderten Spielstand (einmalig). Leer, wenn keiner geladen werden soll
## oder die Datei fehlt bzw. kaputt ist.
func take_load() -> Dictionary:
	if load_name == "":
		return {}
	var n := load_name
	load_name = ""
	var d := SaveGame.read(n)
	if d.is_empty():
		push_warning("Spielstand nicht lesbar: " + n)
		return {}
	if save_name == "":
		save_name = n
	return d


## Startet eine neue Firma mit der gegebenen Konfiguration (siehe GameSim).
## Ohne Konfiguration startet die Garage aus data/sites/garage.tres.
func start(config: Dictionary = {}) -> void:
	if config.is_empty():
		config = SimConfig.from_site(SimConfig.load_site(), randi())
		if Args.start_hour >= 0.0:
			config.start_hour = fposmod(Args.start_hour, DayClock.HOURS)
	sim = GameSim.new(config)
	feed = PhoneFeed.new()
	running = true
	mirror = false
	_acc = 0.0
	_state_t = 0.0
	_ledger_sig = -1
	_snap_dirty = true


## Gast: leerer Spiegel mit den Daten der Garage; der erste Zustand des Hosts füllt ihn.
func start_mirror() -> void:
	start(SimConfig.from_site(SimConfig.load_site(), 0))
	mirror = true


## Lädt Simulation, Feed und Tempo aus einem Spielstand (siehe SaveGame).
func load_save(d: Dictionary) -> void:
	start()
	sim.load_dict(d.get("sim", {}))
	sim.clear_carts()
	sim.weather.release(sim.clock.total_hours())
	feed.load_dict(d.get("feed", {}))
	speed = float(d.get("speed", 1.0))


## Teil des Spielstands, den Game verwaltet.
func save_dict() -> Dictionary:
	if sim == null:
		return {}
	return {"sim": sim.to_dict(), "feed": feed.to_dict(), "speed": speed}


func stop() -> void:
	running = false
	mirror = false
	sim = null


func _process(delta: float) -> void:
	if not running or sim == null:
		return
	if not sim.slots.running.is_empty():
		# Gäste zählen mit, damit der Automat ohne Wartezeit wieder frei ist; Meldungen kommen vom Host
		sim.step_slots(delta)
		_snap_dirty = true
		var slot_events := sim.take_events()
		if not mirror:
			_publish(slot_events)
	_acc += delta * speed
	while _acc >= TICK:
		_acc -= TICK
		sim.step(TICK * sim.clock.rate())
		_snap_dirty = true
		var events := sim.take_events()
		if not mirror:
			_publish(events)
		ticked.emit()
	if not mirror and _has_guests():
		_state_t += delta
		if _state_t >= STATE_RATE:
			_state_t = 0.0
			send_state()


## Host: Zeitsprung (Schlafen). Rechnet so viele Takte sofort, genau so, wie sie sonst nach und nach
## kämen, und hält direkt nach dem Takt an, bei dem stop(Ereignisse) wahr ist. Gibt die Zahl der Takte zurück.
func skip(ticks: int, stop := Callable()) -> int:
	var done := 0
	while done < ticks and sim != null and not mirror:
		sim.step(TICK * sim.clock.rate())
		done += 1
		_snap_dirty = true
		var events := sim.take_events()
		_publish(events)
		if not events.is_empty() and stop.is_valid() and stop.call(events):
			break
	if done > 0:
		ticked.emit()
	return done


## Host: Ereignisse lokal melden und an alle Gäste schicken.
func _publish(events: Array) -> void:
	if events.is_empty():
		return
	_emit_events(events)
	if _has_guests():
		_events.rpc(events)


func _emit_events(events: Array) -> void:
	for e: Dictionary in events:
		sim_event.emit(e)
	var items := feed.push_events(events)
	if not items.is_empty():
		notified.emit(items)


func _has_guests() -> bool:
	return Net.is_online() and multiplayer.is_server() and not multiplayer.get_peers().is_empty()


## Host: schickt den Zustand an alle (peer 0) oder einen Gast. Buchungen nur bei Änderung.
func send_state(peer := 0, full := false) -> void:
	if sim == null or mirror:
		return
	var d := sim.to_dict()
	var entries: Array = sim.ledger.entries
	var sig := hash([entries.size(), entries.slice(-LEDGER_TAIL)])
	if sig == _ledger_sig and not full:
		(d.ledger as Dictionary).erase("entries")
	elif peer == 0:
		_ledger_sig = sig
	if peer == 0:
		_state.rpc(d, speed)
	else:
		_state.rpc_id(peer, d, speed)


func _on_player_registered(id: int) -> void:
	if sim == null or mirror or not multiplayer.is_server() or id == multiplayer.get_unique_id():
		return
	_feed.rpc_id(id, feed.to_dict())
	send_state(id, true)


@rpc("authority", "call_remote", "reliable")
func _state(d: Dictionary, spd: float) -> void:
	if not mirror:
		if multiplayer.is_server():
			return
		start_mirror()
	var ledger: Dictionary = d.get("ledger", {})
	if not ledger.has("entries"):
		ledger.entries = sim.ledger.entries
	sim.load_dict(d)
	sim.take_events()
	speed = spd
	_snap_dirty = true
	ticked.emit()


@rpc("authority", "call_remote", "reliable")
func _events(events: Array) -> void:
	if mirror:
		_emit_events(events)


@rpc("authority", "call_remote", "reliable")
func _feed(d: Dictionary) -> void:
	if not mirror:
		if multiplayer.is_server():
			return
		start_mirror()
	feed.load_dict(d)
	notified.emit([])


## Host: Befehl eines Gastes prüfen und ausführen; der neue Zustand geht sofort raus.
@rpc("any_peer", "call_remote", "reliable")
func _req_command(raw: Variant) -> void:
	if not multiplayer.is_server() or mirror or sim == null:
		return
	var c := AppCommands.sanitize(raw)
	if c.is_empty():
		return
	command(c)
	send_state()


## Anzeige-Daten für Laptop und Telefon (höchstens einmal pro Takt neu gebaut).
func snapshot() -> Dictionary:
	if sim == null:
		return {}
	if _snap_dirty:
		_snap = AppSnapshot.build(sim)
		_snap_dirty = false
	return _snap


## Führt einen App-Befehl aus (siehe AppCommands). Gäste wenden ihn sofort auf ihren
## Spiegel an (damit die App gleich reagiert) und schicken ihn an den Host, dessen
## Zustand kurz darauf die Wahrheit liefert.
func command(c: Dictionary) -> Dictionary:
	if sim == null:
		return {"ok": false, "reason": "Not running"}
	var r := AppCommands.apply(sim, c)
	_snap_dirty = true
	var events := sim.take_events()
	if mirror:
		if r.get("ok", false):
			_req_command.rpc_id(1, c)
	else:
		_publish(events)
	var done := r.duplicate()
	done.command = c
	command_done.emit(done)
	return r


## Setzt (oder löscht mit leerem label) den Wegpunkt, etwa zum Abholladen.
func set_waypoint(label: String, place: StringName = &"") -> void:
	waypoint = {} if label == "" else {"label": label, "place": place}
	waypoint_changed.emit(waypoint)
