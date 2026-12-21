class_name AutoTest
extends Node
## --autotest: Der Meilenstein-Ablauf mit zwei Instanzen, ohne Eingaben.
## Gast: öffnet die Serverkiste hinten im Van, zieht den Server heraus, trägt ihn in die Garage.
## Host: holt sich vorher eine GPU, hebt den abgestellten Server auf, baut ihn ein, setzt die GPU ein.
## Beide laufen mit echter Bewegung (Bot-Laufwunsch), Tragen und Netzabgleich.
## Danach plumpst der Gast als Ragdoll um und steht wieder auf (Host sieht das über das Netz).
## Danach Wirtschaft im Zeitraffer: Der Host steckt weitere GPUs ins Rack, trainiert, veröffentlicht,
## stellt ein und setzt Sicherungen zurück. Das Seed-Angebot nimmt der Gast über sein Telefon an
## (Befehl per RPC an den Host); beide prüfen, dass Kasse und Ereignisse übereinstimmen.
## Ende: Gast sieht die Seed-Runde abgeschlossen → Exit 0; Host beendet, sobald der Gast gegangen ist.

const TIMEOUT := 120.0
## Zeitraffer für die Wirtschaftsphase (1 Spielstunde ≈ 0,55 s)
const ECON_SPEED := 90.0
## So viele GPUs stecken am Ende im Server (falls die Plätze reichen)
const ECON_GPUS := 4
const GARAGE_WAYPOINTS: Array[Vector3] = [Vector3(0.0, 0, 5.4), Vector3(0.0, 0, 2.6), Vector3(1.6, 0, -1.4)]

var world: Node
var blob: Blob
var _t := 0.0
var _step := 0
var _wait := 0.0
var _path: Array[Vector3] = []
var _server: Prop
var _gpu_uid := 0
var _crate_pos := Vector3.ZERO
var _done := false
var _status_t := 0.0
var _rack_text := ""
var _saw_rag := false
var _back_t := 0.0
var _econ_log_h := 0.0
var _breaker := false
var _hire := &""
var _seed_seen := false
var _retry_t := 0.0
var _spin_seen := false
var _seed_text := ""
var _lead_sent := false
var _lead_t := 0.0
var _contract_seen := false
var _seed_t := 0.0


func _init(w: Node) -> void:
	world = w
	name = "AutoTest"


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if _t > TIMEOUT:
		_finish(false, "Zeitüberschreitung in Schritt %d" % _step)
		return
	blob = world.local_blob
	if blob == null:
		return
	blob.bot = true
	_walk()
	_status_t += delta
	if _status_t > 2.0:
		_status_t = 0.0
		var tgt := _v(_server.global_position) if _server and is_instance_valid(_server) else "-"
		print("AUTOTEST . Schritt %d, Blob %s, Weg %d, Ziel %s, trägt %s" % [_step, _v(blob.global_position), _path.size(), tgt, blob.carried != null])
	if Net.is_host() and not _saw_rag:
		for b: Blob in world.blobs.values():
			if not b.local and b.is_ragdoll():
				_saw_rag = true
				log_line("Host sieht den Gast als Ragdoll bei %s" % _v(b.ragdoll_body.torso.global_position))
	if _wait > 0.0:
		_wait -= delta
		return
	if Net.is_host():
		_host_step()
	else:
		_guest_step()


# ---------------------------------------------------------------------------
# Gast: Kiste öffnen, Server tragen, abstellen
# ---------------------------------------------------------------------------

