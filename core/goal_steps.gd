class_name GoalSteps
extends RefCounted
## Die Schritte von der leeren Garage bis zum ersten v2-Modell, abgelesen am AppSnapshot.
## Laptop, Telefon und HUD zeigen den nächsten; wohin es dafür in der Welt geht, sagt GoalGuide.


## Der nächste offene Schritt: {step (ab 1), total, title, body, app, done, place}.
## app: welche Laptop-App dabei hilft (leer = Arbeit in der Garage), place: &"hall" = in der Halle.
static func next(snap: Dictionary) -> Dictionary:
	var steps := _steps(snap)
	for i in steps.size():
		var s: Array = steps[i]
		if not s[0]:
			return {"step": i + 1, "total": steps.size(), "title": Fmt.t(s[1]), "body": Fmt.t(s[2]), "app": s[3], "done": false,
				"place": s[4] if s.size() > 4 else &""}
	return {"step": steps.size(), "total": steps.size(), "title": Fmt.t("v2 is live"),
		"body": Fmt.t("From garage to business park. Time to scale."), "app": &"models", "done": true}


## Angekommene Lieferungen, die noch jemand holen muss, je Ort: [{site, pickup, count, title}].
## site: &"shop" (Abholung beim Händler), &"garage" oder &"hall" (vor der Tür).
static func arrived(snap: Dictionary) -> Array[Dictionary]:
	var by_site := {}
	for o: Dictionary in snap.get("orders", []):
		if o.get("status") != OrderBook.ANGEKOMMEN:
			continue
		var pickup: bool = o.get("kind", &"") == &"abholung"
		var site: StringName = &"shop" if pickup else (&"hall" if StringName(o.get("site", &"")) == &"hall" else &"garage")
		if not by_site.has(site):
			by_site[site] = {"site": site, "pickup": pickup, "count": 0, "title": String(o.get("name", ""))}
		by_site[site].count += maxi(int(o.get("qty", 1)), 1)
	var out: Array[Dictionary] = []
	for site: StringName in [&"shop", &"garage", &"hall"]:
		if by_site.has(site):
			out.append(by_site[site])
	return out


## Alle Schritte: [erledigt, Titel, Text, App (, Ort)]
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
	var grown := float(st.get("users", 0.0)) >= Funding.MIN_USERS and float(st.get("mrr", 0.0)) >= Funding.MIN_MRR
	var hall_gpus: bool = (snap.get("sites", []) as Array).any(func(site: Dictionary) -> bool:
		return int(site.get("tier", 1)) >= 2 and bool(site.get("rented", false)) and int(site.get("gpus", 0)) > 0)
	var offer: Dictionary = st.get("offer", {})
	var series_a := bool(st.get("series_a_done", false))
	return [
		[has_tools, "Buy your tools",
			"Box cutter, cordless drill and antistatic strap. Open the laptop and visit the shop.", &"shop"],
		[has_rack, "Buy a rack",
			"Servers need somewhere to live. A flat-pack rack will do.", &"shop"],
		[servers or _any(ordered, &"server"), "Buy a server",
			"Every AI empire starts with a used server. Check the shop.", &"shop"],
		[gpus or _any(ordered, &"gpu"), "Buy a GPU",
			"A server without GPUs is a very loud space heater.", &"shop"],
		[servers and gpus,
			"Collect your delivery" if waiting else "Install the hardware",
			"Something is waiting for you. Go and get it." if waiting
				else "Build the rack, carry the server in, then slot the GPU in.", &"deliveries" if waiting else &""],
		[not run.is_empty() or released, "Start training",
			"Pick a model in the Models app and give it compute.", &"models"],
		[bool(run.get("can_release", false)) or released, "Reach the 50% checkpoint",
			"Training runs on its own. Keep the garage cool.", &"compute"],
		[released, "Release your model", "Ship it. Perfection is for companies with funding.", &"models"],
		[grown, "Grow to %d users and €%s MRR" % [int(Funding.MIN_USERS), Fmt.count(Funding.MIN_MRR)],
			"Tune prices and keep enough inference compute.", &"models"],
		[int(st.get("team", 0)) >= Funding.MIN_TEAM, "Hire your first person",
			"Investors like to see that someone besides you believes in this.", &"team"],
		[bool(st.get("seed_done", false)), "Close the seed round",
			"Read the offer and sign it." if not offer.is_empty()
				else "Hit every criterion and an investor will call.", &"messages"],
		[int(st.get("site_tier", 1)) >= 2, "Rent the business park hall",
			"The garage fuse box has given all it can. Sign for the hall in Property.", &"sites"],
		[hall_gpus, "Move GPUs to the hall",
			"Drive servers over in the car, or have new ones delivered. Rack them in the hall.", &"sites", &"hall"],
		[int(st.get("clients", 0)) >= Funding.A_CLIENTS or series_a, "Sign %d paying companies" % Funding.A_CLIENTS,
			"Companies call with requests. Sign them in Clients and keep enough inference for their SLA.", &"clients"],
		[series_a, "Close Series A",
			"Read the offer and sign it." if StringName(offer.get("round", &"")) == &"series_a"
				else "Ten companies, v1, the hall and €%dk MRR. Then the VCs call." % int(Funding.A_MRR / 1000.0), &"messages"],
		[int(st.get("top_major", 0)) >= 2, "Release a v2 model",
			"Research the v2 architecture, then train it on the hall's compute.", &"models"],
	]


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
