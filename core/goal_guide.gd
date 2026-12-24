class_name GoalGuide
extends RefCounted
## Übersetzt den nächsten Schritt (GoalSteps.next) in ein Ziel in der Welt:
## welches Ding gerade markiert wird und was der Hinweis dazu sagt.
## Ohne Nodes, damit es sich ohne Szene testen lässt.
##
## Lage der Welt (alle Schlüssel optional):
##   carrying_server, holding_gpu: bool   – was der eigene Blob gerade hat
##   rack_servers, gpus_installed: int    – was schon im Rack steckt
##   free_gpu_slots: int                  – freie GPU-Plätze in eingebauten Servern
##   has_cutter: bool                     – Cuttermesser im Inventar
##   loose: {server, gpu, server_crate, gpu_crate, cutter, tool, tool_parcel, rack_kit: int} – lose Teile in der Welt
##   rack_built: bool (Standard true), carrying_rack_kit, has_drill: bool – Rack aufbauen
##   rack_plugged: bool (Standard true)   – das Garagen-Rack hängt am Strom (oder jemand zieht gerade sein Kabel)
##   holding_plug, dark_rack: bool        – Stecker in der eigenen Hand; ein Rack mit Servern ist nicht eingesteckt
##   tripped: bool                        – eine Sicherung ist draußen
##   temp: float, door_open: bool         – Garagenklima
##   hall_free: int                       – freie Racks in der Gewerbehalle
##   arrived: {pickup, title, shop}       – angekommene Lieferung, die am nächsten liegt
##   cutter_slot, gpu_slot: int           – Hotbar-Platz ab 1 (0 = nicht in der Hotbar)
##   cutter_ready, gpu_ready: bool        – gerade in der Hand
##   cutter_eta, drill_eta: String        – Uhrzeit, zu der das bestellte Werkzeug kommt ("" = nicht bestellt)
##   finds: int, has_shovel: bool        – so viele Fundstellen sind noch offen (Schatzsuche)

const NONE := &""
const LAPTOP := &"laptop"
const RACK := &"rack"
const SERVER := &"server"
const GPU := &"gpu"
const SERVER_CRATE := &"server_crate"
const GPU_CRATE := &"gpu_crate"
const CUTTER := &"cutter"
const BREAKER := &"breaker"
const DOOR := &"door"
const HALL := &"hall"
const DATACENTER := &"datacenter"
const HALL_RACK := &"hall_rack"
const TOOL := &"tool"            ## gelieferte Werkzeuge (außer dem Cuttermesser)
const TOOL_PARCEL := &"tool_parcel"   ## ungeöffnetes Paket, in dem Werkzeug steckt
const RACK_KIT := &"rack_kit"    ## Flachkarton mit dem Rack
const RACK_SPOT := &"rack_spot"  ## abgeklebter Platz in der Garage
const PARCEL := &"parcel"        ## Lieferung vor der Tür
const PICKUP := &"pickup"        ## Abholung beim Händler
const PLUG := &"plug"            ## Stecker eines Racks ohne Strom
const SOCKET := &"socket"        ## Leiste mit freier Dose für den Stecker in der Hand
const SHOVELS := &"shovels"      ## Schaufelständer neben der Einfahrt

## Ab dieser Entfernung (m) lohnt sich der Van
const FAR := 60.0

## Ab hier wird es warm genug, dass das offene Tor hilft (Drosselung beginnt bei Cooling.THROTTLE_START).
const HOT := 30.0


