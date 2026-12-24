class_name StackBot
extends RefCounted
## Bot an der Kransteuerung: wartet ein paar Schwünge ab und lässt los, wenn die Lage über die Mitte
## kommt, je nach Können etwas zu früh oder zu spät. Schiefe Türme gleicht er ein wenig aus.

const LOOK := Vector2(1.1, 2.6)        ## s, die er mindestens zuschaut
const LATE := 0.075                    ## s Streuung bei Können 0
const STEP := 0.01

var skill := 0.6
var release := -1.0                    ## Uhr des Zugs, zu der er loslässt; < 0 = noch nicht entschieden
var _rng := RandomNumberGenerator.new()


func _init(how_good := 0.6, seeded := -1) -> void:
	skill = clampf(how_good, 0.0, 1.0)
	if seeded < 0:
		_rng.randomize()
	else:
		_rng.seed = seeded


## Neuer Zug: den passenden Moment suchen.
func plan(m: StackMatch) -> void:
	var goal := Vector2.ZERO
	var s := m.tower.strain()
	if s.ratio > 0.45:                     # gegen die Neigung legen
		goal = -(s.way as Vector2) * 0.5 * skill
	var line := StackMatch.axis(m.number + 1)
	var from := _rng.randf_range(LOOK.x, LOOK.y)
	var before := (m.offset_at(from) - goal).dot(line)
	release = from
	for k in 600:
		var t := from + (k + 1) * STEP
		var now := (m.offset_at(t) - goal).dot(line)
		if signf(now) != signf(before):
			release = t
			break
		before = now
	release = maxf(release + _rng.randfn(0.0, LATE * (1.0 - skill)), 0.3)


func forget() -> void:
	release = -1.0
