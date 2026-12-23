class_name PoolTable
extends RefCounted
## Rechnung des Billardtischs ohne Nodes: Kugeln, Banden, Taschen, Gleiten und Rollen in 2D mit festem
## Zeitschritt. Gleicher Stand und gleicher Stoß ergeben überall denselben Endstand, deshalb gehen nur
## Winkel und Stärke übers Netz. In jedem Schritt wird der früheste Zusammenstoß gesucht und genau
## dort gerechnet: Schnelle Kugeln springen nie durch etwas hindurch und stecken nie ineinander.
## Der Tisch kennt seine Spielart (GAMES), denn davon hängen Zahl und Aufbau der Kugeln ab.
## Koordinaten: x entlang der langen Seite, y quer dazu, Mitte des Tuchs = (0, 0), Meter.

enum Hit { BALL, RAIL, POCKET }

const DT := 1.0 / 120.0
const R := 0.035                          ## Radius einer Kugel
const HALF := Vector2(1.0, 0.5)           ## halbe Spielfläche bis zur Nase der Bande
const WHITE := 0

const SHORT := &"short"                   ## Kneipenspiel: 1–3 und 4–6 die Farben, 7 = Schwarze
const EIGHT := &"eight"                   ## 8-Ball: 1–7 Volle, 8 = Schwarze, 9–15 Halbe
const NINE := &"nine"                     ## 9-Ball: 1–9, die kleinste ist immer zuerst dran
const GAMES: Array[StringName] = [SHORT, EIGHT, NINE]
const BALLS := {SHORT: 8, EIGHT: 16, NINE: 10}     ## Zahl der Kugeln samt der Weißen
const LAST := {SHORT: 7, EIGHT: 8, NINE: 9}        ## die Kugel, die über die Partie entscheidet
## Aufbau Reihe für Reihe von der Spitze aus. 8-Ball: Schwarz in der Mitte, hinten außen eine Volle
## und eine Halbe. 9-Ball: die 1 vorn, die 9 in der Mitte.
const ROWS := {
	EIGHT: [[1], [9, 2], [3, 8, 10], [11, 4, 12, 5], [6, 13, 7, 14, 15]],
	NINE: [[1], [2, 3], [4, 9, 5], [6, 7], [8]],
}

const CORNER_CUT := 0.105                 ## so weit vor der Ecke endet die Bande
const SIDE_CUT := 0.07                    ## halbe Öffnung der Mitteltasche
const JAW := 0.06                         ## Länge der Backen in den Taschen
const CORNER_POCKET := Vector2(1.012, 0.512)
const CORNER_CATCH := 0.07                ## kommt die Mitte der Kugel so nah, fällt sie
const SIDE_POCKET := Vector2(0.0, 0.535)
const SIDE_CATCH := 0.06

const START := Vector2(-0.5, 0.0)         ## Startpunkt der Weißen
const RACK := Vector2(0.5, 0.0)           ## Fußpunkt: Mitte der Blume, Spitze von Dreieck und Raute
const RACK_GAP := 0.0004
## Dreieck und Raute liegen nicht ganz press, jede Kugel bis zu so weit daneben (m). Ganz press gäbe der
## Anstoß seinen Schwung nur an die äußeren Kugeln weiter, die übrigen blieben liegen.
const RACK_LOOSE := 0.001

const SPEED_MIN := 0.25                   ## m/s bei leisestem …
const SPEED_MAX := 5.6                    ## … und stärkstem Stoß
const SPEED_CURVE := 1.5
const BREAK := 1.35                       ## Anstoß auf Dreieck und Raute: so viel mehr Tempo
const SLIDE := 0.22 * 9.81                ## Bremsen und Andrehen, solange die Kugel gleitet (m/s²)
const ROLL := 0.17                        ## Rollreibung (m/s²) …
const DRAG := 0.32                        ## … und was das alte Tuch bei Tempo zusätzlich schluckt (1/s)
const BOUNCE_BALL := 0.95
const BOUNCE_RAIL := 0.74
const RAIL_GRIP := 0.93                   ## Tempo entlang der Bande nach dem Abprall
const RAIL_SPIN := -0.4                   ## Drall quer zur Bande nach dem Abprall
const STILL := 0.004                      ## langsamer gilt als liegend (m/s)
const MAX_HITS := 96                      ## Zusammenstöße je Schritt, danach steht der Rest des Schritts
const MAX_SECONDS := 25.0                 ## spätestens dann ist jeder Stoß vorbei

