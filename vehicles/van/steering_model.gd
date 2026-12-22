class_name SteeringModel
extends RefCounted
## Lenkung des Vans ohne Szene: macht aus Taste oder Stick eine Lenkradstellung und daraus den
## Winkel der Vorderräder. Die Taste kennt nur ganz oder gar nicht, deshalb drei stille Helfer:
## eine Rampe, die bei Tempo ruhiger wird, ein Anschlag, der nur so weit reicht, wie die Reifen
## folgen, und Gegenlenken, sobald das Heck kommt.

const WHEELBASE := VanBody.WHEEL_REAR_Z - VanBody.WHEEL_FRONT_Z
const QUICK := 25.0                ## m/s (90 km/h): ab hier gilt die ruhige Rampe
const ANALOG := 0.985              ## darunter ist es ein Stick, keine Taste
const COUNTER_MAX := 0.62          ## rad

var tune: VanTuning
var input := 0.0                   ## Lenkrad, −1 (links) bis 1 (rechts)


func _init(tuning: VanTuning) -> void:
	tune = tuning


## Ein Schritt der Rampe. wanted: −1..1 von Taste oder Stick.
func step(dt: float, wanted: float, speed: float) -> float:
	var stick := absf(wanted) > 0.0 and absf(wanted) < ANALOG
	if stick:
		wanted = signf(wanted) * pow(absf(wanted), tune.stick_curve)
	var rate := tune.steer_return
	if stick:
		rate = tune.stick_speed
	elif wanted != 0.0 and signf(wanted) != -signf(input):
		rate = lerpf(tune.steer_fast_slow_car, tune.steer_fast_quick_car, clampf(absf(speed) / QUICK, 0.0, 1.0))
	input = move_toward(input, wanted, rate * dt)
	return input


## Größter Einschlag (rad) bei diesem Tempo und Grip.
func limit(speed: float, grip := 1.0) -> float:
	var v2 := maxf(speed * speed, 1.0)
	return clampf(WHEELBASE * tune.steer_g * grip * 9.81 / v2 + tune.steer_room, 0.04, tune.max_steer)


## Winkel der Vorderräder (rad, positiv = links). slide: Schwimmwinkel (rad, positiv = rutscht
## nach rechts), free: 0 bei gezogener Handbremse, dann hält sich die Hilfe zurück.
func angle(speed: float, slide: float, grip := 1.0, free := 1.0) -> float:
	var a := -input * limit(speed, grip)
	if speed > 3.0:
		var over := signf(slide) * maxf(absf(slide) - tune.countersteer_from, 0.0)
		a -= clampf(over, -COUNTER_MAX, COUNTER_MAX) * tune.countersteer * lerpf(0.3, 1.0, free) * smoothstep(3.0, 7.0, speed)
	return clampf(a, -tune.max_steer, tune.max_steer)
