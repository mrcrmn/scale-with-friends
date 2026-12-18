extends RefCounted
## Spielt die Garagen-Phase wie eine vernünftige, aber nicht perfekte Gruppe.
## Jede Aktion kommt mit einer realistischen Verzögerung (Spielstunden; 1 h ≈ 50 s echt).

## Reaktionszeiten in Spielstunden
const LAPTOP_H := 0.6       # Laptop finden, Shop öffnen, bestellen
const PICKUP_H := 3.0       # zum Händler fahren, Server holen, zurück
const DOOR_H := 0.4         # Paket an der Tür annehmen
const INSTALL_SERVER_H := 1.2
const INSTALL_GPU_H := 0.8
const PLUG_H := 0.3
const REACT_H := 0.4        # Sicherung zurücksetzen, Tor öffnen …
const DECIDE_H := 1.0       # Release, Preise, Einstellung, Angebot lesen
const STEP_H := 0.05

var sim: GameSim
var log: Array[String] = []
var quality := 70.0
var _queue: Array = []       # [{at, what, fn}]
var _next_uid := 100
var _server_uid := -1
var _gpus_waiting := 0
var _gpu_target := 1
var _fan_ordered := false
var _released := false
var seed_at := INF
var release_at := INF
var hired_at := INF
var trips := 0
## Kühlung bei Hitze: &"fan" (Ventilator, Tor auf) oder &"ac" (Klima, naiv neben den Server gesteckt)
var cooling := &"fan"
var ac_at := INF
## Wird nach jedem Simulationsschritt aufgerufen (für Auswertungen), optional
var watch := Callable()


func _init(config: Dictionary, skill := 70.0, cooling_choice := &"fan") -> void:
	sim = GameSim.new(config)
	quality = skill
	cooling = cooling_choice


func later(dt: float, what: String, fn: Callable) -> void:
	_queue.append({"at": sim.time_h + dt, "what": what, "fn": fn})


func note(text: String) -> void:
	var st := sim.stats()
	log.append("%5.1f h (%4.1f min) | %-34s | %7.0f € | %3.0f °C | %5.1f CE | Q %2.0f | %4.0f Nutzer | %3.0f Dev | Svc %3.0f %% | %5.0f € MRR | %5.0f € Kosten" % [
		sim.time_h, sim.time_h * 50.0 / 60.0, text, st.cash, st.temp, st.ce, st.quality, st.users, st.devs,
		st.service * 100.0, st.mrr, st.opex_day])


func run(max_h := 120.0) -> void:
	later(LAPTOP_H, "GPU + Server bestellen", func() -> void:
		_order(&"gpu_verdia")
		_order(&"server_racklord_2u"))
	var next_status := 4.0
	while sim.time_h < max_h and seed_at == INF:
		sim.step(STEP_H)
		if watch.is_valid():
			watch.call()
		if sim.time_h >= next_status:
			next_status += 4.0
			var open := sim.seed_criteria().filter(func(c: Dictionary) -> bool: return not c.done)
			note("· offen: " + ", ".join(open.map(func(c: Dictionary) -> String: return str(c.id))))
		for e in sim.take_events():
			_on_event(e)
		_think()
		var due := _queue.filter(func(q: Dictionary) -> bool: return q.at <= sim.time_h)
		for q: Dictionary in due:
			_queue.erase(q)
			note(q.what)
			q.fn.call()


func _order(id: StringName) -> void:
	var r := sim.order(id)
	if not r.ok:
		note("Bestellung fehlgeschlagen: %s" % r.reason)


func _on_event(e: Dictionary) -> void:
	match e.type:
		&"order_arrived":
			var o: Dictionary = e.order
			var wait := PICKUP_H if o.get("kind", &"paket") == &"abholung" else DOOR_H
			later(wait, "%s ausgepackt" % o.name, _unpack.bind(o))
		&"breaker_tripped":
			trips += 1
			note("Sicherung %d geflogen" % e.circuit)
			later(REACT_H, "Umstecken und Sicherung rein", _fix_breaker.bind(int(e.circuit)))
		&"checkpoint":
			note("Checkpoint %d %%" % e.percent)
		&"candidate_available":
			later(DECIDE_H, "%s einstellen" % e.candidate.name, func() -> void:
				if sim.hire(StringName(e.candidate.id)).ok:
					hired_at = sim.time_h)
		&"seed_offer":
			note("Angebot von %s" % e.offer.investor)
			later(DECIDE_H, "Seed annehmen", func() -> void:
				if sim.accept_offer().ok:
					seed_at = sim.time_h)
		&"overheat", &"order_delayed", &"gpu_failed", &"overdrawn":
			note(str(e.type))