var game := SHORT                         ## Spielart, eine aus GAMES
var count := 0                            ## Kugeln samt der Weißen
var solids := -1                          ## 8-Ball: Seite mit den Vollen, −1 = noch offen
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var spin := PackedVector2Array()          ## Tempo, das die Kugel nach ihrer Drehung hätte; rollt sie, gleich vel
var down := PackedByteArray()             ## 1 = in einer Tasche
var steps := 0                            ## Schritte seit dem Stoß
var first_hit := -1                       ## Kugel, die die Weiße zuerst berührt hat
var fallen: Array[int] = []               ## in diesem Stoß gefallen, der Reihe nach
## Was im letzten Schritt passiert ist, für Klang und Bild: [Hit, Kugel, andere Kugel bzw. Tasche, Tempo, Ort]
var hits: Array[Array] = []

var _left := 0.0                          ## s, die für den nächsten Schritt schon aufgelaufen sind

static var _walls: Array[Array] = []      ## [von, bis, Normale ins Feld, Länge]
static var _tips := PackedVector2Array()  ## Nasen der Banden an den Taschen
static var _pockets := PackedVector2Array()


func _init() -> void:
	if _walls.is_empty():
		_build()
	rack()


# --- Aufbau -------------------------------------------------------------------------------------

static func _build() -> void:
	var out := func(at: Vector2, way: Vector2, inward: Vector2) -> void:
		var n := way.orthogonal().normalized()
		_walls.append([at, at + way.normalized() * JAW, n if n.dot(inward) > 0.0 else -n, JAW])
	for sy: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			var a := Vector2(sx * SIDE_CUT, sy * HALF.y)
			var b := Vector2(sx * (HALF.x - CORNER_CUT), sy * HALF.y)
			_walls.append([a, b, Vector2(0, -sy), a.distance_to(b)])
			_tips.append(a)
			_tips.append(b)
			out.call(a, Vector2(-sx * 0.17, sy), Vector2(-sx, 0))
			out.call(b, Vector2(sx * 0.78, sy * 0.62), Vector2(sx, -sy))
			var c := Vector2(sx * HALF.x, sy * (HALF.y - CORNER_CUT))
			_tips.append(c)
			out.call(c, Vector2(sx * 0.62, sy * 0.78), Vector2(-sx, sy))
			_pockets.append(CORNER_POCKET * Vector2(sx, sy))
	for sx: float in [-1.0, 1.0]:
		var c := HALF.y - CORNER_CUT
		_walls.append([Vector2(sx * HALF.x, -c), Vector2(sx * HALF.x, c), Vector2(-sx, 0), c * 2.0])
	for sy: float in [-1.0, 1.0]:
		_pockets.append(SIDE_POCKET * Vector2(1, sy))


## Mitten der sechs Taschen: vier Ecken, dann die beiden in der Mitte.
static func pockets() -> PackedVector2Array:
	if _walls.is_empty():
		_build()
	return _pockets


static func catch_radius(pocket: int) -> float:
	return CORNER_CATCH if pocket < 4 else SIDE_CATCH


## Neu aufbauen: Weiße am Startpunkt, die anderen je nach Spielart als Blume, Dreieck oder Raute.
func rack(kind := game) -> void:
	_size_for(kind)
	solids = -1
	down.fill(0)
	pos[WHITE] = START
	var pitch := R * 2.0 + RACK_GAP
	if game == SHORT:                     # Schwarz in der Mitte, die Farben abwechselnd darum
		pos[last()] = RACK
		for i in 6:
			var ball := 1 + i / 2 + (3 if i % 2 == 1 else 0)
			pos[ball] = RACK + Vector2.from_angle(PI + i * TAU / 6.0) * pitch
	else:
		pitch += RACK_LOOSE * 2.0
		var rows: Array = ROWS[game]
		for r in rows.size():
			var row: Array = rows[r]
			for k in row.size():
				var ball: int = row[k]
				pos[ball] = RACK + Vector2(r * sqrt(0.75), k - (row.size() - 1) * 0.5) * pitch + Vector2.from_angle(ball * 2.4) * RACK_LOOSE
	stop()


func _size_for(kind: StringName) -> void:
	game = kind if BALLS.has(kind) else SHORT
	count = BALLS[game]
	pos.resize(count)
	vel.resize(count)
	spin.resize(count)
	down.resize(count)


