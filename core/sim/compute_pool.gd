class_name ComputePool
extends RefCounted
## Eingebaute Server und GPUs als Rechenpool in CE (Compute-Einheiten pro Spielstunde).
## Abzüge: Einbauqualität, Beschädigung, Hitze (Drosselung) und fehlender Strom.
## Allokation per Schieberegler auf Inferenz, Training, Forschung und Mining.

## Ausfallrate eines soliden Servers (RackLord R2). Andere Gehäuse verschleißen ihre GPUs im
## Verhältnis dazu schneller oder langsamer (servers[uid].wear)
const SOLID_SERVER_RATE := 0.004

## Standort von Servern ohne Angabe (alte Spielstände, Tests)
const DEFAULT_SITE := &"garage"

## uid → {"uid", "circuit", "idle_kw", "powered", "site"}, von GameSim dazu "slots" und "wear"
var servers := {}
## uid → {"uid", "server", "ce", "idle_kw", "max_kw", "quality", "damaged", "failed", "failure_rate"}
var gpus := {}
## Anteile, Summe 1
var alloc := {&"inference": 0.5, &"training": 0.5, &"research": 0.0, &"mining": 0.0}
## Auslastung 0–1 aller GPUs (aus dem letzten Schritt, bestimmt den Stromverbrauch)
var utilization := 0.0
## Vom Stromnetz gedrosselte Standorte: Anteil der Volllast, der noch durchkommt (fehlt = 1)
var caps := {}


func add_server(uid: int, idle_kw: float, circuit := -1, site := DEFAULT_SITE) -> void:
	servers[uid] = {"uid": uid, "circuit": circuit, "idle_kw": idle_kw, "powered": false, "site": site}


## Faktor auf die Ausfallrate der GPUs aus den Hardware-Daten eines Servers; ohne Angabe 1.
static func wear_of(spec: Dictionary) -> float:
	return float(spec.get("failure_rate", SOLID_SERVER_RATE)) / SOLID_SERVER_RATE


## Steht der Server am Standort? Leerer Standort = alle.
func _at(s: Dictionary, site: StringName) -> bool:
	return site == &"" or StringName(s.get("site", DEFAULT_SITE)) == site


## Standort der GPU (über ihren Server); leer, wenn der Server fehlt.
func gpu_site(g: Dictionary) -> StringName:
	if not servers.has(g.server):
		return &""
	return StringName(servers[g.server].get("site", DEFAULT_SITE))


func remove_server(uid: int) -> void:
	servers.erase(uid)
	for g: int in gpus.keys():
		if gpus[g].server == uid:
			gpus.erase(g)


func set_circuit(server_uid: int, circuit: int) -> bool:
	if not servers.has(server_uid):
		return false
	servers[server_uid].circuit = circuit
	return true


func add_gpu(uid: int, server_uid: int, spec: Dictionary, quality: float, damaged := false) -> bool:
	if not servers.has(server_uid):
		return false
	gpus[uid] = {
		"uid": uid, "server": server_uid,
		"ce": float(spec.get("ce", 10.0)),
		"idle_kw": float(spec.get("idle_kw", 0.03)),
		"max_kw": float(spec.get("max_kw", 0.3)),
		"failure_rate": float(spec.get("failure_rate", 0.006)),
		"quality": clampf(quality, 0.0, 100.0), "damaged": damaged, "failed": false,
	}
	return true


func remove_gpu(uid: int) -> void:
	gpus.erase(uid)


## Setzt die Anteile; sie werden auf Summe 1 gebracht.
func set_allocation(inference: float, training: float, research: float, mining := 0.0) -> void:
	var a := maxf(inference, 0.0)
	var t := maxf(training, 0.0)
	var r := maxf(research, 0.0)
	var m := maxf(mining, 0.0)
	var sum := a + t + r + m
	if sum <= 0.0:
		a = 1.0
		sum = 1.0
	alloc = {&"inference": a / sum, &"training": t / sum, &"research": r / sum, &"mining": m / sum}


