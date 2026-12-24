class_name LaptopGuide
extends RefCounted
## Führung im Laptop: Was ist im offenen Fenster als Nächstes zu tun, und welcher Knopf ist es?
## Das HUD ist ausgeblendet, solange man vor GaragOS sitzt; deshalb zeigt dort eine Leiste
## den nächsten Schritt, und ein pulsierender Rahmen (Spotlight) liegt um den richtigen Knopf.
## Ohne Nodes: Die Apps melden ihre Knöpfe unter Namen an (GaragOS.mark), hier stehen nur die Namen.

## Knopf je Schritt, sobald die richtige App offen ist
const MARKS := {
	&"train": &"train", &"checkpoint": &"training_share", &"release": &"release",
	&"hire": &"hire", &"seed": &"sign", &"hall": &"rent", &"datacenter": &"rent", &"clients": &"sign_client", &"series_a": &"sign",
	&"bridge": &"sign",
}
## Schritte, bei denen es in der Garage weitergeht, nicht am Laptop
const HANDS_ON := [&"collect", &"install", &"move", &"row_power"]


## step: GoalSteps.next(), view: {app (offene App), cart {id: Anzahl}, kinds {id: Art}, goal (GoalGuide.plan),
## stores {id: Name des Ladens, in dem es auch steht}}.
## Ergebnis: {title, hint, step, total, progress, urgent, app (dorthin wechseln, leer = schon richtig),
## close (Laptop zuklappen), marks (Namen der Knöpfe)}; leer, wenn alles geschafft ist.
static func plan(step: Dictionary, view: Dictionary) -> Dictionary:
	if step.is_empty() or bool(step.get("done", false)):
		return {}
	var id: StringName = step.get("id", &"")
	var out := {"title": step.get("title", ""), "hint": step.get("body", ""), "step": int(step.get("step", 1)),
		"total": int(step.get("total", 1)), "progress": float(step.get("progress", -1.0)), "urgent": false,
		"app": &"", "close": false, "marks": []}
	var goal: Dictionary = view.get("goal", {})
	# Sicherung raus oder Hitzestau: Das löst man nur in der Garage
	if bool(goal.get("urgent", false)):
		return _hands_on(out, goal, true)
	if id in HANDS_ON:
		return _hands_on(out, goal, false)
	if bool(step.get("wait", false)):
		return out   # Gerade gibt es nichts zu drücken: nur sagen, worauf man wartet
	var want: StringName = step.get("app", &"")
	if want != &"" and want != view.get("app", &""):
		out.app = want
		out.marks = [StringName("dock:%s" % want)]
		return out
	var items: Array = step.get("items", [])
	if not items.is_empty():
		return _shopping(out, step, view)
	if MARKS.has(id):
		out.marks = [MARKS[id]]
	# Ist noch ein anderer Verlauf offen, gibt es den Knopf zum Unterschreiben nicht: erst die Nachricht öffnen
	if String(step.get("investor", "")) != "":
		out.fallback = StringName("thread:%s" % step.investor)
	return out


## Shop: erst alles Nötige in den Warenkorb, dann bestellen.
static func _shopping(out: Dictionary, step: Dictionary, view: Dictionary) -> Dictionary:
	var cart: Dictionary = view.get("cart", {})
	var kinds: Dictionary = view.get("kinds", {})
	var kind: StringName = step.get("kind", &"")
	var missing: Array = (step.items as Array).filter(func(id: StringName) -> bool: return not cart.has(id))
	# Genügt irgendein Angebot dieser Art, zählt auch ein anderes als das vorgeschlagene
	if kind != &"" and cart.keys().any(func(id: StringName) -> bool: return kinds.get(id, &"") == kind):
		missing = []
	if missing.is_empty():
		# Alles aus demselben Laden: Dann lohnt sich die Fahrt
		var stores: Dictionary = view.get("stores", {})
		var where := String(stores.get(cart.keys()[0], "")) if not cart.is_empty() else ""
		if where != "" and cart.keys().all(func(id: StringName) -> bool: return stores.get(id, "") == where):
			out.hint = Fmt.t("Place the order, or drive to %s, take it off the shelf and pay less.") % where
		else:
			out.hint = Fmt.t("Everything you need is in the cart. Place the order.")
		out.marks = [&"order"]
		return out
	out.hint = "%s %s" % [out.hint, Fmt.t("Press the marked + Add button.") if missing.size() == 1
		else Fmt.t("Press the marked + Add buttons.")]
	# Blendet ein Filter die Karten aus, führt der Weg über „All“
	out.marks = missing.map(func(id: StringName) -> StringName: return StringName("item:%s" % id))
	out.fallback = &"filter:all"
	return out


static func _hands_on(out: Dictionary, goal: Dictionary, urgent: bool) -> Dictionary:
	out.urgent = urgent
	out.close = true
	out.marks = [&"close"]
	if String(goal.get("title", "")) != "":
		out.title = goal.title
	if String(goal.get("hint", "")) != "":
		out.hint = goal.hint
	return out