## Ergebnis: {target, title, hint, urgent}. title leer = Titel des Schritts behalten.
static func plan(step: Dictionary, w: Dictionary) -> Dictionary:
	# Dringendes zuerst: ohne Strom und mit Hitze läuft nichts weiter.
	if bool(w.get("tripped", false)):
		return _goal(BREAKER, "Power is out", "Flip the breaker back on at the fuse box.", true)
	if bool(w.get("holding_plug", false)):
		return _goal(SOCKET, "Plug in the rack", "Carry the plug to a power strip and press E. Mind the cable length.")
	if bool(w.get("dark_rack", false)):
		return _goal(PLUG, "A rack has no power", "Take its plug and press E at a power strip.", true)
	var servers := int(w.get("rack_servers", 0))
	if servers > 0 and float(w.get("temp", 20.0)) >= HOT and not bool(w.get("door_open", true)):
		return _goal(DOOR, "It's getting hot", "Open the garage door to let some air in.", true)
	if bool(step.get("done", false)):
		return _goal(NONE, "", "")
	# Überbrückungsgeld wartet auf eine Antwort; wer etwas trägt, stellt es erst ab
	if step.get("id", NONE) == &"bridge" and not bool(w.get("carrying_server", false)) and not bool(w.get("carrying_rack_kit", false)):
		return _goal(LAPTOP, "", String(step.get("body", "")))
	var n := int(step.get("step", 1))
	# Umzug: Server zur Halle bringen und dort einbauen
	if step.get("place", NONE) == &"hall":
		if bool(w.get("carrying_server", false)) and int(w.get("hall_free", 0)) > 0:
			return _goal(HALL_RACK, "Rack it in the hall", "Walk to a free rack in the hall and press E.")
		return _goal(HALL, "", String(step.get("body", "")))
	if step.get("place", NONE) == &"datacenter":
		return _goal(DATACENTER, "", String(step.get("body", "")))
	# Schritte 1–5 drehen sich um die Einrichtung: liegt schon etwas herum, geht das vor dem Kaufen.
	if n <= 5:
		var hw := _hardware(w)
		if not hw.is_empty():
			return hw
		# Angekommenes geht vor Bestellen: Die Kiste liegt schon da
		var parcel: Dictionary = w.get("arrived", {})
		if not parcel.is_empty():
			return _collect(parcel)
		if n <= 4:
			return _goal(LAPTOP, "", _shopping(step))
		if bool(step.get("wait", false)):
			return _goal(NONE, "", String(step.get("body", "")))   # Hier hilft nur Warten: kein Marker
		if step.get("app", NONE) == &"deliveries":
			return _goal(LAPTOP, "", "Check the Deliveries app to see where your order is.")
		return _goal(LAPTOP, "", "Waiting for hardware. The laptop knows more.")
	# Das Training läuft von selbst: Zeit für einen Ausflug
	if step.get("id") == &"checkpoint" and bool(step.get("wait", false)) and int(w.get("finds", 0)) > 0:
		var tip := "A red cross marks the spot." if bool(w.get("has_shovel", false)) else "Grab a shovel next to the driveway."
		return _goal(NONE if bool(w.get("has_shovel", false)) else SHOVELS, "Look around the valley",
			"%s %s" % [_t("Training runs on its own. Meanwhile: somebody buried old graphics cards out there."), _t(tip)])
	# Ab hier läuft alles über GaragOS: der Text des Schritts sagt schon, was zu tun ist.
	var body := String(step.get("body", ""))
	var g := _goal(LAPTOP, "", "Open your laptop.")
	if body != "":
		g.hint = body
	return g


## Nächstes Ziel beim Einrichten: Werkzeug aufheben, Rack aufbauen, dann ein Server ins Rack
## und eine GPU hinein.
static func _hardware(w: Dictionary) -> Dictionary:
	var loose: Dictionary = w.get("loose", {})
	var tools := int(loose.get("tool", 0))
	var cutters := 0 if bool(w.get("has_cutter", false)) else int(loose.get("cutter", 0))
	if tools + cutters > 0:
		return _goal(TOOL if tools > 0 else CUTTER, "Pick up your tools", "Press E to put them in your hotbar.")
	if int(loose.get("tool_parcel", 0)) > 0:
		return _goal(TOOL_PARCEL, "Open the parcel", "Press E, no knife needed. Your tools are inside.")
	if not bool(w.get("rack_built", true)):
		if bool(w.get("carrying_rack_kit", false)):
			if not bool(w.get("has_drill", false)):
				return _goal(RACK_SPOT, "Build the rack", "%s %s" % [_t("You'll need the cordless drill for this."), _where(w, "drill_eta")])
			return _goal(RACK_SPOT, "Build the rack", "Carry it to the taped spot in the garage and press E.")
		if int(loose.get("rack_kit", 0)) > 0:
			return _goal(RACK_KIT, "Grab the rack", "Press E to carry it. Flat packs are easier with a friend.")
		return {}
	var servers := int(w.get("rack_servers", 0))
	if bool(w.get("carrying_server", false)):
		return _goal(RACK, "Install the server", "Walk to the rack and press E.")
	if not bool(w.get("rack_plugged", true)):
		return _goal(PLUG, "Plug in the rack", "Its plug lies next to it. Press E to take it, then press E at a power strip.")
	if servers == 0:
		if int(loose.get("server", 0)) > 0:
			return _goal(SERVER, "Grab the server", "Press E to carry it. Heavy things are easier with a friend.")
		if int(loose.get("server_crate", 0)) > 0:
			return _cutter_first(w, _goal(SERVER_CRATE, "Unpack the server", _cutter_hint(w, "Hold LMB on the crate.")))
		return {}
	if int(w.get("gpus_installed", 0)) > 0 or int(w.get("free_gpu_slots", 0)) <= 0:
		return {}
	if bool(w.get("holding_gpu", false)):
		return _goal(RACK, "Insert the GPU", _in_hand(w, "gpu", "GPU", "Press E at the server in the rack."))
	if int(loose.get("gpu", 0)) > 0:
		return _goal(GPU, "Grab the GPU", "Press E to pick it up.")
	if int(loose.get("gpu_crate", 0)) > 0:
		return _cutter_first(w, _goal(GPU_CRATE, "Unpack the GPU", _cutter_hint(w, "Hold LMB on the box.")))
	return {}