## Zusätzlicher Strombedarf (kW) je CE unter Last: was eine arbeitende gegenüber einer ruhenden Karte mehr zieht.
func load_kw_per_ce() -> float:
	var kw := 0.0
	var ce := 0.0
	for g: Dictionary in gpus.values():
		var own := gpu_ce(g, 1.0)
		if own > 0.0:
			ce += own
			kw += float(g.max_kw) - float(g.idle_kw)
	return kw / ce if ce > 0.0 else 0.0


## Leistungsfaktor aus der Einbauqualität (0–100) und Beschädigung.
static func quality_factor(quality: float, damaged: bool) -> float:
	var f := 0.75 + 0.25 * clampf(quality, 0.0, 100.0) / 100.0
	return f * (0.5 if damaged else 1.0)


func gpu_ce(g: Dictionary, throttle: float) -> float:
	if g.failed or not servers.has(g.server) or not servers[g.server].powered:
		return 0.0
	return float(g.ce) * quality_factor(g.quality, g.damaged) * throttle


func total_ce(throttle := 1.0) -> float:
	var sum := 0.0
	for g: Dictionary in gpus.values():
		sum += gpu_ce(g, throttle)
	return sum


## Rechenleistung eines Standorts mit dessen Hitzedrosselung.
func site_ce(site: StringName, throttle := 1.0) -> float:
	var sum := 0.0
	for g: Dictionary in gpus.values():
		if gpu_site(g) == site:
			sum += gpu_ce(g, throttle)
	return sum * float(caps.get(site, 1.0))


## GPUs (funktionierend) und Server je Standort, für Anzeigen; Komplett-Racks zählen extra.
func site_counts(site: StringName) -> Dictionary:
	var n_srv := 0
	var n_gpu := 0
	var n_racks := 0
	for s: Dictionary in servers.values():
		if TurnkeyFloor.owns(int(s.uid)):
			n_racks += 1 if _at(s, site) else 0
		elif _at(s, site):
			n_srv += 1
	for g: Dictionary in gpus.values():
		if not g.failed and gpu_site(g) == site and not TurnkeyFloor.owns(int(g.uid)):
			n_gpu += 1
	return {"servers": n_srv, "gpus": n_gpu, "turnkey": n_racks}


## Rechenleistung ohne Abzüge für Hitze und Strom (was möglich wäre).
func nominal_ce() -> float:
	var sum := 0.0
	for g: Dictionary in gpus.values():
		if not g.failed:
			sum += float(g.ce) * quality_factor(g.quality, g.damaged)
	return sum


func working_gpus() -> int:
	var n := 0
	for g: Dictionary in gpus.values():
		if not g.failed and not TurnkeyFloor.owns(int(g.uid)):
			n += 1
	return n


## Strombedarf je Kreis in kW. Server ohne Kreis (nicht eingesteckt) ziehen nichts.
func demand_by_circuit(site := &"") -> Dictionary:
	var d := {}
	var kw := _server_kw()
	for s: Dictionary in servers.values():
		if s.circuit < 0 or not _at(s, site):
			continue
		d[s.circuit] = float(d.get(s.circuit, 0.0)) + float(kw[s.uid])
	return d


## Verbrauch je Server samt GPUs bei der aktuellen Auslastung (uid → kW), in einem Durchgang:
## Ein volles Rechenzentrum hat Hunderte Einschübe.
func _server_kw() -> Dictionary:
	var kw := {}
	for s: Dictionary in servers.values():
		kw[s.uid] = float(s.idle_kw)
	for g: Dictionary in gpus.values():
		if not g.failed and kw.has(g.server):
			var busy := utilization if caps.is_empty() else utilization * float(caps.get(gpu_site(g), 1.0))
			kw[g.server] += lerpf(float(g.idle_kw), float(g.max_kw), busy)
	return kw


