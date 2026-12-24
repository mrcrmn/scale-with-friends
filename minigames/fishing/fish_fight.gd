class_name FishFight
extends RefCounted
## Der Drill: ein Fisch an der Schnur, ohne Nodes und mit festem Startwert, damit Tests und Bots ihn nachspielen.
##
## Einholen (reel) zieht ihn heran und spannt die Schnur, Loslassen gibt nach. Zu lange zu fest, und sie reißt
## (strain), zu lange zu locker, und er schüttelt den Haken ab (slack). Der Fisch zieht zur Seite (side); hält
## man die Rute dagegen (rod mit umgekehrtem Vorzeichen), zieht er schwächer und wird schneller müde.
## Reißt er aus (RUN), ist Nachgeben oder Gegenhalten besser als Kurbeln.

enum Mode { CRUISE, RUN, REST }
enum Result { NONE, LANDED, SNAPPED, SLIPPED }

const REEL := 1.7                ## m/s ohne Widerstand
const RUN_PACE := 2.6            ## m/s, mit denen ein frischer starker Fisch Schnur zieht
const LANDED_AT := 1.3           ## m: nah genug am Boot
const TIRED := 0.34              ## erst mit so wenig Kraft lässt er sich herausheben
const LINE := 46.0               ## m Schnur auf der Rolle
const HIGH := 0.94               ## ab hier leidet die Schnur
const LOW := 0.11                ## darunter löst sich der Haken
const STRAIN_S := 0.8
const SLACK_S := 1.7
const GIVE := 0.5                ## Anteil der Spannung, wenn man nicht einholt
const HOLD := 0.45               ## so viel nimmt richtiges Gegenhalten weg

var fish: FishData
var distance := 12.0
var tension := 0.25
var energy := 1.0
var side := 0.0                  ## wohin der Fisch zieht, −1 links bis 1 rechts
var rod := 0.0                   ## wohin die Rute zeigt
var strain := 0.0                ## 0 bis 1, bei 1 reißt sie
var slack := 0.0                 ## 0 bis 1, bei 1 ist er weg
var mode := Mode.CRUISE
var result := Result.NONE
var time := 0.0
var ran := false                 ## in diesem Schritt ausgerissen (für Klang und Spritzer)

var _rng := RandomNumberGenerator.new()
var _left := 1.2                 ## s bis zum nächsten Einfall des Fischs
var _want := 0.0
var _dashes := 2                 ## seltene haben mehr davon: so oft macht er am Boot noch einmal kehrt


func _init(of: FishData, from: float, start_seed := 1) -> void:
	fish = of
	distance = maxf(from, 4.0)
	_dashes = fish.rarity + 1
	_rng.seed = start_seed
	_want = -1.0 if _rng.randf() < 0.5 else 1.0


## Wie stark er gerade zieht, 0 bis gut 1 (ohne Gegenhalten)
func pull() -> float:
	return fish.pull * (0.3 + 0.7 * energy) * [0.55, 1.0, 0.22][mode]


## 1 = Rute steht genau dagegen, −1 = sie hilft ihm
func hold() -> float:
	return clampf(-rod * side * 1.6, -1.0, 1.0)


func over() -> bool:
	return result != Result.NONE


func step(dt: float, reel: bool, lean: float) -> void:
	ran = false
	if over():
		return
	time += dt
	rod = clampf(lean, -1.0, 1.0)
	_think(dt)
	side = move_toward(side, _want, dt * lerpf(1.1, 3.2, fish.fury))
	var force := pull() * (1.0 - HOLD * hold())
	var goal := force + (0.26 + 0.52 * force) if reel else force * GIVE
	tension = move_toward(tension, clampf(goal, 0.0, 1.3), dt * (2.4 if goal > tension else 2.6))
	# Weg: Kurbeln holt ihn heran, ein Ausreißer nimmt Schnur
	var way := -REEL * clampf(1.0 - 0.72 * force, 0.15, 1.0) if reel else 0.12
	if mode == Mode.RUN:
		way = lerpf(way, RUN_PACE * fish.pull * (0.35 + energy), 0.75 if reel else 1.0) * (1.0 - 0.35 * maxf(hold(), 0.0))
	distance += way * dt
	energy = maxf(energy - dt / fish.stamina * (0.25 + 0.6 * minf(tension, 1.0) + 0.45 * maxf(hold(), 0.0)), 0.0)
	strain = clampf(strain + (dt / STRAIN_S * (1.0 + (tension - HIGH) * 3.0) if tension > HIGH else -dt / 1.4), 0.0, 1.0)
	slack = clampf(slack + (dt / SLACK_S if tension < LOW else -dt / 0.8), 0.0, 1.0)
	if strain >= 1.0 or distance > LINE:
		result = Result.SNAPPED
	elif slack >= 1.0:
		result = Result.SLIPPED
	elif distance <= LANDED_AT:
		if energy <= TIRED or _dashes <= 0:
			result = Result.LANDED
		else:
			_dashes -= 1             # noch zu munter: kehrt am Boot noch einmal um
			distance = LANDED_AT + 0.1
			_dash(1.3)


## Der Kescher ging daneben: Er haut noch einmal ab.
func escape_net() -> void:
	result = Result.NONE
	energy = maxf(energy, 0.42)
	distance = LANDED_AT + 0.4
	_dashes = 0
	_dash(1.5)


func _dash(seconds: float) -> void:
	mode = Mode.RUN
	_left = seconds
	ran = true


## Was als Nächstes: ziehen, ausreißen oder verschnaufen, und zu welcher Seite.
func _think(dt: float) -> void:
	_left -= dt
	if _left > 0.0:
		return
	var roll := _rng.randf()
	var wild := fish.fury * (0.35 + 0.65 * energy)
	if mode != Mode.RUN and roll < 0.18 + 0.62 * wild:
		_dash(_rng.randf_range(0.8, 1.3 + fish.fury))
	elif roll > 0.72 + 0.2 * wild:
		mode = Mode.REST
		_left = _rng.randf_range(0.8, 1.6)
	else:
		mode = Mode.CRUISE
		_left = _rng.randf_range(1.0, 2.2) * lerpf(1.2, 0.7, fish.fury)
	if _rng.randf() < 0.35 + 0.5 * fish.fury:
		_want = -signf(_want) * _rng.randf_range(0.5, 1.0)
	else:
		_want = signf(_want) * _rng.randf_range(0.35, 1.0)