func _guest_step() -> void:
	match _step:
		0:
			if not world.sync.has_snapshot:
				return
			var crate := _find(&"kiste_server", world.van.cargo_transform(world.CARGO_CRATE).origin, 1.0)
			if crate == null:
				_finish(false, "keine Serverkiste im Van")
				return
			_crate_pos = crate.global_position
			# hinter das offene Heck
			var rear: Vector3 = world.van.global_transform * Vector3(0, 0, VanBody.LENGTH * 0.5 + 0.75)
			_go([Vector3(0.6, 0, 3.4), Vector3(0.0, 0, 5.2), Vector3(rear.x, 0, rear.z)])
			_step = 1
		1:
			if not _path.is_empty():
				return
			var crate := _find(&"kiste_server", _crate_pos, 1.5)
			if crate:
				world.open_crate(crate)   # Gast fragt den Host
			_step = 2
		2:
			_server = _find(&"server_racklord_2u", _crate_pos, 3.0)
			if _server == null:
				return
			log_line("Gast: Kiste offen, Server liegt bereit")
			_step = 3
			_wait = 0.8   # Server landen lassen
		3:
			# Der größere Blob stößt vorher an die Stoßstange, also aus etwas mehr Abstand greifen
			if _approach(_server, 1.5):
				blob.pick_up(_server)
				_step = 4
		4:
			if blob.carried == null:
				_step = 3   # abgerissen, nochmal
				return
			if world.sync.owns(_server):
				log_line("Gast trägt den Server (%.0f kg, simuliert ihn selbst)" % _server.data.weight_kg)
				_back_t = 1.6
				_step = 40
		40:
			# rückwärts aus dem Laderaum ziehen, ohne sich zu drehen
			if blob.carried == null:
				_step = 3
				return
			_back_t -= get_physics_process_delta_time()
			blob.bot_wish = Basis(Vector3.UP, blob.look_yaw) * Vector3.BACK * 0.7
			if _back_t <= 0.0:
				log_line("Gast: Server aus dem Van gezogen, liegt bei %s" % _v(_server.global_position))
				blob.bot_wish = Vector3.ZERO
				_go(GARAGE_WAYPOINTS)
				_step = 5
		5:
			if blob.carried == null:
				log_line("Gast: Server verloren, hebe neu auf")
				_path.clear()
				_step = 3
				return
			if _path.is_empty():
				blob.let_go()
				log_line("Gast: Server vor dem Rack abgestellt bei %s" % _v(_server.global_position))
				_go([Vector3(-1.4, 0, 0.6)])   # Platz machen
				_step = 6
		6:
			var model: RackModel = world.garage.rack.model
			for uid: int in model.devices:
				if (model.devices[uid].gpus as Array).size() > 0:
					_rack_text = "Gast sieht im Rack: Server HE %d, Qualität %d %%, %d GPU" % [model.devices[uid].unit, roundi(model.devices[uid].quality * 100.0), model.devices[uid].gpus.size()]
					log_line(_rack_text)
					blob.flop()
					log_line("Gast plumpst um (Ragdoll)")
					_step = 7
					return
		7:
			if not blob.is_ragdoll():
				log_line("Gast steht wieder bei %s, wartet auf das Seed-Angebot" % _v(blob.global_position))
				Game.sim_event.connect(_on_guest_event)
				_step = 8
		8:
			# Der Spiegel zeigt das Angebot, der Gast nimmt es an (Befehl geht an den Host)
			if not Game.mirror or Game.sim == null or Game.sim.funding.offer.is_empty():
				return
			var offer: Dictionary = Game.sim.funding.offer
			log_line("Gast sieht Angebot von %s: %s für %.1f %%, Tag %d, Kasse (Spiegel) %s" % [
				offer.investor, Fmt.money(offer.amount), float(offer.equity) * 100.0, Game.sim.clock.day, Fmt.money(Game.sim.ledger.cash)])
			if not Game.command(AppCommands.accept_offer()).get("ok", false):
				_finish(false, "Gast konnte das Angebot nicht annehmen")
				return
			_step = 9
		9:
			# Erst die Meldung vom Host zählt (eigene Ereignisse verwirft der Spiegel)
			if not _seed_seen:
				# Der Spiegel rechnet voraus: Kannte der Host das Angebot noch nicht, fragt der Gast nochmal
				_retry_t += get_physics_process_delta_time()
				if _retry_t > 3.0 and not Game.sim.funding.offer.is_empty():
					_retry_t = 0.0
					log_line("Gast nimmt das Angebot nochmal an")
					Game.command(AppCommands.accept_offer())
				return
			_seed_t += get_physics_process_delta_time()
			if _seed_t < 1.5 or not Game.sim.sites.is_rented(&"hall"):   # nächsten Zustand vom Host abwarten
				return
			var st := Game.sim.stats()
			if not st.seed_done or float(st.cash) < Funding.SEED_AMOUNT * 0.5:
				_finish(false, "Spiegel nach der Seed-Runde falsch: seed_done %s, Kasse %s" % [st.seed_done, Fmt.money(st.cash)])
				return
			log_line("Gast: Seed-Runde im Spiegel, Tag %d, Kasse %s, %d Nutzer, %s MRR" % [st.day, Fmt.money(st.cash), int(st.users), Fmt.money(st.mrr)])
			var hall_open: bool = world.hall != null and not world.hall.door.locked()
			if int(st.site_tier) < 2 or not hall_open:
				_finish(false, "Spiegel nach der Hallenmiete falsch: Stufe %s, Tor offen %s" % [st.site_tier, hall_open])
				return
			_seed_text = "Seed-Runde über Gast-Befehl abgeschlossen (Kasse %s), Halle gemietet" % Fmt.money(st.cash)
			log_line("Gast dreht am Spielautomaten: %s" % ("gesendet" if Game.command(AppCommands.play_slots(1, 50)).get("ok", false) else "abgelehnt"))
			log_line("Gast wartet auf die erste Firmenanfrage")
			_step = 10
		10:
			# M4 Etappe 1: Der Gast unterschreibt die erste Firmenanfrage, der Host führt den Befehl aus
			var sim: GameSim = Game.sim
			if _contract_seen and _spin_seen and sim.clients.paying() > 0:
				var c: Dictionary = sim.clients.contracts[0]
				_finish(true, _rack_text + ", Ragdoll ok, " + _seed_text + ", Vertrag mit %s (%d CE, %s) im Spiegel" % [
					c.company, int(c.ce), Fmt.money(float(c.price))])
				return
			_lead_t += get_physics_process_delta_time()
			if _lead_sent and _lead_t > 3.0:
				_lead_sent = false   # Host kannte die Anfrage noch nicht: nochmal
			if sim.clients.leads.is_empty() or _lead_sent:
				return
			var l: Dictionary = sim.clients.leads[0]
			var r := Game.command(AppCommands.accept_lead(int(l.id)))
			log_line("Gast unterschreibt bei %s (%d CE, Qualität %d+): %s" % [l.company, int(l.ce), int(l.min_q),
				"gesendet" if r.get("ok", false) else r.get("reason", "?")])
			_lead_sent = true
			_lead_t = 0.0


