class_name CarryModel
extends RefCounted
## Gewicht beim Tragen: Tempo, Drehung und Belastung. Zu schwere Lasten allein
## tragen baut Belastung auf; ist sie voll, kippt der Blob nach vorn.

const SOLO_CAPACITY_KG := 20.0   ## so viel trägt ein Blob ohne Belastung
const RECOVER_RATE := 0.35
const HOLD_G := 9.8
const LIFT_RESERVE := 2.0     ## Hubkraft pro Träger: doppelte Solo-Kapazität
const HOLD_STIFFNESS := 110.0 ## Federsteife pro kg (Eigenfrequenz ca. 10 rad/s)
const HOLD_DAMPING := 0.75

var weight_kg := 0.0
var carriers := 1
var strength := 1.0           ## Kraft dieses Blobs, > 1 mit Lachgas (GasBoost)
## 0..1; bei 1 kippt der Blob
var strain := 0.0


func _init(weight := 0.0, carrier_count := 1) -> void:
	weight_kg = weight
	carriers = maxi(carrier_count, 1)


func effective_weight() -> float:
	return weight_kg / carriers / maxf(strength, 0.1)


## > 1 bedeutet: zu schwer für die Anzahl der Träger
func load_ratio() -> float:
	return effective_weight() / SOLO_CAPACITY_KG


func speed_factor() -> float:
	return clampf(1.0 - effective_weight() / 55.0, 0.35, 1.0)


func turn_factor() -> float:
	return clampf(1.0 - effective_weight() / 70.0, 0.4, 1.0)


func jump_factor() -> float:
	return clampf(1.0 - effective_weight() / 35.0, 0.0, 1.0)


## Schwankt sichtbar mit zunehmendem Gewicht (für Kamera und Ärmchen)
func sway() -> float:
	return clampf(load_ratio() - 0.4, 0.0, 1.2)


## Ein Schritt. moving: 0..1 Tempo, sprinting, jumped in diesem Schritt.
## Gibt true zurück, wenn der Blob umkippt.
func update(dt: float, moving: float, sprinting: bool, jumped := false) -> bool:
	var over := load_ratio() - 1.0
	if over <= 0.0 or moving < 0.05:
		strain = maxf(0.0, strain - RECOVER_RATE * dt)
	else:
		var rate := over * (0.9 if sprinting else 0.16) * moving
		strain += rate * dt
	if jumped and over > 0.0:
		strain += 0.25 + over * 0.5
	if strain >= 1.0:
		strain = 0.0
		return true
	return false


## Höchstkraft (N), mit der Träger einen Gegenstand halten können.
## power: Kraft aller Träger zusammen, ein Blob ohne Lachgas zählt 1.
static func max_hold_force(power: float) -> float:
	return SOLO_CAPACITY_KG * HOLD_G * LIFT_RESERVE * maxf(power, 1.0)


## Kraft der Haltefeder: zieht den Gegenstand zum Haltepunkt und trägt sein Gewicht.
## offset = Haltepunkt − Position, rel_vel = Geschwindigkeit − Geschwindigkeit des Haltepunkts.
## Die Kraft ist auf max_force begrenzt: Schwere Dinge hängen durch und schwingen nach.
static func hold_force(offset: Vector3, rel_vel: Vector3, mass: float, max_force: float) -> Vector3:
	var k := mass * HOLD_STIFFNESS
	var c := 2.0 * sqrt(k * mass) * HOLD_DAMPING
	var f := offset * k - rel_vel * c + Vector3.UP * mass * HOLD_G
	return f.limit_length(max_force)
