class_name PlantSource
extends PowerSource
## Das restaurierte Kernkraftwerk: 10 MW rund um die Uhr. Zustände: Ruine → Baustelle → bereit →
## Betrieb, nach einer Notabschaltung Pause bis zum nächsten Versuch. Bereit heißt noch nicht am Netz:
## Hochgefahren wird gemeinsam im Kraftwerk (minigames/reactor/), Geld und Regeln stehen in PlantDeal.
##
## Regelt nicht herunter: Was die Firma nicht braucht, bleibt als Überschuss zum Verkaufen übrig.

const KIND := &"plant"
const ID := &"plant"
const DATA := "res://data/sources/plant.tres"

const RUIN := &"ruin"
const BUILDING := &"building"
const IDLE := &"idle"
const RUNNING := &"running"
const FAULT := &"fault"

## Was auf der Baustelle gerade passiert, je ein Drittel der Bauzeit
const PHASES: Array[String] = ["Clearing thirty years of moss", "Welding pipes and pouring concrete", "Wiring up the control room"]

var data: PlantData
## Beginn und Ende der Bauzeit bzw. Ende der Pause (Spielstunden)
var from_h := 0.0
var ready_h := 0.0
var progress := 0.0        ## Baufortschritt bzw. Abkühlen, 0–1
var starts := 0            ## so oft ging das Werk ans Netz
var trips := 0             ## Notabschaltungen
var best_s := 0.0          ## schnellster Start in echten Sekunden (0 = noch keiner)
var stars := 0             ## beste Wertung
## Neuigkeiten seit dem letzten Schritt, PlantDeal holt sie ab (nicht gespeichert)
var news: Array[Dictionary] = []


func _init() -> void:
	data = load(DATA)
	id = ID
	kind = KIND
	title = data.display_name
	priority = PLANT
	state = RUIN


func capacity_kw() -> float:
	return data.capacity_kw


## Ausschalten fährt herunter: Danach muss der Reaktor neu hochgefahren werden.
func step(dt_h: float, env: Dictionary) -> void:
	if not enabled:
		stop()
	enabled = true
	super.step(dt_h, env)


func _run(_dt_h: float, env: Dictionary) -> void:
	var now := float(env.get("time_h", 0.0))
	match state:
		BUILDING:
			progress = clampf(inverse_lerp(from_h, ready_h, now), 0.0, 1.0) if ready_h > from_h else 1.0
			if progress >= 1.0:
				state = IDLE
				news.append({"type": &"plant_ready", "name": title, "kw": capacity_kw()})
		FAULT:
			progress = clampf(inverse_lerp(from_h, ready_h, now), 0.0, 1.0) if ready_h > from_h else 1.0
			if progress >= 1.0:
				state = IDLE
				news.append({"type": &"plant_cooled", "name": title})
		RUNNING:
			output_kw = capacity_kw()
			cost_h = data.cost_h


func restore(now: float) -> bool:
	if state != RUIN:
		return false
	state = BUILDING
	from_h = now
	ready_h = now + data.build_h
	progress = 0.0
	return true


## Der Start ist gelungen. seconds = Dauer in echten Sekunden, rating = 1–3 Sterne.
func go_online(seconds: float, rating: int) -> bool:
	if state != IDLE:
		return false
	state = RUNNING
	starts += 1
	stars = maxi(stars, clampi(rating, 1, 3))
	if seconds > 0.0 and (best_s <= 0.0 or seconds < best_s):
		best_s = seconds
	return true


## Notabschaltung: Der Reaktor muss erst abkühlen, kaputt geht nichts.
func trip(now: float) -> bool:
	if state != IDLE and state != RUNNING:
		return false
	state = FAULT
	trips += 1
	from_h = now
	ready_h = now + data.trip_pause_h
	progress = 0.0
	return true


## Geordnet herunterfahren
func stop() -> bool:
	if state != RUNNING:
		return false
	state = IDLE
	return true


## Was auf der Baustelle gerade passiert (englisch, für tr())
static func phase_text(at: float) -> String:
	return PHASES[clampi(int(at * PHASES.size()), 0, PHASES.size() - 1)]


func public_extra() -> Dictionary:
	return {"progress": progress, "ready_h": ready_h, "starts": starts, "trips": trips, "best_s": best_s, "stars": stars}


func save_extra() -> Dictionary:
	return {"from_h": from_h, "ready_h": ready_h, "progress": progress, "starts": starts, "trips": trips,
		"best_s": best_s, "stars": stars}


func load_extra(d: Dictionary) -> void:
	from_h = float(d.get("from_h", 0.0))
	ready_h = float(d.get("ready_h", 0.0))
	progress = clampf(float(d.get("progress", 0.0)), 0.0, 1.0)
	starts = maxi(int(d.get("starts", 0)), 0)
	trips = maxi(int(d.get("trips", 0)), 0)
	best_s = maxf(float(d.get("best_s", 0.0)), 0.0)
	stars = clampi(int(d.get("stars", 0)), 0, 3)
	if not state in [RUIN, BUILDING, IDLE, RUNNING, FAULT]:
		state = RUIN