# ---------------------------------------------------------------------------
# Host: GPU holen, auf den Server warten, einbauen
# ---------------------------------------------------------------------------

func _host_step() -> void:
	match _step:
		0:
			if Net.players.size() < 2:
				return
			var karton := _find(&"karton_gpu", Vector3(0.6, 0, 6.2), 3.0)
			if karton == null:
				_finish(false, "kein GPU-Karton in der Einfahrt")
				return
			_crate_pos = karton.global_position
			_go([Vector3(-0.6, 0, 3.4), Vector3(-0.4, 0, 5.4), _crate_pos + Vector3(-0.9, 0, -0.6)])
			_step = 1
		1:
			if not _path.is_empty():
				return
			var karton := _find(&"karton_gpu", _crate_pos, 1.5)
			if karton:
				world.open_crate(karton)
			_step = 2
			_wait = 0.6
		2:
			var gpu := _find(&"gpu_verdia", _crate_pos, 3.0)
			if gpu == null:
				return
			if _approach(gpu, 1.6):
				var it := gpu.item
				if blob.inventory.add(it):
					world.take_prop(gpu)
					_gpu_uid = it.uid
					log_line("Host hat die GPU eingesteckt")
					_go([Vector3(-0.4, 0, 5.0), Vector3(-0.6, 0, 2.4), Vector3(-2.2, 0, -1.0)])
					_step = 30
		30:
			# Werkzeug von der Werkbank: Akkuschrauber für die Schrauben, Armband für die GPU
			if not _path.is_empty():
				return
			for id: StringName in [&"akkuschrauber", &"antistatik_armband"]:
				var t := _find(id, Vector3(-3.08, 1.0, -1.2), 1.5)
				if t and blob.inventory.add(t.item):
					world.take_prop(t)
			log_line("Host hat Werkzeug: Akkuschrauber %s, Armband %s" % [blob.inventory.has_tool(&"screwdriver"), blob.inventory.has_tool(&"esd_strap")])
			_go([Vector3(-1.8, 0, -0.6)])
			_step = 3
		3:
			# Warten, bis der Gast den Server abgestellt hat und er ruht
			var s := _find(&"server_racklord_2u", Vector3(1.6, 0, -1.4), 2.5)
			if s == null or s.is_carried() or not world.sync.owns(s) or s.linear_velocity.length() > 0.3:
				return
			_server = s
			log_line("Host: Server liegt in der Garage, gehe hin")
			_step = 4
		4:
			if not is_instance_valid(_server):
				_step = 3
				return
			if _approach(_server, 1.25):
				blob.pick_up(_server)
				_step = 5
				_wait = 0.4
		5:
			if blob.carried == null:
				_step = 4
				return
			_turn_to(0.0)   # zum Rack schauen
			if absf(angle_difference(blob.look_yaw, 0.0)) > 0.05:
				return
			var rack: Rack = world.garage.rack
			var unit := rack.target_unit(2)
			world.rack_work.request_install(blob, &"server", unit)
			log_line("Host: Minigame „Server einschieben“ gestartet (Bot spielt)")
			_step = 6
		6:
			var model: RackModel = world.garage.rack.model
			if model.devices.is_empty():
				return
			var server_uid: int = model.devices.keys()[0]
			log_line("Host: Server in HE %d eingebaut, Qualität %d %%" % [model.devices[server_uid].unit, roundi(model.devices[server_uid].quality * 100.0)])
			var it := blob.inventory.find_uid(_gpu_uid)
			if it == null:
				_finish(false, "GPU nicht mehr im Inventar")
				return
			blob.inventory.select(blob.inventory.hotbar.find(it))
			world.rack_work.request_install(blob, &"gpu", server_uid)
			log_line("Host: Minigame „GPU einsetzen“ gestartet")
			_step = 7
		7:
			var model: RackModel = world.garage.rack.model
			for uid: int in model.devices:
				if (model.devices[uid].gpus as Array).size() > 0:
					var g: Dictionary = model.devices[uid].gpus[0]
					log_line("Host: GPU sitzt (Qualität %d %%%s)" % [roundi(g.quality * 100.0), ", beschädigt" if g.damaged else ""])
					_start_economy(uid)
					_step = 8
		8:
			_economy()
			if Game.sim.funding.seed_done:
				var st := Game.sim.stats()
				log_line("Host: Seed-Runde abgeschlossen an Tag %d, Kasse %s, %d Nutzer, %s MRR, Team %d, warte auf den Gast" % [
					st.day, Fmt.money(st.cash), int(st.users), Fmt.money(st.mrr), st.team])
				Game.speed = 1.0
				if not _rent_hall():
					return
				_step = 9
		9:
			# Zeitraffer, bis der Gast die erste Firmenanfrage unterschrieben hat
			var sim: GameSim = Game.sim
			Game.speed = 1.0 if sim.clients.paying() > 0 else ECON_SPEED
			if Net.players.size() == 1:
				var ok := sim.clients.paying() > 0
				_finish(ok, "Host: Ablauf bis zum ersten Firmenvertrag komplett (%d Vertrag, %s), Gast ist gegangen" % [
					sim.clients.paying(), Fmt.money(sim.clients.mrr())] if ok else "Host: Gast ging ohne Firmenvertrag")


