class_name ReactorView
extends RefCounted
## Weich gezogene Werte des Startversuchs für Anzeigen und Bauwerk: Vom Host kommen nur ein paar Stände
## je Sekunde, dazwischen laufen Zeiger, Räder und Restzeiten hier weiter.

const FOLLOW := 12.0

var power := 0.0
var rods := 0.0
var pressure := 0.45
var vent := 0.0
var risk := 0.0
var hold := 0.0
var needle := 0.0
var valves: Array[float] = [0.0, 0.0, 0.0, 0.0]
var jams: Array[float] = [0.0, 0.0, 0.0, 0.0]


## Sofort auf den Stand springen (Start, spätes Beitreten)
func snap(l: StartupLogic) -> void:
	_pull(l, 1.0)
	needle = l.needle


## host: Der Stand stimmt in jedem Bild und muss nicht geschätzt werden.
func follow(l: StartupLogic, delta: float, host: bool) -> void:
	if not host and l.is_live():
		# Zwischen zwei Ständen weiterzählen
		l.elapsed += delta
		for o in l.orders:
			o.left = maxf(float(o.left) - delta, 0.0)
		if l.phase == StartupLogic.Phase.SYNC and l.operator() != 0:
			l.needle = fposmod(l.needle + StartupLogic.SYNC_SPEED[mini(l.hits, StartupLogic.SYNC_HITS - 1)] * delta, 1.0)
	_pull(l, 1.0 - exp(-FOLLOW * delta))
	var off := fposmod(l.needle - needle + 0.5, 1.0) - 0.5
	if host or absf(off) > 0.2:
		needle = l.needle
	else:
		needle = fposmod(needle + off * (1.0 - exp(-20.0 * delta)), 1.0)


func _pull(l: StartupLogic, k: float) -> void:
	power = lerpf(power, l.power, k)
	rods = lerpf(rods, l.rods, k)
	pressure = lerpf(pressure, l.pressure, k)
	vent = lerpf(vent, l.vent, k)
	risk = lerpf(risk, l.risk, k)
	hold = l.hold if l.hold < hold else lerpf(hold, l.hold, k)
	for v in StartupLogic.VALVES:
		valves[v] = lerpf(valves[v], l.valves[v], k)
		jams[v] = lerpf(jams[v], l.jams[v], k)
