class_name WindSource
extends PowerSource
## Die fünf Windräder auf dem Kamm. Jedes wird einzeln gepachtet und steht, bis jemand am Turm die
## Rotorbremse löst. Bei Gewitter drehen alle aus dem Wind; danach klemmt manchmal eine Bremse.

const STORM_AT := 0.5            ## ab dieser Gewitterstärke steht alles still …
const CALM_AT := 0.25            ## … und erst darunter geht es weiter

var data := RenewablesData.current()
var leased: Array[bool] = []
var locked: Array[bool] = []     ## Bremse fest: nach der Pacht und manchmal nach einem Sturm
var halted := false              ## Sturmabschaltung
var storm := 0.0                 ## Wetter von außen (Renewables.weather)
var share := 0.0                 ## Leistung je Rad 0–1, zuletzt gerechnet


func _init() -> void:
	id = &"wind"
	title = "Wind turbines"
	priority = FREE
	leased.resize(data.turbines)
	locked.resize(data.turbines)
	leased.fill(false)
	locked.fill(true)


func capacity_kw() -> float:
	return leased.count(true) * data.turbine_kw


## Leistung eines Rades bei dieser Windstärke 0–1. Etwas milder als die dritte Potenz der Natur, damit auch
## ein gewöhnlicher Tag etwas bringt.
static func curve(wind: float, from: float, full: float) -> float:
	return pow(clampf((wind - from) / (full - from), 0.0, 1.0), 1.5)


func turns(i: int) -> bool:
	return i >= 0 and i < leased.size() and leased[i] and not locked[i] and not halted and enabled


func turning() -> int:
	return range(leased.size()).filter(turns).size()


## Gepachtet, aber jemand muss noch hinfahren
func waiting() -> Array[int]:
	var out: Array[int] = []
	for i in leased.size():
		if leased[i] and locked[i]:
			out.append(i)
	return out


func _run(_dt: float, env: Dictionary) -> void:
	share = curve(float(env.wind), data.wind_from, data.wind_full)
	output_kw = turning() * data.turbine_kw * share
	if halted:
		state = &"storm"
	elif turning() > 0:
		state = &"running" if output_kw > 0.5 else &"idle"
	else:
		state = &"locked"


## Die Pacht läuft auch weiter, wenn die Räder stehen (nur sie; der Wind kostet nichts).
func step(dt_h: float, env: Dictionary) -> void:
	super(dt_h, env)
	cost_h = leased.count(true) * data.lease_month / Staff.HOURS_PER_MONTH


## Sturm beginnt oder endet. Gibt das Rad zurück, dessen Bremse danach klemmt, sonst −1; dice 0–1 entscheidet.
func follow_storm(dice: float) -> int:
	if storm >= STORM_AT:
		halted = true
		return -1
	if not halted or storm > CALM_AT:
		return -1
	halted = false
	var running := range(leased.size()).filter(turns)
	if running.is_empty() or dice >= data.stuck_chance:
		return -1
	var i: int = running[floori(dice / data.stuck_chance * running.size())]
	locked[i] = true
	return i


func public_extra() -> Dictionary:
	return {"leased": leased.count(true), "leases": leased.duplicate(), "turning": turning(), "units_max": leased.size(), "waiting": waiting(), "halted": halted}


func save_extra() -> Dictionary:
	return {"leased": leased.duplicate(), "locked": locked.duplicate(), "halted": halted, "out": output_kw, "share": share}


func load_extra(d: Dictionary) -> void:
	var l: Array = d.get("leased", [])
	var k: Array = d.get("locked", [])
	for i in leased.size():
		leased[i] = i < l.size() and bool(l[i])
		locked[i] = i >= k.size() or bool(k[i])
	halted = bool(d.get("halted", false))
	output_kw = float(d.get("out", 0.0))
	share = float(d.get("share", 0.0))
