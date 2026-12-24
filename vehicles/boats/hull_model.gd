class_name HullModel
extends RefCounted
## Kräfte des Wassers auf einen Rumpf, ohne Nodes und ohne Physikraum: Boat ruft step() in jedem
## Physikschritt auf und gibt force und torque an seinen Körper weiter, der Prüfstand (BoatBench) rechnet
## damit dieselben Fahrten nach.
##
## Der Boden ist in Säulen geteilt. Jede fragt die Wellenhöhe an ihrem Ort und liefert dort
##   Auftrieb    nach der Eintauchtiefe: Tiefgang, Trimm, Rollen und Stampfen kommen von selbst
##   Dämpfung    gegen das Auf und Ab im Wasser
##   Druck       wenn der Boden schräg gegen das Wasser läuft: hebt den Rumpf bei Tempo aus dem Wasser
##               (Gleiten), legt ihn in die Kurve und schlägt beim Eintauchen
## Dazu kommen der Wellenwiderstand mit dem Buckel vor dem Gleiten, Reibung, der Kiel gegen seitliches
## Rutschen und der Wind.

const RHO := 1000.0
const AIR := 1.2
const G := 9.81
const ROWS := 6

var tune: BoatTuning
var level := 0.0                 ## Höhe des ruhigen Wassers (m)
var wake: Callable               ## optional: func(x, z) -> float, Wellen anderer Boote

# --- Ergebnis von step()
var force := Vector3.ZERO        ## N, Welt
var torque := Vector3.ZERO       ## Nm um den Schwerpunkt, Welt
var wet := 0.0                   ## Anteil des Bodens im Wasser, 0 = in der Luft
var lifted := 0.0                ## Anteil des Gewichts, den der Druck trägt (1 = gleitet ganz)
var impact := 0.0                ## Stoß des Wassers in diesem Schritt (m/s²)
var forward := 0.0               ## Fahrt durchs Wasser voraus (m/s)
var drift := 0.0                 ## … nach rechts
var draft := 0.0                 ## mittlere Eintauchtiefe (m)
var hump := 0.0                  ## 0–1: wie sehr das Boot gerade seine eigene Bugwelle hochfährt
var bow_spray := 0.0             ## 0–1: Wasser, das der Boden zur Seite wirft

var _at := PackedVector3Array()  ## Mitte je Säule
var _down := PackedVector3Array()    ## Außennormale des Bodens
var _area := PackedFloat32Array()
var _tall := PackedFloat32Array()
var _sides := PackedVector3Array()   ## je Reihe ein Punkt am Kiel für die Querkraft
var _side_len := 0.0
var _full := 0.0                 ## Summe der Flächen
var _resist_peak := 1.0


func _init(tuning: BoatTuning) -> void:
	tune = tuning
	_build()


func _build() -> void:
	var t := tune
	var step := t.length / ROWS
	_side_len = step
	for r in ROWS:
		var from_stern := (r + 0.5) / ROWS                     # 0 Heck, 1 Bug
		var z := t.length * (0.5 - from_stern)
		var rise := clampf((from_stern - t.bow_from) / (1.0 - t.bow_from), 0.0, 1.0)
		var climb := 2.0 * rise / ((1.0 - t.bow_from) * t.length)   # Steigung der Parabel
		var lift := rise * rise * (t.bow_y - t.keel_y)
		var slope := climb * (t.bow_y - t.keel_y)
		var half := t.beam * 0.5 * lerpf(1.0, t.bow_narrow, rise * rise)
		var across: Array[Vector2] = []                        # Ort quer, Breite
		if t.twin > 0.0:
			across.assign([Vector2(-t.twin, t.twin_width), Vector2(t.twin, t.twin_width)])
		else:
			for f: float in [-0.75, -0.25, 0.25, 0.75]:
				across.append(Vector2(f * half, half * 0.5))
		for c in across:
			var out := absf(c.x) / maxf(half, 0.01) if t.twin <= 0.0 else 0.5
			var bottom := minf(lerpf(t.keel_y, t.chine_y, out) + lift, t.deck_y - 0.05)
			var tall := t.deck_y - bottom
			var dead := (t.chine_y - t.keel_y) / maxf(t.beam * 0.5, 0.01) * signf(c.x) if t.twin <= 0.0 else 0.0
			_at.append(Vector3(c.x, bottom + tall * 0.5, z))
			_down.append(Vector3(dead, -1.0, -slope).normalized())
			_area.append(c.y * step)
			_tall.append(tall)
			_full += c.y * step
		if t.tube_x > 0.0:
			var narrow := lerpf(1.0, t.bow_narrow, rise * rise)
			var bottom := minf(t.tube_y + lift * 0.5, t.deck_y - 0.05)
			for side: float in [-1.0, 1.0]:
				_at.append(Vector3(side * t.tube_x * narrow, (bottom + t.deck_y) * 0.5, z))
				_down.append(Vector3(side * 0.35, -1.0, -slope * 0.5).normalized())
				_area.append(t.tube_width * step)
				_tall.append(t.deck_y - bottom)
		_sides.append(Vector3(0, minf(t.keel_y + lift, 0.1), z))
	_resist_peak = 0.001
	for p in t.resist:
		if p.x < 0.8:
			_resist_peak = maxf(_resist_peak, p.y)


## Fläche des Bodens (m²).
func area() -> float:
	return _full


## Trägheit um die eigenen Achsen (kg m²) für diese Masse.
func inertia(mass: float) -> Vector3:
	var t := tune
	var pitch := mass * pow(t.pitch_radius * t.length, 2.0)
	return Vector3(pitch, pitch * 1.05, mass * pow(t.roll_radius * t.beam, 2.0))


