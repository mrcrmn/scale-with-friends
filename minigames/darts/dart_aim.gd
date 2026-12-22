class_name DartAim
extends RefCounted
## Zielen beim Dart: Die Hand schwankt immer ein wenig, betrunken deutlich mehr. RMB hält den Atem an
## und beruhigt sie für zwei Sekunden, danach zittert sie kurz stärker. LMB halten holt aus, loslassen
## wirft; wer zu hastig loslässt, streut. Rechnet nur, Eingaben und Bild liegen bei DartHand.

const SWAY := 0.075                ## m auf der Scheibe: Schwanken einer nüchternen Hand
const STEADY := 0.17               ## Rest davon mit angehaltenem Atem
const TIRED := 1.5                 ## … und außer Atem
const BREATH := 2.0                ## s, die der Atem reicht
const RECOVER := 1.4               ## s, bis er ganz zurück ist
const AGAIN := 0.35                ## ab diesem Vorrat beruhigt RMB wieder
const PULL := 0.32                 ## s ausholen bis zum ruhigen Wurf
const HASTE := 0.055               ## m Streuung ohne Ausholen
const LOOSE := 0.006               ## m Streuung, die immer bleibt
const LONG := 2.5                  ## s: Wer so lange ausholt, fängt an zu zittern

var breath := 1.0                  ## 1 = ausgeruht, 0 = außer Atem
var steady := 0.0                  ## 0..1, wie ruhig die Hand gerade ist
var pull := 0.0                    ## 0..1, so weit ist ausgeholt
var offset := Vector2.ZERO         ## Schwanken auf der Scheibe (m)

var _held := 0.0                   ## s seit dem Ausholen
var _spent := false                ## außer Atem: erst erholen, dann wieder ruhig
var _t := 0.0
var _pulling := false


## sway ist Tipsy.aim_sway(): Richtung und Größe in Vielfachen der nüchternen Hand.
## Gibt true zurück, sobald der Pfeil die Hand verlässt.
func step(dt: float, use: bool, aim: bool, sway: Vector2) -> bool:
	_t += dt
	if aim and not _spent and breath > 0.0:
		breath = maxf(breath - dt / BREATH, 0.0)
		_spent = breath <= 0.0
	else:
		breath = minf(breath + dt / RECOVER, 1.0)
		if breath >= AGAIN and not aim:
			_spent = false
	steady = move_toward(steady, 1.0 if aim and not _spent else 0.0, dt / 0.28)
	var worn := smoothstep(LONG, LONG + 2.0, _held) + (1.0 - breath if _spent else 0.0)
	offset = sway * SWAY * lerpf(1.0, STEADY, steady) * lerpf(1.0, TIRED, clampf(worn, 0.0, 1.0))
	if use:
		if not _pulling:
			_pulling = true
			_held = 0.0
		_held += dt
		pull = clampf(_held / PULL, 0.0, 1.0)
		return false
	var released := _pulling
	_pulling = false
	return released


## Streuung dieses Wurfs; roll sind zwei Zufallszahlen −1..1.
func scatter(roll: Vector2) -> Vector2:
	return roll.limit_length(1.0) * lerpf(HASTE, LOOSE, smoothstep(0.0, 1.0, pull))


## Nach dem Wurf (oder wenn man die Linie verlässt): Hand zurück.
func release() -> void:
	pull = 0.0
	_held = 0.0
	_pulling = false


func pulling() -> bool:
	return _pulling