# ---------------------------------------------------------------------------
# Host: Wirtschaft im Zeitraffer bis zur Seed-Runde
# ---------------------------------------------------------------------------

func _start_economy(server_uid: int) -> void:
	var model: RackModel = world.garage.rack.model
	var n := 0
	while model.devices[server_uid].gpus.size() < ECON_GPUS and model.free_gpu_slots(server_uid) > 0:
		model.install_gpu(server_uid, world.new_uid(), 0.8)
		n += 1
	Game.sim_event.connect(_on_host_event)
	if Game.sim.training == null:
		Game.command(AppCommands.start_training(&"v0_mini"))
	Game.speed = ECON_SPEED
	_econ_log_h = Game.sim.time_h
	log_line("Host: %d weitere GPUs eingesteckt (%d im Pool), Training läuft, Zeitraffer x%d" % [
		n, Game.sim.pool.working_gpus(), int(ECON_SPEED)])


func _economy() -> void:
	var sim: GameSim = Game.sim
	if _breaker:
		_breaker = false
		world.reset_breakers()
	if _hire != &"":
		var r := Game.command(AppCommands.hire(_hire))
		log_line("Host stellt %s ein: %s" % [_hire, "ok" if r.ok else r.get("reason", "?")])
		_hire = &""
	if sim.training != null and sim.training.can_release() \
			and (not sim.market.released or sim.training.best_quality() > sim.market.quality + 2.0):
		if not sim.training.evaluated:
			if not sim.training.is_evaluating() and Game.command(AppCommands.evaluate_model()).ok:
				log_line("Host evaluiert den Checkpoint, Tag %d" % sim.clock.day)
		else:
			var r := Game.command(AppCommands.release_model())
			if r.ok:
				log_line("Host veröffentlicht das Modell (Qualität %.0f), Tag %d" % [sim.market.quality, sim.clock.day])
	if sim.time_h - _econ_log_h >= 6.0:
		_econ_log_h = sim.time_h
		var st := sim.stats()
		var open := sim.seed_criteria().filter(func(c: Dictionary) -> bool: return not c.done).map(func(c: Dictionary) -> String: return str(c.id))
		log_line("Host: Tag %d %02d h, Kasse %s, %d Nutzer, %s MRR, %.0f °C, offen: %s" % [
			st.day, int(st.hour), Fmt.money(st.cash), int(st.users), Fmt.money(st.mrr), st.temp, ", ".join(open)])