func _unpack(o: Dictionary) -> void:
	sim.collect_order(int(o.id))
	if o.get("wrong", false) or o.get("damaged", false):
		later(LAPTOP_H, "Reklamation", func() -> void: sim.return_order(int(o.id)))
		return
	var kind: StringName = sim.hardware.get(StringName(o.item_id), {}).get("kind", &"")
	if kind == &"fan":
		later(PLUG_H, "Ventilator aufgestellt", func() -> void:
			sim.add_device(_uid(), &"fan", 1))
	elif kind == &"ac":
		later(INSTALL_SERVER_H, "Klima montiert", func() -> void:
			ac_at = sim.time_h
			# die nächste Steckdose ist die vom Server
			var circuit := int(sim.pool.servers[_server_uid].circuit) if _server_uid >= 0 else 0
			sim.add_device(_uid(), &"ac", circuit)
			sim.set_door(false))
	elif kind == &"server":
		later(INSTALL_SERVER_H, "Server eingebaut", func() -> void:
			_server_uid = _uid()
			sim.add_server(_server_uid, StringName(o.item_id))
			later(PLUG_H, "Server eingesteckt", func() -> void: sim.plug(_server_uid, 0))
			for i in _gpus_waiting:
				later(INSTALL_GPU_H * (i + 1), "GPU eingesetzt", _install_gpu)
			_gpus_waiting = 0)
	elif kind == &"gpu":
		for i in int(o.get("qty", 1)):
			if _server_uid < 0:
				_gpus_waiting += 1
			else:
				later(INSTALL_GPU_H * (i + 1), "GPU eingesetzt", _install_gpu)


func _install_gpu() -> void:
	var q := clampf(quality + randf_range(-15.0, 15.0), 0.0, 100.0)
	sim.add_gpu(_uid(), _server_uid, &"gpu_verdia", q)
	if sim.training == null:
		later(REACT_H, "Training gestartet", func() -> void: sim.start_training(&"v0_mini"))


func _fix_breaker(c: int) -> void:
	if c >= 0 and _server_uid >= 0 and sim.pool.servers.has(_server_uid):
		# Gruppe verteilt die Last: Server auf einen anderen Kreis
		sim.plug(_server_uid, (c + 1) % sim.grid.circuits.size())
	sim.reset_breaker(c)


## Regelmäßige Entscheidungen, wie sie Spieler beim Blick auf Laptop und HUD treffen
func _think() -> void:
	var st := sim.stats()
	# Spieler reagieren, sobald das HUD Drosselung meldet
	var hot := sim.cooling.is_throttling()
	if hot and not st.door_open and not _queued("Tor auf"):
		later(REACT_H, "Tor auf", func() -> void: sim.set_door(true))
	if hot and not _fan_ordered:
		_fan_ordered = true
		if cooling == &"ac":
			later(LAPTOP_H, "Klima bestellen", func() -> void: _order(&"ac_split"))
		else:
			later(LAPTOP_H, "Ventilator bestellen", func() -> void: _order(&"fan_frostbyte"))
	if not _released and sim.training != null and sim.training.can_release() and not _queued("Modell veröffentlichen"):
		later(DECIDE_H, "Modell veröffentlichen", func() -> void:
			if not sim.training.evaluated:
				sim.evaluate_model()
			elif sim.release_model().ok:
				_released = true
				release_at = sim.time_h)
	# weitere GPU, wenn der Service leidet und das Geld reicht (Puffer für Gehalt und Strom)
	if _released and _gpu_target < 4 and st.service < 0.95 and st.available > 2800.0 + 1500.0 \
			and _server_uid >= 0 and not _queued("GPU nachbestellen"):
		_gpu_target += 1
		later(LAPTOP_H, "GPU nachbestellen", func() -> void: _order(&"gpu_verdia"))
	# besseren Checkpoint nachschieben
	if _released and sim.training != null and sim.training.best_quality() + sim.staff.quality_bonus() > sim.market.quality + 1.0 \
			and not _queued("Update veröffentlichen"):
		later(DECIDE_H, "Update veröffentlichen", func() -> void:
			if not sim.training.evaluated:
				sim.evaluate_model()
			else:
				sim.release_model())


func _queued(what: String) -> bool:
	return _queue.any(func(q: Dictionary) -> bool: return q.what == what)


func _uid() -> int:
	_next_uid += 1
	return _next_uid