## Ohne Cuttermesser geht keine Kiste auf: erst das Messer holen, sofern eins herumliegt.
static func _cutter_first(w: Dictionary, crate_goal: Dictionary) -> Dictionary:
	if bool(w.get("has_cutter", false)) or int((w.get("loose", {}) as Dictionary).get("cutter", 0)) <= 0:
		return crate_goal
	return _goal(CUTTER, "Grab the box cutter", "It's on the workbench. Crates don't open themselves.")


## Einkaufen: nennt, was der Schritt gerade braucht.
static func _shopping(step: Dictionary) -> String:
	var body := String(step.get("body", ""))
	var open := _t("Press E at the laptop and visit the shop.")
	return open if body == "" else "%s %s" % [body, open]


static func _collect(parcel: Dictionary) -> Dictionary:
	if bool(parcel.get("pickup", false)):
		var n := int(parcel.get("count", 1))
		var what: String = _t("%d items are ready at %s. Take the van.") % [n, parcel.get("shop", "")] if n > 1 \
			else _t("%s is ready at %s. Take the van.") % [parcel.get("title", ""), parcel.get("shop", "")]
		return _goal(PICKUP, "Pick up your order", what)
	return _goal(PARCEL, "Collect your delivery", _t("%s is %s. Press E to carry it in.") % [parcel.get("title", ""), ShipText.door(StringName(parcel.get("site", ShipTo.GARAGE)))])


## Woher ein fehlendes Werkzeug kommt: schon bestellt oder noch zu besorgen
static func _where(w: Dictionary, key: String) -> String:
	var eta := String(w.get(key, ""))
	return _t("Yours arrives around %s.") % eta if eta != "" else _t("Ask a teammate, or buy one in the shop.")


## Kiste öffnen: erst das Messer in die Hand nehmen, dann schneiden; ohne Messer sagen, woher es kommt.
static func _cutter_hint(w: Dictionary, action: String) -> String:
	if w.has("has_cutter") and not bool(w.has_cutter):
		return "%s %s" % [_t("You'll need a box cutter for this."), _where(w, "cutter_eta")]
	return _in_hand(w, "cutter", "box cutter", action)


## „Press 2 for the GPU, then: …“, solange das Ding noch nicht in der Hand ist
static func _in_hand(w: Dictionary, key: String, thing: String, action: String) -> String:
	if bool(w.get(key + "_ready", false)):
		return _t(action)
	var slot := int(w.get(key + "_slot", 0))
	if slot <= 0:
		return "%s %s" % [_t("Select the %s.") % _t(thing), _t(action)]
	return "%s %s" % [_t("Press %d for the %s.") % [slot, _t(thing)], _t(action)]


## Hängt bei weiten Wegen den Hinweis auf den Van an (in place).
static func add_travel(goal: Dictionary, distance: float, driving: bool) -> void:
	if distance < FAR or driving or goal.get("target", NONE) == NONE or goal.get("target", NONE) == PICKUP:
		return
	goal.hint = ("%s %s" % [goal.get("hint", ""), _t("It's a long way: the van is faster.")]).strip_edges()


static func _goal(target: StringName, title: String, hint: String, urgent := false) -> Dictionary:
	return {"target": target, "title": _t(title) if title != "" else "", "hint": _t(hint) if hint != "" else "",
		"urgent": urgent}


static func _t(s: String) -> String:
	return Fmt.t(s)