## Die Kugel, die über die Partie entscheidet: Schwarz oder die 9.
func last() -> int:
	return LAST[game]


## Alles liegt still, der letzte Stoß ist vergessen.
func stop() -> void:
	vel.fill(Vector2.ZERO)
	spin.fill(Vector2.ZERO)
	steps = 0
	first_hit = -1
	fallen.clear()
	hits.clear()
	_left = 0.0


## Weiße auf den Startpunkt; ist dort besetzt, daneben Richtung Kopfbande.
func place_white() -> void:
	down[WHITE] = 0
	vel[WHITE] = Vector2.ZERO
	spin[WHITE] = Vector2.ZERO
	for i in 40:
		var at := START + Vector2(-0.01 * i, 0.0)
		for side: float in [0.0, 1.0, -1.0]:
			var p := at + Vector2(0.0, side * R * 2.2)
			if is_free(p, WHITE):
				pos[WHITE] = p
				return
	pos[WHITE] = START


## Gefallene Kugel zurück auf den Fußpunkt; ist dort besetzt, dahinter Richtung Fußbande.
func respot(ball: int) -> void:
	down[ball] = 0
	vel[ball] = Vector2.ZERO
	spin[ball] = Vector2.ZERO
	var reach := HALF.x - R - RACK.x
	for way: float in [1.0, -1.0]:
		for i in int(reach / 0.005):
			var p := RACK + Vector2(way * 0.005 * i, 0.0)
			if is_free(p, ball):
				pos[ball] = p
				return
	pos[ball] = RACK


func is_free(p: Vector2, except := -1) -> bool:
	if absf(p.x) > HALF.x - R or absf(p.y) > HALF.y - R:
		return false
	for i in count:
		if i != except and down[i] == 0 and pos[i].distance_to(p) < R * 2.0 + RACK_GAP:
			return false
	return true


# --- Stoß und Ablauf ----------------------------------------------------------------------------

## Tempo der Weißen (m/s) bei dieser Stärke 0..1.
static func speed_of(power: float) -> float:
	return lerpf(SPEED_MIN, SPEED_MAX, pow(clampf(power, 0.0, 1.0), SPEED_CURVE))


## Die Weiße losschicken. opening: der erste Stoß der Partie.
func strike(angle: float, power: float, opening := false) -> void:
	stop()
	vel[WHITE] = Vector2.from_angle(angle) * speed_of(power) * (BREAK if opening and game != SHORT else 1.0)


func at_rest() -> bool:
	for i in count:
		if vel[i] != Vector2.ZERO or spin[i] != Vector2.ZERO:
			return false
	return true


## Zeit weiterlaufen lassen (echte Sekunden); rechnet nur ganze Schritte.
func advance(delta: float) -> void:
	hits.clear()
	_left += delta
	while _left >= DT:
		_left -= DT
		if at_rest():
			_left = 0.0
			return
		step()


## Bis zum Stillstand durchrechnen, höchstens so viele Schritte. true = alles liegt.
func settle(most := int(MAX_SECONDS / DT) + 1) -> bool:
	for i in most:
		if at_rest():
			return true
		hits.clear()
		step()
	return at_rest()


## Wo eine Kugel zwischen zwei Schritten zu sehen ist.
func shown(i: int) -> Vector2:
	return pos[i] + vel[i] * _left


## Bewegungsenergie samt Drehung (je kg). Nimmt nur ab.
func energy() -> float:
	var e := 0.0
	for i in count:
		e += 0.5 * vel[i].length_squared() + 0.2 * spin[i].length_squared()
	return e


## Ein Zeitschritt: bis zum frühesten Zusammenstoß rücken, ihn ausrechnen, weiter; dann bremst das Tuch.
func step() -> void:
	steps += 1
	var left := DT
	for n in MAX_HITS:
		var hit := _next(left)
		var t: float = hit[0]
		for i in count:
			if vel[i] != Vector2.ZERO:
				pos[i] += vel[i] * t
		if hit[1] < 0:
			break
		_resolve(hit)
		left -= t
	_rub()
	if steps * DT > MAX_SECONDS:
		vel.fill(Vector2.ZERO)
		spin.fill(Vector2.ZERO)


