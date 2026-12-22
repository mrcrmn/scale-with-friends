class_name RackSimBridge
extends RefCounted
## Gleicht die physischen Racks (RackModel) mit dem Rechenpool der Simulation ab.
## Eingebaute Server landen im Pool und hängen am Stromkreis ihres Racks an ihrem
## Standort, GPUs zählen mit ihrer Einbauqualität. Läuft bei jeder Rack-Änderung,
## auch nach Snapshots. Alle Racks werden gemeinsam abgeglichen, damit ein Server,
## der von der Garage in die Halle umzieht, nicht doppelt oder gar nicht zählt.

## Die Steckdosenleiste hinter dem Garagen-Rack hängt an Stromkreis 0.
const RACK_CIRCUIT := 0
const DEFAULT_GPU := &"gpu_verdia"


## Ein einzelnes Rack (Garage). Gibt {"added", "removed"} zurück (Server plus GPUs).
static func sync(model: RackModel, sim: GameSim, circuit := RACK_CIRCUIT, site := &"") -> Dictionary:
	return sync_all([{"model": model, "circuit": circuit, "site": site}], sim)


## entries: Array von {"model": RackModel, "circuit": int, "site": StringName}.
static func sync_all(entries: Array, sim: GameSim) -> Dictionary:
	var added := 0
	var removed := 0
	if sim == null:
		return {"added": 0, "removed": 0}
	# Soll-Zustand: Server → Standort/Stromkreis, GPU → Server
	var want_servers := {}
	var want_gpus := {}
	for e: Dictionary in entries:
		var model: RackModel = e.get("model")
		if model == null:
			continue
		var site := sim.sites.resolve(StringName(e.get("site", &"")))
		for uid: int in model.devices:
			want_servers[uid] = {"model": model, "site": site, "circuit": int(e.get("circuit", RACK_CIRCUIT))}
			for g: Dictionary in model.devices[uid].gpus:
				want_gpus[int(g.uid)] = uid
	# Was im Pool steckt, aber nicht mehr (oder woanders) im Rack, fliegt raus
	for s_uid: int in sim.pool.servers.keys():
		if TurnkeyFloor.owns(s_uid):
			continue   # steht auf einem Stellplatz, nicht in einem Rack
		var w: Dictionary = want_servers.get(s_uid, {})
		var srv: Dictionary = sim.pool.servers[s_uid]
		if w.is_empty() or StringName(srv.get("site", &"")) != w.site:
			removed += _drop_server(sim, s_uid)
		elif int(srv.get("circuit", -1)) != w.circuit:
			# Umgesteckt: gleicher Server, gleiche Karten, nur an einer anderen (oder keiner) Dose
			sim.plug(s_uid, w.circuit)
	for g_uid: int in sim.pool.gpus.keys():
		if TurnkeyFloor.owns(g_uid):
			continue
		if not want_gpus.has(g_uid) or int(sim.pool.gpus[g_uid].server) != want_gpus[g_uid]:
			sim.remove_gpu(g_uid)
			removed += 1
	# Neue Server und GPUs anlegen
	for uid: int in want_servers:
		var w: Dictionary = want_servers[uid]
		var d: Dictionary = (w.model as RackModel).devices[uid]
		if not sim.pool.servers.has(uid):
			if sim.add_server(uid, d.hw, w.circuit, w.site).ok:
				added += 1
			else:
				continue
		for g: Dictionary in d.gpus:
			var g_uid := int(g.uid)
			if sim.pool.gpus.has(g_uid):
				continue
			var hw: StringName = g.get("hw", DEFAULT_GPU)
			if sim.add_gpu(g_uid, uid, hw, clampf(float(g.quality), 0.0, 1.0) * 100.0, bool(g.damaged)).ok:
				added += 1
	return {"added": added, "removed": removed}


## Server samt seinen GPUs aus dem Pool nehmen; zählt alles Entfernte.
static func _drop_server(sim: GameSim, uid: int) -> int:
	var n := 1
	for g_uid: int in sim.pool.gpus.keys():
		if int(sim.pool.gpus[g_uid].server) == uid:
			sim.remove_gpu(g_uid)
			n += 1
	sim.remove_server(uid)
	return n
