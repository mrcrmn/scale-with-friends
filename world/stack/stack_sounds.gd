class_name StackSounds
extends RefCounted
## Klänge am Pfannkuchenturm, beim Start gerechnet: weiche Lage auf weicher Lage, Knarren beim
## Rütteln, Einsturz mit Klatschern und Tellerklirren, der Greifer.


static func add() -> void:
	if Sfx.streams.has("stack_pat"):
		return
	var pat := [0.0, 0.0]
	Sfx.streams["stack_pat"] = Sfx._make(0.34, func(t: float) -> float:
		# Teig auf Teig: dumpfer Schlag, danach entweicht Luft
		pat[0] += (Sfx._noise() - pat[0]) * 0.10
		pat[1] += (Sfx._noise() - pat[1]) * 0.4
		var thump := sin(TAU * (118.0 * t - 90.0 * t * t)) * exp(-t * 24.0)
		return thump * 0.85 + pat[0] * exp(-t * 22.0) * 2.0 + pat[1] * exp(-absf(t - 0.09) * 40.0) * 0.12)
	Sfx.streams["stack_creak"] = Sfx._make(0.75, func(t: float) -> float:
		# Ein Tisch, an dem jemand wackelt: ruckelndes Quietschen und klappernder Teller
		var rub := pow(maxf(sin(TAU * 7.5 * t), 0.0), 3.0)
		var tone := sin(TAU * (330.0 + 45.0 * sin(TAU * 3.2 * t)) * t) * 0.5 + sin(TAU * 512.0 * t) * 0.2
		var plate := 0.0
		for k: float in [0.06, 0.2, 0.33, 0.47, 0.58]:
			if t > k:
				plate += sin(TAU * 2350.0 * (t - k)) * exp(-(t - k) * 60.0) * 0.28
		return (tone * rub * 0.5 + plate) * (1.0 - smoothstep(0.5, 0.75, t)))
	var mush := [0.0, 0.0]
	var hits := []
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for k in 13:
		hits.append([0.03 + 1.05 * pow(float(k) / 13.0, 1.4) + dice.randf() * 0.05, dice.randf_range(70.0, 130.0), dice.randf_range(0.5, 1.0)])
	Sfx.streams["stack_crash"] = Sfx._make(1.8, func(t: float) -> float:
		# Viele weiche Klatscher hintereinander, dazwischen fällt Besteck, der letzte Teller dreht sich aus
		mush[0] += (Sfx._noise() - mush[0]) * 0.13
		mush[1] += (Sfx._noise() - mush[1]) * 0.55
		var out := 0.0
		for h: Array in hits:
			var s: float = t - float(h[0])
			if s > 0.0 and s < 0.4:
				out += (sin(TAU * float(h[1]) * s) * exp(-s * 22.0) * 0.55 + mush[0] * exp(-s * 18.0) * 1.7 + mush[1] * exp(-s * 45.0) * 0.18) * float(h[2])
		for f: Array in [[0.22, 3100.0], [0.41, 2620.0], [0.66, 3480.0]]:
			var s: float = t - float(f[0])
			if s > 0.0:
				out += (sin(TAU * float(f[1]) * s) + 0.5 * sin(TAU * float(f[1]) * 1.51 * s)) * exp(-s * 11.0) * 0.09
		if t > 0.85:
			var s := t - 0.85
			var spin := pow(maxf(cos(TAU * (6.0 * s + 7.0 * s * s)), 0.0), 6.0)
			out += sin(TAU * 1480.0 * s) * spin * 0.22 * (1.0 - smoothstep(0.55, 0.95, s))
		return out * 0.85)
	Sfx.streams["stack_claw"] = Sfx._make(0.16, func(t: float) -> float:
		return (sin(TAU * 1450.0 * t) * 0.5 + sin(TAU * 2140.0 * t) * 0.35 + Sfx._noise() * 0.3 * exp(-t * 90.0)) * exp(-t * 48.0) + sin(TAU * 640.0 * maxf(t - 0.05, 0.0)) * exp(-maxf(t - 0.05, 0.0) * 60.0) * 0.35 * float(t > 0.05))
