class_name FavorViews
extends RefCounted
## Texte der Gefallen für Telefon und Karte. Rechnet aus Buch und Ort des eigenen Blobs, ohne Nodes.

const State := FavorBook.State


## Bildschirm „Favors“: {"open": [{title, body, who_text, dist_text, ready}], "done": [{title}], "empty_text"}
static func phone(world: Node) -> Dictionary:
	var out := {"open": [], "done": [], "empty_text": Fmt.t("Nobody has asked you for anything yet. Talk to the neighbors, they have plenty of problems.")}
	var t := _talk(world)
	if t == null:
		return out
	var at := _here(world)
	for f in t.book.open_list():
		var goal := t.goal_of(f)
		out.open.append({"title": Fmt.t(f.title), "body": body(t, f), "who_text": who(t, f), "ready": t.book.state(f.id) == State.READY,
			"dist_text": MapView._distance(at, _flat(goal)) if goal.is_finite() and at.is_finite() else ""})
	for f in t.book.in_state([State.DONE]):
		out.done.append({"title": Fmt.t(f.title)})
	if not out.done.is_empty():
		out.empty_text = Fmt.t("Nothing open. The street is almost fond of you.")
	return out


## Kachel auf dem Startbildschirm
static func tile(world: Node) -> String:
	var t := _talk(world)
	return Fmt.t("%d open") % (t.book.open_list().size() if t else 0)


## Was jetzt zu tun ist
static func body(t: TalkSync, f: FavorData) -> String:
	if t.book.state(f.id) == State.READY:
		return Fmt.t("All sorted. Now go back and tell %s.") % Fmt.t(DialogData.of(f.giver).name_of(f.person))
	return Fmt.t(f.task)


static func who(t: TalkSync, f: FavorData) -> String:
	var to := f.target if f.goal == FavorData.Goal.TELL and t.book.state(f.id) == State.OPEN else f.giver
	return Fmt.t("%s · No. %d") % [Fmt.t(DialogData.of(to).name_of(f.person if to == f.giver else 0)), t.number_of(to)]


## Offene Gefallen für die Karte (Einträge wie in MapView)
static func marks(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var t := _talk(world)
	if t == null:
		return out
	for f in t.book.open_list():
		var goal := t.goal_of(f)
		if goal.is_finite():
			out.append({"kind": MapView.FAVOR, "pos": _flat(goal), "label": Fmt.t(f.title), "icon": "favor",
				"color": UiKit.MINT if t.book.state(f.id) == State.READY else UiKit.CORAL_BG})
		if f.source != &"" and not t.bag().has(f.item):      # hier gibt es, was fehlt
			var shop: Dictionary = (world.get("places") as Places).get_place(f.source)
			out.append({"kind": MapView.FAVOR, "pos": shop.pos, "label": Fmt.t("%s from %s") % [Fmt.t(ItemDB.get_item(f.item).display_name), Fmt.t(shop.name)],
				"icon": ItemDB.get_item(f.item).icon, "color": UiKit.BUTTER_BG})
	return out


static func _talk(world: Node) -> TalkSync:
	return world.get("talk") as TalkSync if is_instance_valid(world) else null


static func _here(world: Node) -> Vector2:
	var blob: Variant = world.get("local_blob")
	return _flat((blob as Node3D).global_position) if is_instance_valid(blob) else Vector2.INF


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
