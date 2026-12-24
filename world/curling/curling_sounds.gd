class_name CurlingSounds
extends RefCounted
## Klänge der Curlingbahn, beim Start gerechnet: Rollen auf Holz und schrubbende Borsten als Schleifen,
## Stuhl gegen Stuhl, das Scheppern im Container.


static func add() -> void:
	if Sfx.streams.has("curl_roll"):
		return
	var roll := [0.0, 0.0, 0.0]
	Sfx.streams["curl_roll"] = Sfx._seamless(Sfx._make(1.6, func(t: float) -> float:
		# Fünf Rollen auf Dielen: dumpfes Rumpeln, dazu Fugen im festen Takt
		roll[0] += (Sfx._noise() - roll[0]) * 0.055
		roll[1] += (Sfx._noise() - roll[1]) * 0.35
		var seam := fmod(t * 10.0, 1.0)
		var knock := exp(-seam * 13.0) * sin(TAU * 128.0 * t)
		return roll[0] * 2.6 + roll[1] * 0.16 + knock * 0.22))
	var brush := [0.0, 0.0]
	Sfx.streams["curl_sweep"] = Sfx._seamless(Sfx._make(0.99, func(t: float) -> float:
		# Drei Striche vor und zurück: Rauschen, das an- und abschwillt
		brush[0] += (Sfx._noise() - brush[0]) * 0.62
		brush[1] += (brush[0] - brush[1]) * 0.16
		var stroke := absf(sin(TAU * t * 1.5151))
		return (brush[0] - brush[1]) * (0.10 + 0.62 * stroke * stroke)))
	var hit := [0.0]
	Sfx.streams["curl_bump"] = Sfx._make(0.5, func(t: float) -> float:
		# Kunststoff auf Kunststoff, danach klappern Rollen und Armlehnen
		hit[0] += (Sfx._noise() - hit[0]) * 0.5
		var body := sin(TAU * (170.0 - 60.0 * t) * t) * exp(-t * 26.0) * 0.8
		var rattle := 0.0
		for k: float in [0.05, 0.115, 0.17, 0.26]:
			if t > k:
				rattle += sin(TAU * (900.0 + k * 1700.0) * (t - k)) * exp(-(t - k) * 95.0) * (0.34 - k)
		return body + hit[0] * exp(-t * 60.0) * 0.7 + rattle)
	Sfx.streams["curl_past"] = Sfx._make(1.15, func(t: float) -> float:
		# Blech: Der Stuhl schlägt im Container auf und kommt zur Ruhe
		var out := 0.0
		for e: Array in [[0.30, 1.0, 92.0], [0.52, 0.55, 118.0], [0.68, 0.32, 104.0], [0.80, 0.2, 131.0]]:
			var s: float = t - float(e[0])
			if s > 0.0:
				var ring := sin(TAU * float(e[2]) * s) + 0.6 * sin(TAU * float(e[2]) * 2.76 * s) + 0.4 * sin(TAU * float(e[2]) * 5.4 * s)
				out += (ring * exp(-s * 7.0) * 0.42 + Sfx._noise() * exp(-s * 55.0) * 0.7) * float(e[1])
		return out * 0.8)
