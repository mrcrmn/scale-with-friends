class_name GoalGuide
extends RefCounted
## Übersetzt den nächsten Schritt (AppViews.next_step) in ein Ziel in der Welt:
## welches Ding gerade markiert wird und was der Hinweis dazu sagt.
## Ohne Nodes, damit es sich ohne Szene testen lässt.
##
## Lage der Welt (alle Schlüssel optional):
##   carrying_server, holding_gpu: bool   – was der eigene Blob gerade hat
##   rack_servers, gpus_installed: int    – was schon im Rack steckt
##   free_gpu_slots: int                  – freie GPU-Plätze in eingebauten Servern
##   has_cutter: bool                     – Cuttermesser im Inventar
##   loose: {server, gpu, server_crate, gpu_crate, cutter, tool, rack_kit: int} – lose Teile in der Welt
##   rack_built: bool (Standard true), carrying_rack_kit, has_drill: bool – Rack aufbauen
##   tripped: bool                        – eine Sicherung ist draußen
##   temp: float, door_open: bool         – Garagenklima
##   hall_free: int                       – freie Racks in der Gewerbehalle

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
const HALL_RACK := &"hall_rack"
const TOOL := &"tool"            ## gelieferte Werkzeuge (außer dem Cuttermesser)
const RACK_KIT := &"rack_kit"    ## Flachkarton mit dem Rack
const RACK_SPOT := &"rack_spot"  ## abgeklebter Platz in der Garage

## Ab hier wird es warm genug, dass das offene Tor hilft (Drosselung beginnt bei Cooling.THROTTLE_START).
const HOT := 30.0


## Ergebnis: {target, title, hint, urgent}. title leer = Titel des Schritts behalten.
static func plan(step: Dictionary, w: Dictionary) -> Dictionary:
	# Dringendes zuerst: ohne Strom und mit Hitze läuft nichts weiter.
	if bool(w.get("tripped", false)):
		return _goal(BREAKER, "Power is out", "Flip the breaker back on at the fuse box.", true)
	var servers := int(w.get("rack_servers", 0))
	if servers > 0 and float(w.get("temp", 20.0)) >= HOT and not bool(w.get("door_open", true)):
		return _goal(DOOR, "It's getting hot", "Open the garage door to let some air in.", true)
	if bool(step.get("done", false)):
		return _goal(NONE, "", "")
	var n := int(step.get("step", 1))
	# Umzug: Server zur Halle bringen und dort einbauen
	if step.get("place", NONE) == &"hall":
		if bool(w.get("carrying_server", false)) and int(w.get("hall_free", 0)) > 0:
			return _goal(HALL_RACK, "Rack it in the hall", "Walk to a free rack in the hall and press E.")
		return _goal(HALL, "", String(step.get("body", "")))
	# Schritte 1–5 drehen sich um die Einrichtung: liegt schon etwas herum, geht das vor dem Kaufen.
	if n <= 5:
		var hw := _hardware(w)
		if not hw.is_empty():
			return hw
		if n <= 4:
			return _goal(LAPTOP, "", "Open the laptop on the workbench and visit the shop.")
		if step.get("app", NONE) == &"deliveries":
			return _goal(LAPTOP, "", "Check the Deliveries app to see where your order is.")
		return _goal(LAPTOP, "", "Waiting for hardware. The laptop knows more.")
	# Ab hier läuft alles über GaragOS: der Text des Schritts sagt schon, was zu tun ist.
	var body := String(step.get("body", ""))
	var g := _goal(LAPTOP, "", "Open the laptop on the workbench.")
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
	if not bool(w.get("rack_built", true)):
		if bool(w.get("carrying_rack_kit", false)):
			if not bool(w.get("has_drill", false)):
				return _goal(RACK_SPOT, "Build the rack", "You'll need the cordless drill for this.")
			return _goal(RACK_SPOT, "Build the rack", "Carry it to the taped spot in the garage and press E.")
		if int(loose.get("rack_kit", 0)) > 0:
			return _goal(RACK_KIT, "Grab the rack", "Press E to carry it. Flat packs are easier with a friend.")
		return {}
	var servers := int(w.get("rack_servers", 0))
	if bool(w.get("carrying_server", false)):
		return _goal(RACK, "Install the server", "Walk to the rack and press E.")
	if servers == 0:
		if int(loose.get("server", 0)) > 0:
			return _goal(SERVER, "Grab the server", "Press E to carry it. Heavy things are easier with a friend.")
		if int(loose.get("server_crate", 0)) > 0:
			return _cutter_first(w, _goal(SERVER_CRATE, "Unpack the server", "Select the box cutter and hold LMB on the crate."))
		return {}
	if int(w.get("gpus_installed", 0)) > 0 or int(w.get("free_gpu_slots", 0)) <= 0:
		return {}
	if bool(w.get("holding_gpu", false)):
		return _goal(RACK, "Insert the GPU", "Select the GPU and press E at the server.")
	if int(loose.get("gpu", 0)) > 0:
		return _goal(GPU, "Grab the GPU", "Press E to pick it up.")
	if int(loose.get("gpu_crate", 0)) > 0:
		return _cutter_first(w, _goal(GPU_CRATE, "Unpack the GPU", "Select the box cutter and hold LMB on the box."))
	return {}


## Ohne Cuttermesser geht keine Kiste auf: erst das Messer holen, sofern eins herumliegt.
static func _cutter_first(w: Dictionary, crate_goal: Dictionary) -> Dictionary:
	if bool(w.get("has_cutter", false)) or int((w.get("loose", {}) as Dictionary).get("cutter", 0)) <= 0:
		return crate_goal
	return _goal(CUTTER, "Grab the box cutter", "It's on the workbench. Crates don't open themselves.")


static func _goal(target: StringName, title: String, hint: String, urgent := false) -> Dictionary:
	return {"target": target, "title": _t(title) if title != "" else "", "hint": _t(hint) if hint != "" else "",
		"urgent": urgent}


static func _t(s: String) -> String:
	return Fmt.t(s)
