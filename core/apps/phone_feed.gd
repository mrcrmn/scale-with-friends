class_name PhoneFeed
extends RefCounted
## Benachrichtigungen und Nachrichten fürs Telefon (und die Nachrichten-App des Laptops).
## Wandelt Simulations-Ereignisse in englische Push-Meldungen und Chat-Nachrichten um.
## Jeder Spieler hat seinen eigenen Gelesen-Stand; die Meldungen selbst sind für alle gleich.
##
## Meldung: {"id", "t", "app", "title", "body", "level", "buzz", "read", "thread"}
## Nachricht: {"id", "t", "from", "text", "mine"} in threads[contact]

const MAX_ITEMS := 60
const MAX_MESSAGES := 40

## Apps, zu denen eine Meldung führt
const BANK := &"bank"
const DELIVERIES := &"deliveries"
const COMPUTE := &"compute"
const PRICING := &"pricing"
const TEAM := &"team"
const RESEARCH := &"research"
const MESSAGES := &"messages"
const STATUS := &"status"
const NEWS := &"news"
const SITES := &"sites"
const CLIENTS := &"clients"
const POWER := &"power"
const FAVORS := &"favors"
const GIGS := &"gigs"

const INFO := &"info"
const GOOD := &"good"
const WARN := &"warn"
const ALERT := &"alert"

## Feste Absender für Nachrichten
const SUPPLIER := "Compuzon Support"
const REPORTER := "Byte Gazette"
const REALTOR := "Brick & Mortgage Lettings"
## Nachbarin aus dem Haus nebenan und die Lokalzeitung (Fußabdruck)
const NEIGHBOR := "Doris (No. 42)"
const LOCAL_PAPER := "Cul-de-Sac Courier"
## Umspannwerk (Stromnetz des Tals)
const GRID_OPERATOR := "Valley Grid Co."

var items: Array = []
## contact → {"name", "role", "messages": [...], "unread": int}
var threads := {}
var _next_id := 1


## Verarbeitet Ereignisse aus GameSim.take_events(). Gibt die neuen Meldungen zurück
## (für Vibration und Einblendung).
func push_events(events: Array) -> Array:
	var fresh: Array = []
	for e: Dictionary in events:
		var n := from_event(e)
		if n.is_empty():
			continue
		fresh.append(add(n))
	return fresh


## Eine Meldung aus einem Ereignis; leer, wenn das Ereignis keine Meldung wert ist.
## Nachrichten-Ereignisse legen zusätzlich eine Chat-Nachricht an.
func from_event(e: Dictionary) -> Dictionary:
	if String(e.get("type", &"")).begins_with("turbine_"):
		return TurbineNews.new(self, e).write()
	if String(e.get("type", &"")).begins_with("green_"):
		return RenewablesNews.new(self, e).write()
	if String(e.get("type", &"")).begins_with("plant_"):
		return PlantNews.new(self, e).write()
	var rival := String(e.get("type", &"")).begins_with("rival_")
	var town := String(e.get("type", &"")).begins_with("town_")
	var news := RivalNews.new(self, e) if rival else (TownNews.new(self, e) if town else EventNews.new(self, e))
	return news.write()


func add(n: Dictionary) -> Dictionary:
	n.id = _next_id
	_next_id += 1
	items.append(n)
	while items.size() > MAX_ITEMS:
		items.pop_front()
	return n


## Neue Chat-Nachricht; legt den Verlauf bei Bedarf an.
func message(contact: String, role: String, t: float, text: String, mine := false) -> void:
	if not threads.has(contact):
		threads[contact] = {"name": contact, "role": role, "messages": [], "unread": 0}
	var th: Dictionary = threads[contact]
	th.messages.append({"id": _next_id, "t": t, "from": contact if not mine else "", "text": text, "mine": mine})
	_next_id += 1
	while th.messages.size() > MAX_MESSAGES:
		th.messages.pop_front()
	if not mine:
		th.unread = int(th.unread) + 1


## Eigene Antwort im Verlauf (z. B. „Deal!“ nach Annahme des Angebots).
func reply(contact: String, text: String, t: float) -> void:
	message(contact, "", t, text, true)


func unread(app := &"") -> int:
	var n := 0
	for it: Dictionary in items:
		if not it.read and (app == &"" or it.app == app):
			n += 1
	return n


func unread_messages() -> int:
	var n := 0
	for th: Dictionary in threads.values():
		n += int(th.unread)
	return n


func mark_read(id: int) -> void:
	for it: Dictionary in items:
		if it.id == id:
			it.read = true


## Alle Meldungen einer App (oder alle) als gelesen markieren, z. B. beim Öffnen der App.
func mark_app_read(app := &"") -> void:
	for it: Dictionary in items:
		if app == &"" or it.app == app:
			it.read = true


func open_thread(contact: String) -> void:
	if threads.has(contact):
		threads[contact].unread = 0
	for it: Dictionary in items:
		if it.thread == contact:
			it.read = true


## Anzeige-Daten: neueste Meldung zuerst, mit Uhrzeit.
func view(stats: Dictionary, app := &"") -> Array:
	var out: Array = []
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		if app != &"" and it.app != app:
			continue
		var row := it.duplicate()
		row.time_text = Fmt.stamp(float(it.t), stats)
		out.append(row)
	return out


## Verläufe für die Nachrichten-App, zuletzt aktiver zuerst.
func thread_list(stats: Dictionary) -> Array:
	var out: Array = []
	for th: Dictionary in threads.values():
		var msgs: Array = th.messages
		var last: Dictionary = msgs.back() if not msgs.is_empty() else {}
		out.append({"name": th.name, "role": th.role, "unread": int(th.unread),
			"preview": String(last.get("text", "")).get_slice("\n", 0),
			"time_text": Fmt.stamp(float(last.get("t", 0.0)), stats), "t": float(last.get("t", 0.0))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) > float(b.t))
	return out


## Ein Verlauf als Anzeige-Daten: {"role", "messages": [{"text", "mine", "time_text"}, …]}
func conversation(contact: String, stats: Dictionary) -> Dictionary:
	var th: Dictionary = threads.get(contact, {"role": "", "messages": []})
	return {"role": th.role, "messages": th.messages.map(func(m: Dictionary) -> Dictionary:
		return {"text": m.text, "mine": m.mine, "time_text": Fmt.stamp(float(m.t), stats)})}


func to_dict() -> Dictionary:
	return {"items": items.duplicate(true), "threads": threads.duplicate(true), "next_id": _next_id}


func load_dict(d: Dictionary) -> void:
	items = (d.get("items", []) as Array).duplicate(true)
	threads = (d.get("threads", {}) as Dictionary).duplicate(true)
	_next_id = int(d.get("next_id", 1))
