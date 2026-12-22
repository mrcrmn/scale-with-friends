class_name ArcherySounds
extends RefCounted
## Klänge des Bogenplatzes, beim Start gerechnet: Sehne, Knarzen beim Spannen, Saugnapf.


static func add() -> void:
	if Sfx.streams.has("bow_shot"):
		return
	var string := [0.0]
	Sfx.streams["bow_shot"] = Sfx._make(0.42, func(t: float) -> float:
		# Schnalzen, danach schwingt die Sehne tief nach
		string[0] = fmod(string[0] + (96.0 + 70.0 * exp(-t * 26.0)) / Sfx.RATE, 1.0)
		var hum := (sin(TAU * string[0]) + 0.5 * sin(TAU * 2.0 * string[0]) + 0.3 * sin(TAU * 3.02 * string[0])) * exp(-t * 11.0)
		return hum * 0.42 * minf(t * 900.0, 1.0) + Sfx._noise() * 0.55 * exp(-t * 120.0) + Sfx._noise() * 0.10 * exp(-t * 16.0))
	var wood := [0.0, 0.0]
	Sfx.streams["bow_pull"] = Sfx._make(0.8, func(t: float) -> float:
		# Holz ächzt: viele kleine Rucke, die schneller werden
		var rate := 24.0 + 38.0 * t
		wood[0] = fmod(wood[0] + rate / Sfx.RATE, 1.0)
		wood[1] += (Sfx._noise() - wood[1]) * 0.35
		var tick := exp(-wood[0] * 9.0)
		return (sin(TAU * (310.0 + 140.0 * t) * t) * 0.5 + wood[1]) * tick * 0.30 * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.65, 0.8, t)))
	var cup := [0.0]
	Sfx.streams["suction"] = Sfx._make(0.24, func(t: float) -> float:
		# „Plopp“: Der Napf schlägt auf und zieht sich fest
		cup[0] = fmod(cup[0] + (420.0 * exp(-t * 30.0) + 120.0 + 260.0 * smoothstep(0.05, 0.16, t)) / Sfx.RATE, 1.0)
		var body := sin(TAU * cup[0]) * (exp(-t * 26.0) + 0.45 * exp(-absf(t - 0.10) * 55.0))
		return body * 0.8 + Sfx._noise() * 0.5 * exp(-t * 170.0))