## Verbrauch der versorgten Server eines Standorts im Leerlauf (x) und was Volllast dazugibt (y), in kW.
func span_kw(site: StringName) -> Vector2:
	var out := Vector2.ZERO
	for s: Dictionary in servers.values():
		if s.powered and s.circuit >= 0 and _at(s, site):
			out.x += float(s.idle_kw)
	for g: Dictionary in gpus.values():
		if g.failed or gpu_site(g) != site or not servers[g.server].powered or servers[g.server].circuit < 0:
			continue
		out += Vector2(float(g.idle_kw), float(g.max_kw) - float(g.idle_kw))
	return out


## Übernimmt die Stromversorgung aus dem Netz.
func update_power(grid: PowerGrid, site := &"") -> void:
	for s: Dictionary in servers.values():
		if _at(s, site):
			s.powered = grid.is_powered(s.circuit)


## IT-Leistung der versorgten Server in kW (für PUE und Wärme).
func it_kw(site := &"") -> float:
	var sum := 0.0
	var kw := _server_kw()
	for s: Dictionary in servers.values():
		if s.powered and s.circuit >= 0 and _at(s, site):
			sum += float(kw[s.uid])
	return sum


## Wärme, die in der Halle bleibt (kW): Racks mit Wasserkühlung geben nur ihren heat_share an die Luft ab.
func heat_kw(site := &"") -> float:
	var sum := 0.0
	var kw := _server_kw()
	for s: Dictionary in servers.values():
		if s.powered and s.circuit >= 0 and _at(s, site):
			sum += float(kw[s.uid]) * float(s.get("heat_share", 1.0))
	return sum


## Würfelt Ausfälle aus. Die Ausfallrate pro Tag steigt mit schlechtem Einbau und Hitze.
func roll_failures(dt_h: float, heat_factor: float, rng: RandomNumberGenerator, site := &"") -> Array[int]:
	var failed: Array[int] = []
	for g: Dictionary in gpus.values():
		if g.failed or not servers.has(g.server) or not servers[g.server].powered:
			continue
		if not _at(servers[g.server], site):
			continue
		var rate := float(g.failure_rate) * QualityScore.failure_multiplier(g.quality) * heat_factor
		rate *= float(servers[g.server].get("wear", 1.0))
		if g.damaged:
			rate *= 3.0
		if rng.randf() < rate * dt_h / 24.0:
			g.failed = true
			failed.append(int(g.uid))
	return failed


func to_dict() -> Dictionary:
	return {"servers": servers.duplicate(true), "gpus": gpus.duplicate(true), "alloc": alloc.duplicate(), "utilization": utilization,
		"caps": caps.duplicate()}


func load_dict(d: Dictionary) -> void:
	servers.clear()
	gpus.clear()
	for s: Dictionary in (d.get("servers", {}) as Dictionary).values():
		servers[int(s.uid)] = s.duplicate()
		servers[int(s.uid)].uid = int(s.uid)
		servers[int(s.uid)].circuit = int(s.circuit)
		servers[int(s.uid)].site = StringName(s.get("site", DEFAULT_SITE))
	for g: Dictionary in (d.get("gpus", {}) as Dictionary).values():
		gpus[int(g.uid)] = g.duplicate()
		gpus[int(g.uid)].uid = int(g.uid)
		gpus[int(g.uid)].server = int(g.server)
	var a: Dictionary = d.get("alloc", {})
	set_allocation(float(a.get("inference", 1.0)), float(a.get("training", 0.0)), float(a.get("research", 0.0)),
		float(a.get("mining", 0.0)))
	# Auslastung bestimmt den Strombedarf des nächsten Schritts, also mitnehmen
	utilization = float(d.get("utilization", 0.0))
	caps.clear()
	var limits: Dictionary = d.get("caps", {})
	for site in limits:
		caps[StringName(site)] = float(limits[site])
