class_name SleepSounds
extends RefCounted
## Gerechnete Klänge zum Schlafen: Schnarchen und der Wecker mit den zwei Glocken.

const SNORE := "snore"
const RATTLE := "alarm_clock"


static func ensure() -> void:
	if Args.is_headless() or Sfx.streams.has(SNORE):
		return
	var air := [0.0, 0.0]
	Sfx.streams[SNORE] = Sfx._make(1.7, func(t: float) -> float:
		# Einatmen: Gaumen flattert, das Rauschen wird heller. Ausatmen: nur Luft.
		var pull := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.75, 0.95, t))
		var out := smoothstep(1.0, 1.2, t) * (1.0 - smoothstep(1.35, 1.7, t))
		var flutter := pow(0.5 + 0.5 * sin(TAU * (27.0 + 9.0 * t) * t), 3.0)
		air[0] += (Sfx._noise() - air[0]) * (0.05 + 0.08 * t)
		air[1] += (air[0] - air[1]) * 0.2
		return (air[0] * 2.6 * flutter + sin(TAU * 74.0 * t) * 0.22 * flutter) * pull + air[1] * 1.5 * out)
	Sfx.streams[RATTLE] = Sfx._make(1.0, func(t: float) -> float:
		var hit := fmod(t, 0.046)
		var side := 1.0 if int(t / 0.046) % 2 == 0 else 1.19
		var ping := sin(TAU * 1980.0 * side * t) * 0.5 + sin(TAU * 3120.0 * side * t) * 0.3 + sin(TAU * 4870.0 * side * t) * 0.2
		return ping * exp(-hit * 34.0) * minf(t * 60.0, 1.0) * minf((1.0 - t) * 14.0, 1.0) * 0.8)