## Frühester Zusammenstoß in den nächsten most Sekunden: [Zeit, Art oder −1, Kugel, Gegenüber, Normale]
func _next(most: float) -> Array:
	var best := most
	var kind := -1
	var a := -1
	var b := -1
	var n := Vector2.ZERO
	var all: Array = range(count)
	var moving: Array = all.filter(func(i: int) -> bool: return vel[i] != Vector2.ZERO)
	for i in count:
		if down[i] == 1:
			continue
		var p := pos[i]
		var v := vel[i]
		# Zwei liegende Kugeln treffen sich nie: Eine liegende muss nur die rollenden ansehen
		for j: int in (moving if v == Vector2.ZERO else all):
			if j <= i or down[j] == 1:
				continue
			var w := vel[j] - v
			if w == Vector2.ZERO:
				continue
			var d := pos[j] - p
			var near := d.dot(w)
			if near >= 0.0:
				continue
			var t := _touch(d, w, near, R * 2.0)
			if t < best:
				best = t
				kind = Hit.BALL
				a = i
				b = j
		if v == Vector2.ZERO:
			continue
		var reach := v.length() * best
		if absf(p.x) + reach < HALF.x - R and absf(p.y) + reach < HALF.y - R:
			continue
		for k in _pockets.size():
			var d := _pockets[k] - p
			var near := -d.dot(v)
			var t := 0.0 if d.length_squared() < catch_radius(k) * catch_radius(k) else (_touch(d, -v, near, catch_radius(k)) if near < 0.0 else INF)
			if t < best:
				best = t
				kind = Hit.POCKET
				a = i
				b = k
		for wall in _walls:
			var normal: Vector2 = wall[2]
			var into := v.dot(normal)
			if into >= 0.0:
				continue
			var far := (p - (wall[0] as Vector2)).dot(normal) - R
			if far < -R:
				continue                      # schon hinter dieser Bande: gehört zu einer anderen Seite
			var t := maxf(far, 0.0) / -into
			if t >= best:
				continue
			var from: Vector2 = wall[0]
			var along := ((wall[1] as Vector2) - from) / float(wall[3])
			var s := (p + v * t - from).dot(along)
			if s >= 0.0 and s <= float(wall[3]):
				best = t
				kind = Hit.RAIL
				a = i
				b = -1
				n = normal
		for tip in _tips:
			var d := tip - p
			var near := -d.dot(v)
			if near >= 0.0:
				continue
			var t := _touch(d, -v, near, R)
			if t < best:
				best = t
				kind = Hit.RAIL
				a = i
				b = -1
				n = (p + v * t - tip).normalized()
	return [best, kind, a, b, n]


## Zeit, bis der Abstand d (ändert sich mit w, near = d·w < 0) auf reach gefallen ist; INF = nie.
static func _touch(d: Vector2, w: Vector2, near: float, reach: float) -> float:
	var c := d.length_squared() - reach * reach
	if c <= 0.0:
		return 0.0
	var a := w.length_squared()
	var root := near * near - a * c
	return INF if root < 0.0 else c / (-near + sqrt(root))


func _resolve(hit: Array) -> void:
	var i: int = hit[2]
	match hit[1]:
		Hit.BALL:
			var j: int = hit[3]
			var n := (pos[j] - pos[i]).normalized()
			var push := (vel[i] - vel[j]).dot(n)
			hits.append([Hit.BALL, i, j, push, (pos[i] + pos[j]) * 0.5])
			if first_hit < 0 and i == WHITE:
				first_hit = j
			var kick := n * push * (1.0 + BOUNCE_BALL) * 0.5
			vel[i] -= kick
			vel[j] += kick
		Hit.RAIL:
			var n: Vector2 = hit[4]
			var into := vel[i].dot(n)
			hits.append([Hit.RAIL, i, -1, -into, pos[i] - n * R])
			vel[i] = (vel[i] - n * into) * RAIL_GRIP - n * into * BOUNCE_RAIL
			var turn := spin[i].dot(n)
			spin[i] = (spin[i] - n * turn) * RAIL_GRIP + n * turn * RAIL_SPIN
		Hit.POCKET:
			hits.append([Hit.POCKET, i, hit[3], vel[i].length(), pos[i]])
			_drop(i)


func _drop(i: int) -> void:
	down[i] = 1
	vel[i] = Vector2.ZERO
	spin[i] = Vector2.ZERO
	fallen.append(i)


