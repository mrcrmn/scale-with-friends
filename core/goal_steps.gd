class_name GoalSteps
extends RefCounted
## Die Schritte von der leeren Garage bis zum Modell aus dem eigenen Rechenzentrum, abgelesen am AppSnapshot.
## Laptop, Telefon und HUD zeigen den nächsten; wohin es dafür in der Welt geht, sagt GoalGuide.


## Der nächste offene Schritt: {id, step (ab 1), total, title, body, app, done, place, items, kind, progress, wait}.
## app: welche Laptop-App dabei hilft (leer = Arbeit in der Garage), place: &"hall" = in der Halle, &"datacenter" = im Rechenzentrum.
## items: Shop-Angebote, die jetzt dran sind, kind: ihre Art, wenn irgendeins davon genügt (leer = alle).
## progress: 0–1, wie weit der Schritt ist (-1 = nicht messbar), wait: gerade hilft nur Warten.
static func next(snap: Dictionary) -> Dictionary:
	var steps := _steps(snap)
	for i in steps.size():
		var s: Array = steps[i]
		if not s[1]:
			var out := {"id": s[0], "step": i + 1, "total": steps.size(), "title": Fmt.t(s[2]), "body": Fmt.t(s[3]), "app": s[4],
				"done": false, "place": &"", "items": [], "kind": &"", "progress": -1.0, "wait": false}
			if s.size() > 5:
				out.merge(s[5], true)
			return _with_offer(snap, out)
	return {"id": &"done", "step": steps.size(), "total": steps.size(), "title": Fmt.t("Every goal reached"),
		"body": Fmt.t("From garage to data center. The electricity bill has its own zip code now."), "app": &"models", "done": true,
		"place": &"", "items": [], "kind": &"", "progress": -1.0, "wait": false}


## Offenes Angebot eines Geldgebers. Eine Überbrückung geht vor dem eigentlichen Schritt: Wer sie bekommt,
## ist seit Stunden klamm und kommt beim Rest sonst nicht weiter. Die Nummer des Schritts bleibt, main ist
## der Titel des Schritts dahinter, investor sagt, wessen Nachricht man öffnen muss.
static func _with_offer(snap: Dictionary, out: Dictionary) -> Dictionary:
	var offer: Dictionary = (snap.get("stats", {}) as Dictionary).get("offer", {})
	if offer.is_empty():
		return out
	out.investor = String(offer.get("investor", ""))
	if StringName(offer.get("round", &"seed")) == &"bridge":
		out.merge({"id": &"bridge", "main": out.title, "title": Fmt.t("Money is tight: read the offer"),
			"body": Fmt.t("%s offers %s for %s of the company. Sign or decline in Messages.") % [out.investor,
				Fmt.money(float(offer.get("amount", 0.0))), Fmt.percent(float(offer.get("equity", 0.0)))],
			"app": &"messages", "place": &"", "items": [], "kind": &"", "progress": -1.0, "wait": false}, true)
	return out


## Angekommene Lieferungen, die noch jemand holen muss, je Ort: [{site, pickup, count, title}].
## site: &"shop" (Abholung beim Händler), &"garage", &"hall" oder &"datacenter" (vor der Tür).
static func arrived(snap: Dictionary) -> Array[Dictionary]:
	var by_site := {}
	for o: Dictionary in snap.get("orders", []):
		if o.get("status") != OrderBook.ANGEKOMMEN:
			continue
		var pickup: bool = o.get("kind", &"") == OrderBook.IN_STORE
		var site: StringName = &"shop" if pickup else (StringName(o.get("site", &"")) if StringName(o.get("site", &"")) in [&"hall", &"datacenter"] else &"garage")
		if not by_site.has(site):
			by_site[site] = {"site": site, "pickup": pickup, "count": 0, "title": String(o.get("name", "")),
				"shop": String(o.get("shop", ""))}
		by_site[site].count += maxi(int(o.get("qty", 1)), 1)
	var out: Array[Dictionary] = []
	for site: StringName in [&"shop", &"garage", &"hall", &"datacenter"]:
		if by_site.has(site):
			out.append(by_site[site])
	return out


