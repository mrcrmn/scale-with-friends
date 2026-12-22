class_name TurbineSource
extends PowerSource
## Gasturbine auf einem Anhänger: 500 kW, sofort da, laut und durstig. Sie liefert nur, was der
## Netzanschluss am Standort nicht hergibt, dreht aber auch im Leerlauf und trinkt dabei weiter.
## Strom gibt es erst, wenn der Anhänger am Rechenzentrum steht, das Kabel steckt und etwas im Tank ist.
## Wo der Anhänger steht (at), setzt die Welt des Hosts; so reist die Lage mit Spielstand und Gästen mit.
## Miete, Kauf, Tanken und Lärm rechnet TurbineFleet.

const KW := 500.0
const MIN_KW := 40.0              ## so viel schiebt sie auch im Leerlauf ins Netz
const TANK_H := 24.0              ## so viele Spielstunden reicht ein voller Tank bei Volllast
const IDLE_BURN := 0.10           ## Durst im Leerlauf (Anteil der Volllast)
const LOW := 0.2                  ## ab hier warnt sie
const RESERVE := 0.05

const PARKED := &"parked"         ## steht irgendwo, Kabel steckt nicht
const OFF := &"off"               ## angeschlossen, aber abgeschaltet
const RUNNING := &"running"
const DRY := &"dry"               ## Tank leer

var owned := false                ## gekauft statt gemietet
var rent_h := 0.0                 ## Miete in € je Spielstunde (Geschäftszeit)
var fuel := 0.5                   ## Füllstand 0–1
var socket := -1                  ## Steckplatz am Anschlusskasten, −1 = Kabel hängt an der Trommel
var towed := false                ## hängt gerade am Van
var at: Array = []                ## [x, y, z, Euler x, y, z]; leer = steht noch beim Verleih
var run_h := 0.0                  ## so lange ist sie „nur vorübergehend“ schon in Betrieb
var warned := 0                   ## 0 nichts, 1 Tank niedrig, 2 Reserve (jede Warnung kommt einmal)


func _init() -> void:
	priority = TURBINE
	title = "Gas turbine"
	state = PARKED


func capacity_kw() -> float:
	return KW


## Angeschlossen, eingeschaltet und mit Sprit: So viel kann der Standort auf sie zählen.
func ready_kw() -> float:
	return KW if enabled and socket >= 0 and fuel > 0.0 else 0.0


func is_running() -> bool:
	return state == RUNNING


## Anteil der Leistung, 0 im Leerlauf bis 1; danach richten sich Klang und Abgasfahne.
func load_share() -> float:
	return clampf((output_kw - MIN_KW) / (KW - MIN_KW), 0.0, 1.0) if is_running() else 0.0


## Durst in Tankfüllungen je Spielstunde bei dieser Leistung
static func burn(kw: float) -> float:
	return lerpf(IDLE_BURN, 1.0, clampf(kw / KW, 0.0, 1.0)) / TANK_H


## Spielstunden, bis der Tank bei der jetzigen Last leer ist
func hours_left() -> float:
	return fuel / burn(output_kw)


## Die Miete läuft auch, wenn sie aus ist; deshalb ersetzt sie den Schritt der Basisklasse.
func step(dt_h: float, env: Dictionary) -> void:
	super(dt_h, env)
	cost_h = 0.0 if owned else rent_h
	if socket < 0:
		state = PARKED
	elif fuel <= 0.0:
		state = DRY
	elif not enabled:
		state = OFF


## env.turbine_kw: Anteil dieser Turbine an dem, was der Anschluss nicht schafft (TurbineFleet.shares)
func _run(dt_h: float, env: Dictionary) -> void:
	if ready_kw() <= 0.0:
		return
	state = RUNNING
	output_kw = clampf(float(env.get("turbine_kw", 0.0)), MIN_KW, KW)
	fuel = maxf(fuel - burn(output_kw) * dt_h, 0.0)
	run_h += dt_h


static func pack_pose(xf: Transform3D) -> Array:
	var e := xf.basis.get_euler()
	return [xf.origin.x, xf.origin.y, xf.origin.z, e.x, e.y, e.z]


static func unpack_pose(a: Array) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(a[3], a[4], a[5])), Vector3(a[0], a[1], a[2]))


func public_extra() -> Dictionary:
	return {"owned": owned, "rent_h": rent_h, "fuel": fuel, "socket": socket, "towed": towed, "at": at.duplicate(),
		"run_h": run_h, "hours_left": hours_left(), "load": load_share()}


func save_extra() -> Dictionary:
	return {"owned": owned, "rent_h": rent_h, "fuel": fuel, "socket": socket, "towed": towed, "at": at.duplicate(),
		"run_h": run_h, "warned": warned, "title": title, "kw": output_kw}


func load_extra(d: Dictionary) -> void:
	owned = bool(d.get("owned", false))
	rent_h = maxf(float(d.get("rent_h", 0.0)), 0.0)
	fuel = clampf(float(d.get("fuel", 0.5)), 0.0, 1.0)
	socket = clampi(int(d.get("socket", -1)), -1, TurbineFleet.MAX - 1)
	towed = bool(d.get("towed", false))
	var pose: Variant = d.get("at", [])
	at = (pose as Array).map(func(v: Variant) -> float: return float(v)) if pose is Array and (pose as Array).size() == 6 else []
	run_h = maxf(float(d.get("run_h", 0.0)), 0.0)
	warned = int(d.get("warned", 0))
	title = String(d.get("title", title))
	output_kw = float(d.get("kw", 0.0))
