class_name PadLook
extends RefCounted
## Umsehen, ohne Nodes. Mit dem Stick: runde Totzone, um die Mitte fein, und wer den Stick am Anschlag
## hält, dreht nach einem Moment schneller. Alles mal Zeit, damit die Bildrate keine Rolle spielt.

const INNER := 0.12        ## Totzone, größer als der übliche Drift eines DualSense
const OUTER := 0.96        ## ab hier gilt voller Ausschlag
const CURVE := 1.8         ## > 1: feiner um die Mitte
const SPEED := 2.4         ## rad/s bei vollem Ausschlag
const BOOST := 2.0         ## kommt am Anschlag dazu
const BOOST_AT := 0.94
const BOOST_S := 0.5       ## so lange wächst der Zuschlag
const STEEP := 0.65        ## senkrecht langsamer
const RANGE := 2.4         ## Regler für das Tempo: Mitte 1, Enden 1/RANGE und RANGE
const MOUSE := 0.0022      ## rad je Pixel der Maus

var _boost := 0.0


## Ausschlag nach Totzone und Kurve, Länge 0 bis 1, Richtung bleibt.
static func shape(stick: Vector2, curve := CURVE) -> Vector2:
	var len := stick.length()
	if len <= INNER:
		return Vector2.ZERO
	return stick / len * pow(clampf((len - INNER) / (OUTER - INNER), 0.0, 1.0), curve)


## Drehung für dieses Bild in rad (x nach rechts, y nach unten); setting ist der Regler 0 bis 1.
func turn(stick: Vector2, delta: float, setting := 0.5) -> Vector2:
	var hard := stick.length() >= BOOST_AT
	_boost = move_toward(_boost, 1.0 if hard else 0.0, delta / (BOOST_S if hard else BOOST_S * 0.3))
	var v := shape(stick) * (SPEED + BOOST * _boost) * pace(setting) * delta
	return Vector2(v.x, v.y * STEEP * flip())


## Regler 0 bis 1 als Faktor
static func pace(setting: float) -> float:
	return pow(RANGE, setting * 2.0 - 1.0)


## −1, wenn die Senkrechte umgekehrt sein soll
static func flip() -> float:
	return -1.0 if FxSettings.amount(&"invert_y") > 0.5 else 1.0


## Drehung in rad für eine Mausbewegung (x nach rechts, y nach unten)
static func mouse(relative: Vector2) -> Vector2:
	return Vector2(relative.x, relative.y * flip()) * MOUSE * pace(FxSettings.amount(&"mouse_look"))
