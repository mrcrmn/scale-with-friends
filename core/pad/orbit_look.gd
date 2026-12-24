class_name OrbitLook
extends RefCounted
## Blick um ein Fahrzeug herum, für die Außenkamera von Van und Boot, ohne Nodes. Der Stick schwenkt die Kamera,
## losgelassen bleibt sie, wo sie ist. Erst wenn sie eine Weile niemand anfasst und das Fahrzeug fährt, gleitet sie
## weich in die Ausgangslage zurück. Der Blick ist (Drehung, Neigung) in rad, relativ zum Fahrzeug.

const CALM := 0.55           ## so viel vom Tempo zu Fuß: Um ein Fahrzeug schwenkt man ruhiger
const SOFT := 9.0            ## 1/s: Schwenk läuft weich an und aus
const RECENTER := 4.0        ## s Fahrt ohne Stick und Maus, bis sie zurückgleitet
const EASE_S := 1.4          ## so lange läuft das Zurückgleiten an
const RETURN := 1.8          ## 1/s, wenn es angelaufen ist
const HOME := Vector2(0.0, -0.08)
const LOW := -0.8            ## steiler von oben geht es nicht
const HIGH := 0.45

var _spin := Vector2.ZERO    ## rad/s
var _idle := 0.0
var _back := 0.0
var _turn := PadLook.new()


## Die Maus hat den Blick bewegt: Die Wartezeit beginnt von vorn.
func touch() -> void:
	_idle = 0.0


## Neuer Blick für dieses Bild. setting: Regler für das Tempo 0–1, driving: Darf sie zurückgleiten?
func step(view: Vector2, stick: Vector2, dt: float, setting: float, driving: bool) -> Vector2:
	if dt <= 0.0:
		return view
	var want := _turn.turn(stick, dt, setting) / dt * CALM
	_idle = _idle + dt if driving and want == Vector2.ZERO else 0.0
	_spin = _spin.lerp(want, 1.0 - exp(-SOFT * dt))
	view.x = wrapf(view.x - _spin.x * dt, -PI, PI)
	view.y = clampf(view.y - _spin.y * dt, LOW, HIGH)
	_back = minf(_back + dt / EASE_S, 1.0) if _idle > RECENTER else 0.0
	var pull := 1.0 - exp(-RETURN * smoothstep(0.0, 1.0, _back) * dt)
	return Vector2(lerp_angle(view.x, HOME.x, pull), lerpf(view.y, HOME.y, pull))