## Alle Schritte: [id, erledigt, Titel, Text, App (, Zusätze für next())]
static func _steps(snap: Dictionary) -> Array:
	var st: Dictionary = snap.get("stats", {})
	var servers: bool = not (snap.get("servers", []) as Array).is_empty()
	var gpus: bool = (snap.get("servers", []) as Array).any(func(sv: Dictionary) -> bool: return not (sv.get("gpus", []) as Array).is_empty())
	var waiting: bool = (snap.get("orders", []) as Array).any(func(o: Dictionary) -> bool: return o.status == OrderBook.ANGEKOMMEN)
	var ordered := _ordered_by_kind(snap)
	# Erste Einkäufe: Werkzeug und Rack (fertig, sobald bestellt oder schon da; alte Spielstände
	# mit Servern haben beides längst)
	var setup: Dictionary = snap.get("setup", {})
	var tools: Array = ordered.get(&"tool", [0, 0])
	var has_tools: bool = servers or int(setup.get("tools", 0)) >= tools[1] or tools[0] >= tools[1]
	var has_rack: bool = servers or bool(setup.get("rack", false)) or _any(ordered, &"rack")
	var run: Dictionary = snap.get("training", {})
	var released := bool(st.get("released", false))
	# Während der Prüfung ist die Veröffentlichung kurz gesperrt; der Schritt davor bleibt trotzdem geschafft
	var testing := bool(run.get("evaluating", false)) and _trained(run) >= RELEASE_AT
	var grown := float(st.get("users", 0.0)) >= Funding.MIN_USERS and float(st.get("mrr", 0.0)) >= Funding.MIN_MRR
	var hall_gpus: bool = (snap.get("sites", []) as Array).any(func(site: Dictionary) -> bool:
		return int(site.get("tier", 1)) >= 2 and bool(site.get("rented", false)) and int(site.get("gpus", 0)) + int(site.get("turnkey", 0)) > 0)
	var offer: Dictionary = st.get("offer", {})
	var series_a := bool(st.get("series_a_done", false))
	# Was unterwegs ist, bevor es mit dem Einrichten weitergehen kann
	var coming := _coming(snap, &"gpu" if servers else &"server") if not (servers and gpus) and not waiting else {}
	var steps: Array = [
		[&"tools", has_tools, "Buy your tools", _tools_text(snap), &"shop", {"items": _unordered(snap, &"tool")}],
		[&"rack", has_rack, "Buy a rack",
			_offer_text(snap, &"rack", "Servers need somewhere to live. A flat-pack rack will do."), &"shop", _cheapest(snap, &"rack")],
		[&"server", servers or _any(ordered, &"server"), "Buy a server",
			_offer_text(snap, &"server", "Every AI empire starts with a used server."), &"shop", _cheapest(snap, &"server")],
		[&"gpu", gpus or _any(ordered, &"gpu"), "Buy a GPU",
			_offer_text(snap, &"gpu", "A server without GPUs is a very loud space heater."), &"shop", _cheapest(snap, &"gpu")],
		_install_step(servers and gpus, waiting, coming, snap),
		[&"train", not run.is_empty() or released, "Start training",
			"Pick a model in the Models app and press Train.", &"models"],
		[&"checkpoint", bool(run.get("can_release", false)) or testing or released, "Reach the 50% checkpoint",
			_checkpoint_text(snap), &"compute", {"progress": clampf(_trained(run) / RELEASE_AT, 0.0, 1.0), "wait": _share(snap, &"training") >= MIN_SHARE}],
		[&"release", released, "Release your model",
			"The evaluation is still running. You can release right after it." if testing
				else "Ship it. Perfection is for companies with funding.", &"models", {"wait": testing}],
		[&"grow", grown, "Grow to %d users and €%s MRR" % [int(Funding.MIN_USERS), Fmt.count(Funding.MIN_MRR)],
			_grow_text(st), &"models", {"progress": _grown(st)}],
		[&"hire", int(st.get("team", 0)) >= Funding.MIN_TEAM, "Hire your first person",
			"Investors like to see that someone besides you believes in this.", &"team"],
		[&"seed", bool(st.get("seed_done", false)), "Close the seed round",
			"Read the offer and sign it." if not offer.is_empty() and StringName(offer.get("round", &"seed")) == &"seed"
				else "Hit every criterion and an investor will call.", &"messages"],
		[&"hall", int(st.get("site_tier", 1)) >= 2, "Rent the business park hall",
			"The garage fuse box has given all it can. Sign for the hall in Property.", &"sites"],
		[&"move", hall_gpus, "Move GPUs to the hall",
			"Drive servers over in the car, or have new ones delivered. Rack them in the hall.", &"sites", {"place": &"hall"}],
		[&"clients", int(st.get("clients", 0)) >= Funding.A_CLIENTS or series_a, "Sign %d paying companies" % Funding.A_CLIENTS,
			"Companies call with requests. Sign them in Clients and keep enough inference for their SLA.", &"clients"],
		[&"series_a", series_a, "Close Series A",
			"Read the offer and sign it." if StringName(offer.get("round", &"")) == &"series_a"
				else "Ten companies, v1, the hall and €%dk MRR. Then the VCs call." % int(Funding.A_MRR / 1000.0), &"messages"],
		[&"v2", int(st.get("top_major", 0)) >= 2, "Release a v2 model",
			"Research the v2 architecture, then train it on the hall's compute.", &"models"],
	]
	return steps + _datacenter_steps(snap)