## Etappe 4: mit dem Seed-Geld die Gewerbehalle mieten, danach muss v2 nicht mehr am Standort hängen.
func _rent_hall() -> bool:
	var sim: GameSim = Game.sim
	var r := Game.command(AppCommands.rent_site(&"hall"))
	if not r.get("ok", false):
		_finish(false, "Halle nicht mietbar: %s" % r.get("reason", "?"))
		return false
	var v2 := sim.version_spec(&"v2_pro")
	var door: GarageDoor = world.hall.door if world.hall else null
	if sim.site_tier < 2 or v2.get("lock", &"") == &"site" or door == null or door.locked():
		_finish(false, "Nach der Miete: Stufe %d, v2-Sperre %s, Tor zu %s" % [
			sim.site_tier, v2.get("lock", &""), door == null or door.locked()])
		return false
	log_line("Host mietet die Gewerbehalle: Stufe %d, Kasse %s, v2 %s" % [
		sim.site_tier, Fmt.money(sim.ledger.cash), "frei" if v2.available else "wartet auf %s" % v2.lock])
	return true


func _on_host_event(e: Dictionary) -> void:
	match e.get("type", &""):
		&"breaker_tripped":
			_breaker = true
		&"candidate_available":
			if Game.sim.staff.size() == 0:
				_hire = StringName(e.candidate.id)
		&"seed_offer":
			log_line("Host: Angebot von %s ist da, der Gast soll annehmen" % e.offer.investor)


func _on_guest_event(e: Dictionary) -> void:
	if e.get("type", &"") == &"contract_signed":
		_contract_seen = true
		log_line("Gast bekommt vom Host: Vertrag mit %s" % e.company)
	if e.get("type", &"") == &"slot_spin":
		_spin_seen = true
		log_line("Gast bekommt vom Host: Walzen %s, %d-facher Einsatz" % [e.stops, int(e.payout)])
	if e.get("type", &"") == &"seed_closed":
		_seed_seen = true
		log_line("Gast bekommt vom Host: Seed-Runde über %s abgeschlossen" % Fmt.money(e.amount))


# ---------------------------------------------------------------------------
# Hilfen
# ---------------------------------------------------------------------------

func _find(id: StringName, near: Vector3, radius: float) -> Prop:
	var best: Prop
	var best_d := radius
	for p: Prop in world.all_props():
		if p.data.id != id:
			continue
		var d := Vector2(p.global_position.x - near.x, p.global_position.z - near.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best


func _go(points: Array[Vector3]) -> void:
	_path = points.duplicate()


## Wegpunkte ablaufen, Blick in Laufrichtung.
func _walk() -> void:
	if _path.is_empty():
		blob.bot_wish = Vector3.ZERO
		return
	var to := _path[0] - blob.global_position
	to.y = 0.0
	if to.length() < 0.35:
		_path.pop_front()
		blob.bot_wish = Vector3.ZERO
		return
	var want := atan2(-to.x, -to.z)
	var diff := angle_difference(blob.look_yaw, want)
	_turn_to(want)
	# Erst drehen, dann laufen: mit Last nicht seitlich wegziehen
	var align := clampf(1.0 - absf(diff) / 1.2, 0.0, 1.0)
	blob.bot_wish = to.normalized() * clampf(to.length(), 0.4, 1.0) * align


## Begrenzte Drehrate wie ein Spieler mit Maus, mit Last langsamer.
func _turn_to(yaw: float) -> void:
	var rate := 3.0 * (blob.carry.turn_factor() if blob.carry else 1.0)
	var step := rate * get_physics_process_delta_time()
	blob.look_yaw = blob.look_yaw + clampf(angle_difference(blob.look_yaw, yaw), -step, step)


## Bis auf reach an den Gegenstand heran und ihn anschauen. true, wenn nah genug.
func _approach(p: Prop, reach: float) -> bool:
	var to := p.global_position - blob.global_position
	to.y = 0.0
	var want := atan2(-to.x, -to.z)
	_turn_to(want)
	_path.clear()
	if to.length() <= reach:
		blob.bot_wish = Vector3.ZERO
		return absf(angle_difference(blob.look_yaw, want)) < 0.15
	blob.bot_wish = to.normalized() * clampf(to.length() - reach + 0.3, 0.3, 1.0)
	return false


func _v(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func log_line(text: String) -> void:
	print("AUTOTEST %5.1f s  %s" % [_t, text])


func _finish(ok: bool, text: String) -> void:
	_done = true
	blob.bot_wish = Vector3.ZERO if blob else Vector3.ZERO
	print("AUTOTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	# Mit --save landet der Endstand im Spielstand (check.sh lädt ihn danach)
	if ok and multiplayer.is_server() and Args.save_name != "" and world.saver:
		world.saver.save()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
