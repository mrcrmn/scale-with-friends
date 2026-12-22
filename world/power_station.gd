class_name PowerStation
extends Node3D
## Stillgelegtes Atomkraftwerk „Valley Atomic“ hinter dem Umspannwerk: verfallene Ruine, Baustelle oder
## restauriertes Werk, dazu Hochfahren, Betrieb und Notabschaltung. Nur Bau, Licht, Klang und Kollision;
## die Regeln liegen anderswo und sagen hier nur an, was zu sehen ist (show_state, turn_valve, set_dials).
## Ursprung am Boden auf TownPlan.POWER_STATION, Norden −Z, das Tor liegt im Osten (+X).

## Zustände für show_state(); amount bedeutet je nach Zustand etwas anderes.
const RUIN := &"ruin"              ## amount egal
const BUILDING := &"building"      ## amount = Baufortschritt 0–1
const IDLE := &"idle"              ## restauriert und aus
const STARTING := &"starting"      ## amount = wie weit hochgefahren 0–1
const RUNNING := &"running"        ## amount = Leistung 0–1
const FAULT := &"fault"            ## Notabschaltung; amount = 1 frisch, 0 abgeklungen
const STATES: Array[StringName] = [RUIN, BUILDING, IDLE, STARTING, RUNNING, FAULT]

## Standplatz am Pult im Leitstand: Füße auf dem Boden, −Z ist die Blickrichtung (durchs Fenster in die Halle)
const DESK := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(0.0, 3.6, 17.0))
## Vier Ventile in der Turbinenhalle, vom Leitstand aus alle zu sehen: Ursprung am Handrad, +Z zum Spieler.
const VALVES: Array[Transform3D] = [
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(-12.0, 1.25, 26.6)),
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(-4.0, 1.25, 26.6)),
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(4.0, 1.25, 26.6)),
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(12.0, 1.25, 26.6)),
]
## Mitte der Toröffnung am Boden, +Z zeigt hinaus zur Straße (Foundry Loop)
const GATE := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(46.0, 0.0, 22.0))
## Zeigerinstrumente am Pult; set_dials() nimmt je Name einen Wert 0–1 (0,5 = Mitte der Skala)
const DIALS: Array[StringName] = [&"heat", &"pressure", &"water", &"power"]

var state: StringName = RUIN
var amount := 0.0


func _init() -> void:
	name = "Kraftwerk"


## Aussehen umschalten. Gleiche Werte kosten nichts, darf also jeden Schritt gerufen werden.
func show_state(new_state: StringName, value: float) -> void:
	state = new_state
	amount = clampf(value, 0.0, 1.0)


## Handrad index (0–3) steht auf open: 0 = zu, 1 = ganz offen. Das Rad dreht sich weich dorthin.
func turn_valve(_index: int, _open: float) -> void:
	pass


## Zeiger am Pult: {&"heat": 0.4, …}, Namen in DIALS; was fehlt, bleibt stehen.
func set_dials(_values: Dictionary) -> void:
	pass