## Nach der Series A: Flüssigkühlung, Baustelle, erste Rack-Reihe, v4. Leer, wo es kein Rechenzentrum gibt.
static func _datacenter_steps(snap: Dictionary) -> Array:
	var id := TurnkeyFloor.DATACENTER
	var site := {}
	for s: Dictionary in snap.get("sites", []):
		if StringName(s.get("id", &"")) == id:
			site = s
	if site.is_empty():
		return []
	var st: Dictionary = snap.get("stats", {})
	var rented := bool(site.get("rented", false))
	var building := bool(site.get("building", false))
	var cooled := rented or building or (snap.get("tech", {}).get("nodes", []) as Array).any(func(n: Dictionary) -> bool:
		return StringName(n.id) == &"liquid_cooling" and StringName(n.state) == &"done")
	var spots: Array = (snap.get("turnkey", {}).get("spots", []) as Array).filter(func(s: Dictionary) -> bool: return StringName(s.site) == id)
	var ordered := (snap.get("orders", []) as Array).any(func(o: Dictionary) -> bool:
		return StringName(o.get("site", &"")) == id and StringName(o.get("status", &"")) == OrderBook.UNTERWEGS)
	var on := spots.any(func(s: Dictionary) -> bool: return s.state == TurnkeyFloor.ON)
	var row: Array = [&"row", on, "Order your first rack row",
		"Rows for the data center are in the Shop. They come with a truck, a crane and a very long invoice.", &"shop"]
	if not spots.is_empty():
		row = [&"row_power", on, "Power up your first rack row",
			"Unpack the crate in the data center and switch the row on.", &"compute", {"place": id}]
	elif ordered:
		row = [&"row_wait", on, "Wait for your rack row", "The truck is on its way to the data center.", &"deliveries", {"wait": true}]
	return [
		[&"cooling_tech", cooled, "Research liquid cooling", "Bigger racks boil the air. Water is patient.", &"research"],
		[&"datacenter", rented, "Your data center is being built" if building else "Build a data center",
			"Drive by and look important. The crew likes doughnuts." if building
				else "There is a plot in the industrial district. Sign for it in Property.", &"sites",
			{"wait": building, "progress": float(site.get("progress", 0.0)) if building else -1.0}],
		row,
		[&"v4", int(st.get("top_major", 0)) >= 4, "Release a v4 model",
			"Frontier needs a full data center, a few research projects and patience.", &"models"],
	]


## Schritt 5 hat drei Gesichter: Lieferung holen, auf sie warten oder einbauen.
static func _install_step(done: bool, waiting: bool, coming: Dictionary, snap: Dictionary) -> Array:
	if waiting:
		return [&"collect", done, "Collect your delivery", "Something is waiting for you. Go and get it.", &"deliveries"]
	if not coming.is_empty():
		return [&"wait", done, "Wait for your delivery",
			Fmt.t("%s arrives around %s. The mirror in the garage has hats.") % [coming.name, eta_clock(snap, coming)],
			&"deliveries", {"wait": true}]
	return [&"install", done, "Install the hardware",
		"Build the rack, carry the server in, then slot the GPU in.", &""]


# --- Texte mit Zahlen aus dem Spielstand --------------------------------------------

## Ab diesem Anteil des Trainings lässt sich ein Modell veröffentlichen
const RELEASE_AT := 0.5
## Weniger Anteil an der Rechenleistung heißt: Der Regler steht praktisch auf null.
const MIN_SHARE := 0.05


static func _tools_text(snap: Dictionary) -> String:
	var names := PackedStringArray()
	for id: StringName in _unordered(snap, &"tool"):
		names.append(_row(snap, id).get("name", String(id)))
	if names.is_empty():
		return "Box cutter, cordless drill and antistatic strap. Open the laptop and visit the shop."
	return Fmt.t("Still missing: %s.") % ", ".join(names)


static func _offer_text(snap: Dictionary, kind: StringName, text: String) -> String:
	var items: Array = _cheapest(snap, kind).items
	if items.is_empty():
		return text
	var c := _row(snap, items[0])
	return Fmt.t("%s Cheapest offer: %s for %s.") % [Fmt.t(text), c.name, Fmt.money(float(c.get("price", 0.0)))]