## Tuch: Wer gleitet, wird gebremst und angedreht, bis er rollt; wer rollt, wird langsam müde.
func _rub() -> void:
	for i in count:
		if down[i] == 1 or vel[i] == Vector2.ZERO and spin[i] == Vector2.ZERO:
			continue
		var slip := vel[i] - spin[i]
		var fast := slip.length()
		if fast > 0.0005:
			var change := minf(SLIDE * DT, fast / 3.5)
			vel[i] -= slip / fast * change
			spin[i] += slip / fast * change * 2.5
			if fast / 3.5 > SLIDE * DT:
				continue
		var v := (vel[i] * 5.0 + spin[i] * 2.0) / 7.0
		var speed := v.length()
		var slower := speed - (ROLL + DRAG * speed) * DT
		if slower < STILL:
			vel[i] = Vector2.ZERO
			spin[i] = Vector2.ZERO
		else:
			vel[i] = v * (slower / speed)
			spin[i] = vel[i]


# --- Zielen -------------------------------------------------------------------------------------

## Wohin die Weiße in dieser Richtung läuft: {"at": Mitte beim Aufprall, "ball": getroffene Kugel oder −1,
## "way": Richtung, in die diese losläuft, "after": Richtung der Weißen danach}
func trace(angle: float) -> Dictionary:
	var dir := Vector2.from_angle(angle)
	var p := pos[WHITE]
	var best := INF
	var ball := -1
	for i in range(1, count):
		if down[i] == 1:
			continue
		var d := pos[i] - p
		if d.dot(dir) <= 0.0:
			continue
		var t := _touch(d, -dir, -d.dot(dir), R * 2.0)
		if t < best:
			best = t
			ball = i
	var rail := _to_rail(p, dir)
	if rail < best:
		return {"at": p + dir * rail, "ball": -1, "way": Vector2.ZERO, "after": Vector2.ZERO}
	var at := p + dir * best
	var way := (pos[ball] - at).normalized()
	return {"at": at, "ball": ball, "way": way, "after": (dir - way * dir.dot(way)).normalized()}


## Weg der Kugelmitte bis zur Bande (Taschen zählen als Rand).
static func _to_rail(p: Vector2, dir: Vector2) -> float:
	var room := HALF - Vector2(R, R)
	var tx := INF if is_zero_approx(dir.x) else (signf(dir.x) * room.x - p.x) / dir.x
	var ty := INF if is_zero_approx(dir.y) else (signf(dir.y) * room.y - p.y) / dir.y
	return maxf(minf(tx, ty), 0.0)


## Liegt zwischen a und b (Wege einer Kugelmitte) keine andere Kugel?
func clear_between(a: Vector2, b: Vector2, except: Array) -> bool:
	for i in count:
		if down[i] == 1 or i in except:
			continue
		if Geometry2D.get_closest_point_to_segment(pos[i], a, b).distance_to(pos[i]) < R * 2.0:
			return false
	return true


# --- Netz ---------------------------------------------------------------------------------------

## Liegender Stand. Rollende Kugeln überträgt niemand, dafür gibt es den Stoß.
func to_dict() -> Dictionary:
	return {"game": game, "solids": solids, "pos": pos.duplicate(), "down": down.duplicate()}


## false, wenn der Stand nicht zu einem Tisch passt.
func apply_dict(d: Dictionary) -> bool:
	var kind: Variant = d.get("game", SHORT)
	var p: Variant = d.get("pos")
	var gone: Variant = d.get("down")
	if not (kind is StringName or kind is String) or not BALLS.has(StringName(kind)):
		return false
	var many: int = BALLS[StringName(kind)]
	if not (p is PackedVector2Array and gone is PackedByteArray) or (p as PackedVector2Array).size() != many or (gone as PackedByteArray).size() != many:
		return false
	_size_for(StringName(kind))
	solids = clampi(int(d.get("solids", -1)), -1, 1)
	pos = (p as PackedVector2Array).duplicate()
	down = (gone as PackedByteArray).duplicate()
	stop()
	return true


func copy() -> PoolTable:
	var t := PoolTable.new()
	t.apply_dict(to_dict())
	return t


## Größte Abweichung zu einem anderen Stand (m); INF, wenn andere Kugeln gefallen sind.
func distance_to(other: Dictionary) -> float:
	if other.get("game", SHORT) != game or other.get("down") != down:
		return INF
	var worst := 0.0
	for i in count:
		if down[i] == 0:
			worst = maxf(worst, pos[i].distance_to((other.pos as PackedVector2Array)[i]))
	return worst