## Kräfte in diesem Schritt. xf: Lage des Boots, com: Schwerpunkt (Welt), vel: Geschwindigkeit des
## Schwerpunkts, spin: Drehung (rad/s, Welt), mass: samt Leuten und Ladung, stream: Strömung (x, z),
## wind: Geschwindigkeit der Luft (x, z).
func step(xf: Transform3D, com: Vector3, vel: Vector3, spin: Vector3, mass: float, stream := Vector2.ZERO, wind := Vector2.ZERO) -> void:
	var t := tune
	force = Vector3.ZERO
	torque = Vector3.ZERO
	var b := xf.basis
	var upright := clampf(b.y.y, 0.0, 1.0)
	var swell := Waves.hs * Waves.open(xf.origin.x, xf.origin.z)
	var rising := Waves.rise(xf.origin.x, xf.origin.z) if swell > 0.001 else 0.0
	var flow := Vector3(stream.x, 0, stream.y)
	var ahead := -b.z
	var rel := vel - flow
	forward = rel.dot(ahead)
	drift = rel.dot(b.x)
	var damp := 2.0 * t.heave_damp * sqrt(RHO * G * mass / _full)      # Ns/m je m²
	var under := 0.0                 # benetzte Fläche
	var depth := 0.0
	var pressed := 0.0               # Druckkraft nach oben
	var hit := 0.0
	var per_row := _at.size() / ROWS
	var other := 0.0
	for i in _at.size():
		var p := xf * _at[i]
		if wake.is_valid() and i % per_row == 0:
			other = wake.call(p.x, p.z)
		var water := level + swell * Waves.raw(p.x, p.z) + other
		var half := 0.5 * _tall[i] * absf(b.y.y) + 0.12 * (1.0 - absf(b.y.y))
		var sunk := (water - p.y + half) / (2.0 * half)
		if sunk <= 0.0:
			continue
		sunk = minf(sunk, 1.0)
		var a := _area[i]
		var wide := minf(sunk * _tall[i] / 0.05, 1.0)          # die ersten 5 cm tauchen weich ein
		under += a * wide
		depth += a * sunk * _tall[i]
		var arm := p - com
		var v := vel + spin.cross(arm)
		var up := RHO * G * a * _tall[i] * sunk
		var bob := v.y - rising
		up -= damp * a * wide * bob * (1.0 if bob < 0.0 else 0.6)     # hinaus leichter als hinein: So springt es
		var f := Vector3(0, maxf(up, 0.0), 0)
		if upright > 0.2 and sunk < 0.999:
			var n := b * _down[i]
			var w := v - flow
			w.y -= rising
			var into := w.dot(n)
			var along := (w - n * into).length()
			var push := 0.5 * RHO * a * wide * into * (t.plate * along + t.slam * absf(into))
			if into < 0.0:
				push *= 0.08                                 # hinter dem Boden reißt das Wasser ab: So hebt es über Wellen ab
			else:
				hit += push
			f -= n * push
			pressed -= n.y * push
		force += f
		torque += arm.cross(f)
	wet = under / _full
	draft = depth / maxf(under, 0.001) if under > 0.0 else 0.0
	lifted = clampf(pressed / (mass * G), -0.5, 3.0)
	impact = hit / mass
	var pace := absf(forward)
	var fn := t.froude(pace)
	var wave := t.resistance(fn)
	hump = clampf(wave / _resist_peak, 0.0, 1.0) * smoothstep(0.25, 0.45, fn) * (1.0 - smoothstep(0.75, 1.2, fn))
	bow_spray = clampf(pace / 9.0, 0.0, 1.0) * minf(wet * 3.0, 1.0)
	if wet > 0.0:
		var hold := minf(wet * 4.0, 1.0)
		# Widerstand längs: eigene Wellen und Reibung, angesetzt am Boden
		var drag := mass * G * wave * hold + 0.5 * RHO * t.friction * under * pace * pace + 6.0 * under * pace
		var at_floor := xf * Vector3(0, t.keel_y * 0.5, 0)
		_add(-ahead * signf(forward) * drag, at_floor - com)
		# Die eigene Welle: Bug auf dem Kamm, Heck im Tal
		torque += b.x * (mass * G * t.length * t.squat * hump * hold * signf(forward))
		# Kiel: jede Reihe wehrt sich gegen ihr eigenes seitliches Rutschen, dadurch hält das Boot Kurs
		for s in _sides:
			var p := xf * Vector3(0, t.side_y, s.z)
			var v := vel + spin.cross(p - com) - flow
			var slide := v.dot(b.x)
			var deep := clampf(draft - s.y + t.keel_y, 0.02, 0.8)
			var side := RHO * _side_len * deep * hold * (0.5 * t.side_grip * absf(slide) + t.side_cut * 0.5 * pace) * slide
			_add(-b.x * side, p - com)
		var turn := spin.dot(b.y)
		torque -= b.y * (turn * t.yaw_damp * mass * pow(t.pitch_radius * t.length, 2.0) * hold * (0.5 + 0.3 * pace))
	# Wind
	var gust := Vector3(wind.x, 0, wind.y) - vel
	var fa := gust.dot(b.z)
	var sa := gust.dot(b.x)
	_add((b.z * fa * absf(fa) * t.wind_front + b.x * sa * absf(sa) * t.wind_side) * (0.5 * AIR * 0.9),
			b * Vector3(0, t.deck_y, t.wind_back) + xf.origin - com)


func _add(f: Vector3, arm: Vector3) -> void:
	force += f
	torque += arm.cross(f)