static func _checkpoint_text(snap: Dictionary) -> String:
	if _share(snap, &"training") < MIN_SHARE:
		return "Training gets no compute right now. Raise the Training slider in Compute."
	var done := _trained(snap.get("training", {}))
	var eta := float((snap.get("stats", {}) as Dictionary).get("training_eta_h", INF))
	if is_inf(eta) or eta <= 0.0 or done >= RELEASE_AT:
		return "Training runs on its own. Keep the garage cool."
	# Die Restzeit der Simulation gilt bis 100 %, hier zählt nur der Weg bis zur Hälfte
	return Fmt.t("Training runs on its own, about %s to go. Keep the garage cool.") \
		% Fmt.duration(eta * (RELEASE_AT - done) / (1.0 - done))


static func _grow_text(st: Dictionary) -> String:
	return Fmt.t("Now: %s users, €%s MRR. Tune prices and keep enough inference compute.") \
		% [Fmt.count(float(st.get("users", 0.0))), Fmt.count(float(st.get("mrr", 0.0)))]


static func _grown(st: Dictionary) -> float:
	return (clampf(float(st.get("users", 0.0)) / Funding.MIN_USERS, 0.0, 1.0)
		+ clampf(float(st.get("mrr", 0.0)) / Funding.MIN_MRR, 0.0, 1.0)) / 2.0


static func _trained(run: Dictionary) -> float:
	return clampf(float(run.get("progress", 0.0)) / maxf(float(run.get("budget_ce_h", 1.0)), 0.001), 0.0, 1.0)


static func _share(snap: Dictionary, key: StringName) -> float:
	return float((snap.get("alloc", {}) as Dictionary).get(key, 1.0))


## Ankunft einer Bestellung als Uhrzeit, wie sie das HUD oben rechts zeigt
static func eta_clock(snap: Dictionary, order: Dictionary) -> String:
	var st: Dictionary = snap.get("stats", {})
	var left := maxf(float(order.get("eta_h", 0.0)) - float(st.get("time_h", 0.0)), 0.0)
	return Fmt.clock(fmod(float(st.get("hour", 0.0)) + left, 24.0))


# --- Shop und Bestellungen ----------------------------------------------------------

static func _row(snap: Dictionary, id: StringName) -> Dictionary:
	for c: Dictionary in snap.get("catalog", []):
		if c.id == id:
			return c
	return {}


static func _starter(c: Dictionary, kind: StringName) -> bool:
	var spec: Dictionary = c.get("spec", {})
	return StringName(spec.get("kind", &"")) == kind and int(spec.get("tier", 0)) <= 0


## Noch nicht bestellte Angebote dieser Art (erste Stufe)
static func _unordered(snap: Dictionary, kind: StringName) -> Array:
	var have := {}
	for o: Dictionary in snap.get("orders", []):
		if o.status != OrderBook.RETOURE:
			have[o.get("item_id", &"")] = true
	return (snap.get("catalog", []) as Array).filter(func(c: Dictionary) -> bool:
		return _starter(c, kind) and not have.has(c.id)).map(func(c: Dictionary) -> StringName: return c.id)


## Das günstigste lieferbare Angebot dieser Art als {items, kind}
static func _cheapest(snap: Dictionary, kind: StringName) -> Dictionary:
	var best := {}
	for c: Dictionary in snap.get("catalog", []):
		if not _starter(c, kind) or int(c.get("stock", -1)) == 0:
			continue
		if best.is_empty() or float(c.get("price", 0.0)) < float(best.price):
			best = c
	return {"items": [] if best.is_empty() else [best.id], "kind": kind}


## Nächste Bestellung, die noch unterwegs ist und auf die der Aufbau wartet; leer = nichts zu warten.
static func _coming(snap: Dictionary, kind: StringName) -> Dictionary:
	var best := {}
	for o: Dictionary in snap.get("orders", []):
		if o.status != OrderBook.UNTERWEGS or not _starter(_row(snap, o.get("item_id", &"")), kind):
			continue
		if best.is_empty() or float(o.get("eta_h", 0.0)) < float(best.get("eta_h", 0.0)):
			best = o
	return best


## Angebote und Bestellungen im Shop je Art: {kind: [verschiedene bestellt, verschiedene im Angebot]}
static func _ordered_by_kind(snap: Dictionary) -> Dictionary:
	var ordered := {}
	for o: Dictionary in snap.get("orders", []):
		if o.status != OrderBook.RETOURE:
			ordered[o.get("item_id", &"")] = true
	var out := {}
	for c: Dictionary in snap.get("catalog", []):
		var spec: Dictionary = c.get("spec", {})
		if int(spec.get("tier", 0)) > 0:
			continue   # bessere Werkzeuge gehören nicht zum ersten Einkauf
		var n: Array = out.get_or_add(spec.get("kind", &""), [0, 0])
		n[0] += 1 if ordered.has(c.id) else 0
		n[1] += 1
	return out


static func _any(ordered: Dictionary, kind: StringName) -> bool:
	return ordered.has(kind) and ordered[kind][0] > 0
