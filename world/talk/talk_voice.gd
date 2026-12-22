class_name TalkVoice
## Stimmen der Leute: kurze Silben statt Sprache, jede Figur in ihrer Tonhöhe. Dazu das Miauen.

const SYLLABLES := 4
## Grundton, Klangfarbe je Silbe: [Formant 1, Formant 2, Dauer]
const SOUNDS := [[620.0, 1150.0, 0.085], [420.0, 1900.0, 0.075], [520.0, 900.0, 0.095], [350.0, 1500.0, 0.08]]


## Klänge anlegen (einmal je Programmstart)
static func make() -> void:
	if Sfx.streams.has("meow"):
		return
	for i in SYLLABLES:
		var s: Array = SOUNDS[i]
		var length: float = s[2]
		Sfx.streams["talk_%d" % i] = Sfx._make(length, func(t: float) -> float:
			var f := 210.0 * (1.0 + 0.12 * sin(PI * t / length))
			var v := 0.0
			for h in range(1, 9):
				var hz := f * h
				v += sin(TAU * hz * t) * (exp(-pow((hz - s[0]) / 210.0, 2.0)) + 0.55 * exp(-pow((hz - s[1]) / 260.0, 2.0)))
			return v * 0.5 * minf(t * 90.0, 1.0) * minf((length - t) * 45.0, 1.0))
	Sfx.streams["meow"] = Sfx._make(0.62, func(t: float) -> float:
		var u := t / 0.62
		var phase := TAU * (560.0 * t + 190.0 * 0.62 / PI * (1.0 - cos(PI * u)))
		var open := sin(PI * minf(u * 1.25, 1.0))
		return (sin(phase) * 0.5 + sin(phase * 2.0) * 0.4 * open + sin(phase * 3.0) * 0.25 * open) * minf(t * 22.0, 1.0) * minf((0.62 - t) * 6.0, 1.0))


static func syllable(at: Vector3, pitch: float) -> void:
	Sfx.play("talk_%d" % (randi() % SYLLABLES), at, -9.0, pitch * randf_range(0.93, 1.1))
