class_name Waves
extends RefCounted
## Wellenhöhe auf See, Fluss und Hafenbecken, ohne Nodes: fünf Sinuswellen, die mit dem Wind laufen. Alle
## Rechner bekommen dieselben Werte, weil nur Ort, Spieluhr und Wind darin stecken; der Shader rechnet
## dasselbe (waves.gdshaderinc, test_waves.gd vergleicht die Zahlen). Wer auf dem Wasser schwimmt, fragt
## hier nach: Boote, Bojen, Blobs, Gegenstände.
##
## Die Frequenzen gehen in PERIOD auf: Danach beginnt die Uhr von vorn, ohne dass man etwas sieht.

const PERIOD := 600.0            ## s
## Richtung x, Richtung z, Wellenzahl (1/m), Kreisfrequenz (1/s): Längen 17, 11, 7, 5 und 3,6 m
const WAVE: Array[Vector4] = [
	Vector4(0.8716, 0.4902, 0.36960, 1.90590),
	Vector4(0.5394, 0.8420, 0.55603, 2.33525),
	Vector4(0.9956, 0.0933, 0.84908, 2.89027),
	Vector4(0.0984, 0.9951, 1.23200, 3.47670),
	Vector4(0.9529, -0.3031, 1.74533, 4.13643),
]
## Höhe als Anteil der Wellenhöhe, Phase
const SHAPE: Array[Vector2] = [Vector2(0.2408, 0.0), Vector2(0.1950, 1.9), Vector2(0.1376, 4.1), Vector2(0.0860, 2.7), Vector2(0.0516, 5.3)]

## Wellenhöhe (Mittel der hohen Wellen, Hs) bei Windstille, normalem Wetter und Sturm
const FLAT := 0.035
const NORMAL := 0.17
const STORM := 0.68
const WIND_NORMAL := 0.18        ## Weather.wind bei normalem Wetter
const WIND_TO := Vector2(0.8716, 0.4902)   ## dahin weht es, wie Regen und Gras
const LAG := 14.0                ## s, bis das Wasser einem neuen Wind folgt
const SNAP := 3.0                ## s: weicht die Uhr weiter ab (Schlafen, Beitreten), springt sie

const SEE := Vector2(540, 420)
const SEE_R := Vector2(190, 150)

static var time := 0.0           ## s, 0 bis PERIOD
static var hs := NORMAL          ## m
static var air := WIND_TO * 3.0  ## Wind über dem Wasser (x, z, m/s)
static var hold := -1.0          ## Vorführung: feste Wellenhöhe, −1 = nach dem Wetter


## Wellenhöhe zu einer Windstärke (Weather.at().wind, 0 bis etwa 1).
static func height_for(wind: float) -> float:
	if wind <= WIND_NORMAL:
		return lerpf(FLAT, NORMAL, wind / WIND_NORMAL)
	return lerpf(NORMAL, STORM, smoothstep(WIND_NORMAL, 0.95, wind))


## Uhr weiterstellen. goal ist die Zeit, die alle Rechner teilen (s, beliebig groß), NAN wenn es keine gibt.
static func advance(dt: float, goal := NAN) -> void:
	time += dt
	if not is_nan(goal):
		var off := fposmod(goal - time + PERIOD * 0.5, PERIOD) - PERIOD * 0.5
		if absf(off) > SNAP:
			time += off
		else:                    # die Spieluhr zählt in Takten: weich nachführen, sonst ruckelt das Wasser
			time += clampf(off * 0.4 * dt, -0.08 * dt, 0.08 * dt)
	time = fposmod(time, PERIOD)


static func follow_wind(dt: float, wind: float) -> void:
	air = WIND_TO * (wind * 15.0)
	if hold >= 0.0:
		hs = hold
		return
	hs += (height_for(wind) - hs) * (1.0 - exp(-dt / LAG))


## Wie offen das Wasser liegt: 1 mitten auf dem See, am Ufer und im Fluss ruhiger, hinter der Mole fast glatt.
static func open(x: float, z: float) -> float:
	var e := Vector2((x - SEE.x) / SEE_R.x, (z - SEE.y) / SEE_R.y).length()
	return lerpf(0.32, 1.0, 1.0 - smoothstep(0.45, 1.05, e)) * (1.0 - 0.45 * smoothstep(505.0, 545.0, z) * smoothstep(440.0, 470.0, x))


## Höhe des Wassers über dem Spiegel (m).
static func height(x: float, z: float) -> float:
	return raw(x, z) * hs * open(x, z)


## Dasselbe ohne Wellenhöhe und Lage. Wer viele Punkte dicht beieinander braucht (ein Rumpf), nimmt
## hs * open() einmal in der Mitte und rechnet die Punkte hiermit.
static func raw(x: float, z: float) -> float:
	var t := time
	return 0.2408 * sin(0.36960 * (0.8716 * x + 0.4902 * z) - 1.90590 * t) \
		+ 0.1950 * sin(0.55603 * (0.5394 * x + 0.8420 * z) - 2.33525 * t + 1.9) \
		+ 0.1376 * sin(0.84908 * (0.9956 * x + 0.0933 * z) - 2.89027 * t + 4.1) \
		+ 0.0860 * sin(1.23200 * (0.0984 * x + 0.9951 * z) - 3.47670 * t + 2.7) \
		+ 0.0516 * sin(1.74533 * (0.9529 * x - 0.3031 * z) - 4.13643 * t + 5.3)


## Wie schnell das Wasser hier steigt (m/s), für die Dämpfung.
static func rise(x: float, z: float) -> float:
	var sum := 0.0
	for i in WAVE.size():
		var w := WAVE[i]
		sum -= SHAPE[i].x * w.w * cos(w.z * (w.x * x + w.y * z) - w.w * time + SHAPE[i].y)
	return sum * hs * open(x, z)


## Neigung der Oberfläche als Normale, über eine Länge von reach gemittelt (für Bojen und kleine Boote).
static func normal(x: float, z: float, reach := 1.0) -> Vector3:
	var amp := hs * open(x, z)
	var dx := (raw(x + reach, z) - raw(x - reach, z)) * amp
	var dz := (raw(x, z + reach) - raw(x, z - reach)) * amp
	return Vector3(-dx, 2.0 * reach, -dz).normalized()
