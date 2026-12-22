class_name BowDraw
extends RefCounted
## Spannen des Bogens ohne Szene: Zug, ruhige Hand, Zittern bei zu langem Halten, müde Arme. Liefert auch,
## wie weit das Visier gerade wandert; der Rausch kommt als Faktor aus Tipsy.aim_sway() dazu.

const PULL_TIME := 0.85        ## s bis voll gespannt
const EASE_OFF := 0.3          ## s, um die Sehne ohne Schuss zurückzulassen
const STEADY := 2.0            ## s ruhig bei vollem Zug, danach zittert es
const TIRED := 6.5             ## s bei vollem Zug, dann geben die Arme nach
const SWAY := 0.0045           ## Bogenmaß Wandern bei ruhiger Hand
const SHIVER := 0.02           ## Bogenmaß Zittern kurz vor dem Nachgeben

var draw := 0.0
var held := 0.0                ## s bei vollem Zug
var nocked := true             ## Pfeil liegt auf der Sehne
var gave_up := false           ## Arme haben nachgegeben; erst loslassen, dann wieder ziehen
var _pulling := false
var _reload := 0.0
var _t := 0.0


## Ein Bild weiter. pull = Taste gehalten, ready = darf schießen.
## Gibt den Zug zurück, mit dem der Pfeil gerade losgeht, sonst 0.
func step(dt: float, pull: bool, ready := true) -> float:
	_t += dt
	if not nocked:
		_reload -= dt
		nocked = _reload <= 0.0
	if pull and ready and nocked and not gave_up:
		_pulling = true
		draw = minf(draw + dt / PULL_TIME, 1.0)
		if draw >= 1.0:
			held += dt
			if held >= TIRED:
				gave_up = true
				_pulling = false
		return 0.0
	var loose := _pulling and not pull and ready
	_pulling = false
	held = 0.0
	if not pull:
		gave_up = false
	if loose and draw >= ArrowFlight.MIN_DRAW:
		var power := draw
		draw = 0.0
		nocked = false
		_reload = ArcheryRound.RELOAD
		return power
	draw = maxf(draw - dt / EASE_OFF, 0.0)
	return 0.0


## 0..1: wie stark die Arme zittern.
func shiver() -> float:
	return clampf((held - STEADY) / (TIRED - STEADY), 0.0, 1.0)


## Wandern des Visiers (Bogenmaß, x rechts, y hoch). tipsy: Tipsy.aim_sway(), nüchtern um 1 herum.
func sway(tipsy: Vector2) -> Vector2:
	var s := shiver()
	return tipsy * SWAY * lerpf(1.6, 1.0, draw) \
		+ Vector2(sin(_t * 31.0) + sin(_t * 47.0) * 0.6, sin(_t * 37.0) + sin(_t * 53.0) * 0.6) * (SHIVER * 0.62 * s * s)


func cancel() -> void:
	draw = 0.0
	held = 0.0
	_pulling = false
